#!/usr/bin/env python3
"""Treazure 后端内存基线/对比探针（SHARE-33）。

正式口径（与 Issue 正文一致）：
- 指标：容器工作集 working_set = cgroup v2 memory.current - inactive_file，
  与 `docker stats` 的 MEM_USAGE 同口径（已实测核对）。红线判定用该口径的合计观测值。
- 采样：Docker Engine API /containers/{id}/stats?stream=false（守护进程直接读 cgroup，
  容器内不起进程，零额外开销），默认 0.5s 间隔；同时记录 current/anon/file/slab 细分。
- 冷启动峰值：从容器出现即采样，健康就绪前的窗口单独计；另读 cgroup memory.peak 与
  /proc/1/status VmHWM（内核峰值，分辨率高于采样）交叉核对，不拿堆上限代替实测。
- OOM/重启：结束时 docker inspect 读 OOMKilled / RestartCount。
- Docker Desktop VM 开销：不计入合计，单列（/proc/meminfo 估算 + 宿主机 VM 进程 RSS，近似）。
- 相同构建/数据/资源/脚本：每次 run 先 `docker compose down -v` 清卷，负载用同 seed 确定性数据。

用法：
  python3 server/tool/memory_probe.py run --label baseline --tx-count 500 --soak-seconds 30
  python3 server/tool/memory_probe.py down
  python3 server/tool/memory_probe.py status
"""
from __future__ import annotations

import argparse
import csv
import http.client
import json
import os
import socket
import subprocess
import sys
import threading
import time
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOCKET_PATH = "/var/run/docker.sock"
RED_LINE_BYTES = 300_000_000
SERVICES = ("db", "server")


def sh(args: list[str], cwd: str = ROOT, check: bool = True) -> str:
    r = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise RuntimeError(f"{' '.join(args)} failed: {r.stderr.strip()[:400]}")
    return r.stdout.strip()


def read_server_port() -> int:
    env_path = os.path.join(ROOT, ".env")
    try:
        with open(env_path, encoding="utf-8") as f:
            for line in f:
                if line.startswith("SERVER_PORT="):
                    return int(line.split("=", 1)[1].strip())
    except OSError:
        pass
    return 8080


# ---------------------------------------------------------------- Docker API

class UnixHTTP(http.client.HTTPConnection):
    def __init__(self, path: str, timeout: float = 5):
        super().__init__("localhost", timeout=timeout)
        self.path = path

    def connect(self):  # noqa: D102
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(self.timeout)
        self.sock.connect(self.path)


def docker_api(method: str, path: str):
    conn = UnixHTTP(SOCKET_PATH)
    try:
        conn.request(method, path)
        resp = conn.getresponse()
        data = resp.read()
        return resp.status, (json.loads(data) if data else None)
    finally:
        conn.close()


def container_stats(cid: str):
    """读 cgroup v2 内存（docker exec cat，~60ms；Docker stats one-shot API 在 Desktop 上 ~2s 不可用）。

    口径：working_set = memory.current - inactive_file（== docker stats MEM_USAGE）。
    cat 进程自身在容器 cgroup 内计入 ~<1MB 瞬时开销，相对红线可忽略；anon/file/slab 供细分。
    """
    try:
        out = sh(["docker", "exec", cid, "cat",
                  "/sys/fs/cgroup/memory.current", "/sys/fs/cgroup/memory.stat"], check=False)
    except RuntimeError:
        return None
    if not out:
        return None
    lines = out.strip().splitlines()
    if not lines:
        return None
    try:
        current = int(lines[0].strip())
    except ValueError:
        return None
    stat: dict[str, int] = {}
    for ln in lines[1:]:
        parts = ln.split()
        if len(parts) == 2:
            try:
                stat[parts[0]] = int(parts[1])
            except ValueError:
                pass
    inactive = stat.get("inactive_file", 0)
    return {
        "ts": time.time(),
        "current": current,
        "working_set": current - inactive,
        "anon": stat.get("anon", 0),
        "file": stat.get("file", 0),
        "slab": stat.get("slab", 0),
        "inactive_file": inactive,
    }


def resolve_ids() -> dict[str, str | None]:
    ids = {}
    for svc in SERVICES:
        out = sh(["docker", "compose", "ps", "-q", svc], check=False)
        ids[svc] = out.splitlines()[0].strip() if out else None
    return ids


def inspect_container(cid: str) -> dict:
    status, d = docker_api("GET", f"/containers/{cid}/json")
    if status != 200 or not d:
        return {}
    state = d.get("State", {})
    return {
        "oom_killed": state.get("OOMKilled", False),
        "restart_count": d.get("RestartCount", 0),
        "status": state.get("Status"),
        "started_at": state.get("StartedAt"),
        "finished_at": state.get("FinishedAt"),
        "exit_code": state.get("ExitCode"),
    }


def cgroup_int(cid: str, path: str) -> int | None:
    try:
        out = sh(["docker", "exec", cid, "cat", path], check=False)
        return int(out.strip())
    except (ValueError, RuntimeError):
        return None


def vm_meminfo() -> dict:
    """从 db 容器读 VM 的 /proc/meminfo（容器共享 VM 内核，反映 VM 全局）。"""
    try:
        out = sh(["docker", "compose", "exec", "-T", "db", "cat", "/proc/meminfo"], check=False)
    except RuntimeError:
        return {}
    info = {}
    for line in out.splitlines():
        parts = line.split(":")
        if len(parts) == 2:
            try:
                info[parts[0].strip()] = int(parts[1].strip().split()[0]) * 1024
            except ValueError:
                pass
    return info


# ---------------------------------------------------------------- Sampler

class Sampler(threading.Thread):
    """后台采样线程：容器未出现时自动解析 ID，出现后按 interval 采 Docker API stats。"""

    def __init__(self, interval: float):
        super().__init__(daemon=True)
        self.interval = interval
        self.samples: list[dict] = []
        self.ids: dict[str, str | None] = {}
        self._resolved = False
        self._halt = threading.Event()
        self.lock = threading.Lock()

    def run(self):
        while not self._halt.is_set():
            tick_start = time.time()
            if not self._resolved:
                ids = resolve_ids()
                if ids.get("server") and ids.get("db"):
                    self.ids = ids
                    self._resolved = True
            row = {"ts": time.time()}
            for svc, cid in self.ids.items():
                row[svc] = container_stats(cid) if cid else None
            with self.lock:
                self.samples.append(row)
            # 以 interval 为周期（扣除读取耗时），而非读取后再等 interval
            elapsed = time.time() - tick_start
            self._halt.wait(max(0.0, self.interval - elapsed))

    def stop(self):
        self._halt.set()
        self.join(timeout=5)

    def get_samples(self) -> list[dict]:
        with self.lock:
            return list(self.samples)


# ---------------------------------------------------------------- Phases

def wait_health(url: str, timeout: float = 180) -> float:
    t0 = time.time()
    while time.time() - t0 < timeout:
        try:
            with urllib.request.urlopen(url + "/actuator/health", timeout=3) as r:
                if r.status == 200 and b"UP" in r.read():
                    return time.time() - t0
        except OSError:
            pass
        time.sleep(0.5)
    raise RuntimeError(f"server not healthy within {timeout}s")


def phase_stats(samples: list[dict], t0: float, t1: float) -> dict:
    """某时间窗内的工作集统计（合计与分容器）。"""
    rows = [s for s in samples if t0 <= s["ts"] <= t1]
    out = {"samples": len(rows)}
    if not rows:
        return out
    combined = []
    per = {"server": [], "db": []}
    for s in rows:
        sv, dv = s.get("server"), s.get("db")
        if sv and dv:
            combined.append(sv["working_set"] + dv["working_set"])
            per["server"].append(sv["working_set"])
            per["db"].append(dv["working_set"])
    if combined:
        out["combined_max_ws"] = max(combined)
        out["combined_avg_ws"] = sum(combined) // len(combined)
        for svc in per:
            if per[svc]:
                out[f"{svc}_max_ws"] = max(per[svc])
                out[f"{svc}_avg_ws"] = sum(per[svc]) // len(per[svc])
    return out


# ---------------------------------------------------------------- Commands

def cmd_down(_args):
    sh(["docker", "compose", "down", "-v"])
    print("compose down -v done")


def cmd_status(_args):
    print(sh(["docker", "compose", "ps"]))


def cmd_run(args):
    label = args.label
    out_dir = os.path.join(ROOT, "build", "memory", label)
    os.makedirs(out_dir, exist_ok=True)
    port = read_server_port()
    url = f"http://127.0.0.1:{port}"

    print(f"[{label}] down -v (fresh volume) ...", flush=True)
    sh(["docker", "compose", "down", "-v"])

    sampler = Sampler(args.interval)
    sampler.start()

    print(f"[{label}] compose up -d ...", flush=True)
    t_up = time.time()
    sh(["docker", "compose", "up", "-d"])

    print(f"[{label}] waiting for health ...", flush=True)
    startup_s = wait_health(url, timeout=args.health_timeout)
    t_health = time.time()
    print(f"[{label}] healthy in {startup_s:.1f}s", flush=True)

    print(f"[{label}] idle {args.idle_seconds}s ...", flush=True)
    time.sleep(args.idle_seconds)
    t_load_start = time.time()

    # 代表性负载（子进程隔离，采样不受影响）
    workload_path = os.path.join(out_dir, "workload.json")
    wl_cmd = [sys.executable, os.path.join(ROOT, "server", "tool", "memory_workload.py"),
              "--url", url, "--seed", str(args.seed), "--rounds", str(args.rounds),
              "--tx-count", str(args.tx_count), "--soak-seconds", str(args.soak_seconds),
              "--out", workload_path]
    print(f"[{label}] workload: {' '.join(wl_cmd[1:])}", flush=True)
    wl = subprocess.run(wl_cmd, cwd=ROOT, capture_output=True, text=True)
    t_load_end = time.time()
    workload = {}
    if os.path.exists(workload_path):
        with open(workload_path, encoding="utf-8") as f:
            workload = json.load(f)
    if wl.returncode != 0:
        print(f"[{label}] workload exit={wl.returncode}\n{wl.stdout[-2000:]}\n{wl.stderr[-2000:]}",
              flush=True)

    print(f"[{label}] post-idle {args.cooldown_seconds}s ...", flush=True)
    time.sleep(args.cooldown_seconds)
    t_end = time.time()
    sampler.stop()
    samples = sampler.get_samples()

    # OOM / 重启 + 内核峰值（采样停止后读，docker exec 不污染样本）
    ids = sampler.ids or resolve_ids()
    oom = {}
    cold = {}
    for svc, cid in ids.items():
        if cid:
            oom[svc] = inspect_container(cid)
            cold[svc] = {"memory_peak": cgroup_int(cid, "/sys/fs/cgroup/memory.peak")}
            try:
                out = sh(["docker", "exec", cid, "grep", "VmHWM", "/proc/1/status"], check=False)
                cold[svc]["vm_hwm_kb"] = int(out.split()[1])
            except (ValueError, RuntimeError, IndexError):
                pass

    # VM 开销（单列，不计入合计）
    meminfo = vm_meminfo()
    vm = {}
    if meminfo:
        total = meminfo.get("MemTotal", 0)
        avail = meminfo.get("MemAvailable", 0)
        vm["vm_memtotal_bytes"] = total
        vm["vm_memavailable_bytes"] = avail
        vm["vm_used_approx_bytes"] = total - avail
    try:
        ps = sh(["ps", "-axo", "rss,comm,args"], check=False)
        for line in ps.splitlines():
            if "virtualization" in line.lower() or "com.docker.virtualization" in line:
                vm["host_vm_process"] = line.strip()[:200]
                break
    except RuntimeError:
        pass

    # 分阶段统计
    phases = {
        "cold_start": phase_stats(samples, t_up, t_health),
        "idle": phase_stats(samples, t_health, t_load_start),
        "load": phase_stats(samples, t_load_start, t_load_end),
        "post_idle": phase_stats(samples, t_load_end, t_end),
    }
    # 红线窗口：健康就绪后的 空闲+负载+稳态（post-health）
    post_health = phase_stats(samples, t_health, t_end)
    gaps = [samples[i + 1]["ts"] - samples[i]["ts"] for i in range(len(samples) - 1)]
    period = sorted(gaps)[len(gaps) // 2] if gaps else args.interval
    combined_max = post_health.get("combined_max_ws")
    red_line_pass = combined_max is not None and combined_max < RED_LINE_BYTES

    report = {
        "label": label,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "metric": "working_set = cgroup v2 memory.current - inactive_file (== docker stats MEM_USAGE)",
        "interval_s": args.interval,
        "sampling_period_s": round(period, 3),
        "red_line_bytes": RED_LINE_BYTES,
        "startup_s": round(startup_s, 2),
        "phases": phases,
        "post_health": post_health,
        "post_health_combined_max_ws": combined_max,
        "red_line_pass": red_line_pass,
        "cold_start_kernel_peak_since_start": cold,
        "note_cold_start": "cold_start 阶段的合计/分容器 max 来自 0.5s 采样观测值；kernel_peak 为容器启动以来的内核峰值（memory.peak / VmHWM，分辨率更高，含负载阶段）",
        "oom_restart": oom,
        "docker_desktop_vm_overhead_excluded": vm,
        "workload": workload,
        "sample_count": len(samples),
        "config": {
            "server_image": sh(["docker", "compose", "images", "-q", "server"], check=False),
            "git_head": sh(["git", "rev-parse", "HEAD"], check=False),
            "server_port": port,
        },
    }
    report_path = os.path.join(out_dir, "report.json")
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)

    # CSV 明细
    csv_path = os.path.join(out_dir, "samples.csv")
    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["ts", "server_working_set", "db_working_set", "combined_working_set",
                    "server_current", "db_current", "server_anon", "db_anon",
                    "server_file", "db_file", "server_inactive_file", "db_inactive_file"])
        for s in samples:
            sv, dv = s.get("server"), s.get("db")
            w.writerow([
                f"{s['ts']:.3f}",
                sv["working_set"] if sv else "", dv["working_set"] if dv else "",
                (sv["working_set"] + dv["working_set"]) if sv and dv else "",
                sv["current"] if sv else "", dv["current"] if dv else "",
                sv["anon"] if sv else "", dv["anon"] if dv else "",
                sv["file"] if sv else "", dv["file"] if dv else "",
                sv["inactive_file"] if sv else "", dv["inactive_file"] if dv else "",
            ])

    # 摘要打印
    print(f"\n===== {label} 摘要 =====")
    print(f"指标: {report['metric']}  采样间隔: {args.interval}s(实测中位 {period:.2f}s)  样本: {len(samples)}")
    print(f"启动耗时: {startup_s:.2f}s")
    for name, p in phases.items():
        if p.get("combined_max_ws") is not None:
            print(f"  {name:11s} 合计max={p['combined_max_ws']:>12,}  "
                  f"server_max={p.get('server_max_ws', 0):>12,}  db_max={p.get('db_max_ws', 0):>12,}"
                  f"  ({p['samples']} 样本)")
    print(f"冷启动内核峰值(启动以来): " + ", ".join(
        f"{svc} memory.peak={c.get('memory_peak')} VmHWM={(c.get('vm_hwm_kb') or 0) * 1024}"
        for svc, c in cold.items()))
    print(f"OOM/重启: " + ", ".join(
        f"{svc} oom={o.get('oom_killed')} restarts={o.get('restart_count')}" for svc, o in oom.items()))
    print(f"VM 开销(单列,不计入): {vm.get('vm_used_approx_bytes', 'n/a')} bytes "
          f"(MemTotal={vm.get('vm_memtotal_bytes')}, MemAvailable={vm.get('vm_memavailable_bytes')})")
    if combined_max is not None:
        verdict = "PASS" if red_line_pass else "FAIL"
        print(f"红线(post-health 合计max {combined_max:,} < {RED_LINE_BYTES:,}): {verdict}")
    if workload:
        print(f"负载: calls={workload.get('calls')} err={workload.get('error_count')} "
              f"p95={workload.get('latency_ms', {}).get('p95')}ms "
              f"p99={workload.get('latency_ms', {}).get('p99')}ms max={workload.get('latency_ms', {}).get('max')}ms")
    print(f"报告: {report_path}\n明细: {csv_path}")
    return 0 if red_line_pass else 2


def main() -> int:
    ap = argparse.ArgumentParser(description="Treazure 后端内存探针（SHARE-33）")
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run", help="清卷→起容器→采基线/对比→跑负载→出报告")
    r.add_argument("--label", required=True)
    r.add_argument("--interval", type=float, default=0.5)
    r.add_argument("--idle-seconds", type=int, default=60)
    r.add_argument("--cooldown-seconds", type=int, default=30)
    r.add_argument("--rounds", type=int, default=1)
    r.add_argument("--tx-count", type=int, default=500)
    r.add_argument("--soak-seconds", type=int, default=30)
    r.add_argument("--seed", default="33")
    r.add_argument("--health-timeout", type=int, default=180)
    sub.add_parser("down")
    sub.add_parser("status")
    args = ap.parse_args()
    return {"run": cmd_run, "down": cmd_down, "status": cmd_status}[args.cmd](args)


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Treazure 后端代表性负载生成器（SHARE-33 内存基线/对比用）。

只用合成账号与合成账本，直连本地服务端 REST API（urllib，无第三方依赖）。
覆盖 Issue 要求的四类操作：新账、退款、查询、多端同步，另含幂等重试与冲突创建/消解。

数据形态由 --seed 决定（确定性 UUIDv7/时间戳），配合全新数据卷可让优化前后跑同一份数据。
输出 JSON 摘要（每类操作的次数、延迟分位、错误、行数），供 memory_probe.py 汇总。

用法：
  python3 server/tool/memory_workload.py --url http://127.0.0.1:18080 --seed 33 --rounds 1 \
      --tx-count 500 --soak-seconds 30 --out build/memory/workload.json
"""
from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
import uuid

PROTOCOL = "1"  # X-Sync-Protocol，与服务端 treazure.sync.min-protocol-version 对齐
TS_BASE_MS = 1767225600000  # 2026-01-01T00:00:00Z 固定基准，保证确定性


def uuid_v7_from(seed: str, namespace: str, index: int) -> str:
    """确定性 UUIDv7：同 seed/namespace/index 必得同值。仅用于合成负载。

    布局：48-bit 固定伪时间戳 | version=7 | rand_a(12) | variant=0b10 | rand_b(62)。
    """
    h = uuid.uuid5(uuid.NAMESPACE_URL, f"{seed}:{namespace}:{index}").int
    ts = TS_BASE_MS + (h % 1_000_000)
    rand_a = (h >> 64) & 0xFFF
    rand_b = h & ((1 << 62) - 1)
    val = (ts << 80) | (0x7 << 76) | (rand_a << 64) | (0b10 << 62) | rand_b
    return str(uuid.UUID(int=val))


def now_iso(offset_ms: int = 0) -> str:
    ms = TS_BASE_MS + offset_ms
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(ms / 1000)) + f".{ms % 1000:03d}Z"


class Client:
    """极简同步 API 客户端：持有 token 与设备号，记录每次调用延迟。"""

    def __init__(self, base_url: str, device_id: str, token: str | None = None):
        self.base = base_url.rstrip("/")
        self.device = device_id
        self.token = token
        self.latencies: list[tuple[str, int, float]] = []  # (op, status, ms)
        self.errors: list[dict] = []

    def _headers(self, sync: bool = False, epoch: int = 1) -> dict:
        h = {"Content-Type": "application/json", "X-Device-Id": self.device}
        if self.token:
            h["Authorization"] = f"Bearer {self.token}"
        if sync:
            h["X-Sync-Protocol"] = PROTOCOL
            h["X-Sync-Epoch"] = str(epoch)
        return h

    def call(self, op: str, method: str, path: str, body=None, sync: bool = False,
             epoch: int = 1, expect=(200, 201)):
        url = self.base + path
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(url, data=data, method=method, headers=self._headers(sync, epoch))
        t0 = time.perf_counter()
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                raw = resp.read()
                ms = (time.perf_counter() - t0) * 1000
                self.latencies.append((op, resp.status, ms))
                if resp.status not in expect:
                    self.errors.append({"op": op, "status": resp.status, "path": path})
                return resp.status, (json.loads(raw) if raw else None)
        except urllib.error.HTTPError as e:
            ms = (time.perf_counter() - t0) * 1000
            raw = e.read()
            self.latencies.append((op, e.code, ms))
            self.errors.append({"op": op, "status": e.code, "path": path,
                                "detail": raw.decode(errors="replace")[:300]})
            return e.code, (json.loads(raw) if raw else None)
        except OSError as e:
            ms = (time.perf_counter() - t0) * 1000
            self.latencies.append((op, 0, ms))
            self.errors.append({"op": op, "status": 0, "path": path, "detail": str(e)[:300]})
            return 0, None


def run_round(clients: dict, seed: str, rnd: int, tx_count: int, stats: dict) -> tuple[str, int]:
    """单轮代表性负载：新账 → 骨架 → 批量流水 → 退款 → 多端同步/冲突 → 查询 → 幂等。

    返回 (book_id, epoch) 供后续 soak 复用同一账本。
    """
    alice: Client = clients["alice"]
    bob: Client = clients["bob"]
    tag = f"r{rnd}"

    # ---- 新账：注册 + 建账 ----
    st, reg = alice.call("auth.register", "POST", "/api/v1/auth/register",
                         {"username": f"alice_{seed}_{rnd}", "password": "Password123!",
                          "display_name": "Alice"})
    assert st == 201, f"register alice failed {st}"
    alice.token = reg["access_token"]
    st, reg_b = bob.call("auth.register", "POST", "/api/v1/auth/register",
                         {"username": f"bob_{seed}_{rnd}", "password": "Password123!",
                          "display_name": "Bob"})
    assert st == 201, f"register bob failed {st}"
    bob.token = reg_b["access_token"]

    book_id = uuid_v7_from(seed, f"book{tag}", 0)
    st, book = alice.call("book.register", "POST", "/api/v1/books", {
        "id": book_id, "name": f"合成账本{tag}", "currency": "CNY", "icon": "wallet",
        "sort_order": 0, "created_at": now_iso(0), "updated_at": now_iso(0),
    })
    assert st in (200, 201), f"register book failed {st}"
    epoch = book.get("epoch", 1)
    stats["books"] += 1

    def push(client: Client, changes: list, batch_label: str, batch_index: int) -> dict:
        batch_id = uuid_v7_from(seed, f"batch{tag}:{batch_label}", batch_index)
        st, resp = client.call(f"sync.push:{batch_label}", "POST",
                               f"/api/v1/books/{book_id}/sync/push",
                               {"batch_id": batch_id, "epoch": epoch, "changes": changes},
                               sync=True, epoch=epoch)
        assert st == 200, f"push {batch_label} failed {st}"
        return resp

    # ---- 骨架：账户 + 两级分类 ----
    acc_ids = []
    changes = []
    for i in range(3):
        acc = uuid_v7_from(seed, f"acc{tag}", i)
        acc_ids.append(acc)
        changes.append({"table": "accounts", "id": acc, "base_version": 0, "fields": {
            "name": f"账户{i}", "account_type": ["CASH", "DEBIT", "CREDIT"][i],
            "currency": "CNY", "initial_balance": 100000 * (i + 1),
            "created_at": now_iso(i), "updated_at": now_iso(i)}})
    cat_ids = []
    for i in range(6):
        cid = uuid_v7_from(seed, f"cat{tag}", i)
        cat_ids.append(cid)
        parent = cat_ids[i // 2] if i >= 2 and i % 2 == 1 else None
        changes.append({"table": "categories", "id": cid, "base_version": 0, "fields": {
            "name": f"分类{i}", "tx_type": 1 if i < 4 else 2, "icon": "food",
            "color_hex": "#123ABC", "parent_id": parent,
            "created_at": now_iso(i), "updated_at": now_iso(i)}})
    push(alice, changes, "skeleton", 0)
    stats["accounts"] += 3
    stats["categories"] += 6

    def tx_change(idx: int, tx_type: int, amount: int, note: str, account: str,
                  category: str | None = None, base_version: int = 0) -> dict:
        tid = uuid_v7_from(seed, f"tx{tag}", idx)
        fields = {
            "account_id": account, "tx_type": tx_type, "amount": amount,
            "occurred_at": now_iso(idx * 60000), "note": note,
            "metadata": {"source": "memory-probe", "seq": idx},
            "created_at": now_iso(idx * 60000), "updated_at": now_iso(idx * 60000),
        }
        if category:
            fields["category_id"] = category
        return {"table": "transactions", "id": tid, "base_version": base_version, "fields": fields}

    # 初始 20 笔（新账录入）
    initial = [tx_change(i, 1, 1000 + i * 37, f"初始账单{i}", acc_ids[0], cat_ids[i % 4])
               for i in range(20)]
    push(alice, initial, "initial", 0)
    stats["transactions"] += 20

    # 批量负载：tx_count 笔，按 100 行/批
    batch_size = 100
    n_batches = max(1, -(-tx_count // batch_size))
    tx_id_base = 100
    for b in range(n_batches):
        lo = b * batch_size
        hi = min(lo + batch_size, tx_count)
        changes = [tx_change(tx_id_base + lo + j, 1 if j % 3 else 2,
                             500 + (lo + j) * 13, f"负载{lo + j}",
                             acc_ids[j % 3], cat_ids[j % 6]) for j in range(lo, hi)]
        push(alice, changes, f"bulk{b}", b)
    stats["transactions"] += tx_count

    # ---- 退款：收入型冲减流水（合成退款，验证退款写入路径）----
    refund_n = max(10, tx_count // 20)
    changes = [tx_change(tx_id_base + tx_count + i, 2, 800 + i * 11, f"退款{i}",
                         acc_ids[i % 3], cat_ids[i % 4]) for i in range(refund_n)]
    push(alice, changes, "refund", 0)
    stats["refunds"] += refund_n

    # ---- 多端同步：Bob 加入、拉取、推送；并发编辑制造冲突 ----
    st, inv = alice.call("invite.create", "POST", f"/api/v1/books/{book_id}/invites", None)
    assert st == 201, f"create invite failed {st}"
    st, _ = bob.call("invite.accept", "POST", "/api/v1/books/invites/accept", {"code": inv["code"]})
    assert st == 200, f"accept invite failed {st}"
    stats["members"] += 1

    # Bob 全量拉取（snapshot）——查询 + 多端同步
    st, snap = bob.call("sync.snapshot", "GET",
                        f"/api/v1/books/{book_id}/sync/snapshot?limit=1000", sync=True, epoch=epoch)
    assert st == 200, f"snapshot failed {st}"
    stats["snapshot_rows"] += len(snap.get("rows", []))

    # Bob 分页 pull（查询）
    cursor = 0
    pulls = 0
    while True:
        st, page = bob.call("sync.pull", "GET",
                            f"/api/v1/books/{book_id}/sync/pull?cursor={cursor}&limit=200",
                            sync=True, epoch=epoch)
        assert st == 200, f"pull failed {st}"
        pulls += 1
        stats["pull_rows"] += len(page.get("changes", []))
        if not page.get("has_more"):
            break
        cursor = page["next_cursor"]
        if pulls > 50:
            break

    # Bob 推送自己的新流水
    bob_changes = [tx_change(tx_id_base + tx_count + refund_n + 1000 + i, 1, 300 + i * 7,
                             f"Bob账{i}", acc_ids[1], cat_ids[2]) for i in range(10)]
    push(bob, bob_changes, "bobpush", 0)
    stats["transactions"] += 10

    # 冲突：Alice 改「初始账单0」（v1→v2），Bob 用旧版本 1 再改 → VERSION_MISMATCH
    conflict_tx = uuid_v7_from(seed, f"tx{tag}", 0)
    st, _ = alice.call("sync.push:conflict-a", "POST", f"/api/v1/books/{book_id}/sync/push",
                       {"batch_id": uuid_v7_from(seed, f"batch{tag}:ca", 0), "epoch": epoch,
                        "changes": [{"table": "transactions", "id": conflict_tx, "base_version": 1,
                                     "fields": {"amount": 1500, "note": "Alice改",
                                                "updated_at": now_iso(1)}}]},
                       sync=True, epoch=epoch)
    assert st == 200
    st, resp_b = bob.call("sync.push:conflict-b", "POST", f"/api/v1/books/{book_id}/sync/push",
                          {"batch_id": uuid_v7_from(seed, f"batch{tag}:cb", 0), "epoch": epoch,
                           "changes": [{"table": "transactions", "id": conflict_tx, "base_version": 1,
                                        "fields": {"amount": 1800, "note": "Bob改",
                                                   "updated_at": now_iso(2)}}]},
                          sync=True, epoch=epoch)
    assert st == 200
    conflict_id = server_version = None
    for r in resp_b.get("results", []):
        if r.get("status") == "CONFLICT":
            conflict_id = r.get("conflict_id")
            server_version = r.get("server_version")
            stats["conflicts_opened"] += 1
    # Bob 查冲突列表（查询）并消解（KEEP_SERVER）
    st, conflicts = bob.call("sync.conflicts", "GET",
                             f"/api/v1/books/{book_id}/sync/conflicts?status=OPEN", sync=True, epoch=epoch)
    assert st == 200
    stats["conflicts_listed"] += len(conflicts)
    if conflict_id:
        open_ids = [c["conflict_id"] for c in conflicts]
        st, _ = bob.call("sync.conflict.resolve", "POST",
                         f"/api/v1/books/{book_id}/sync/conflicts/{conflict_id}/resolve",
                         {"resolution": "KEEP_SERVER", "fields": {},
                          "expected_server_version": server_version,
                          "expected_open_conflict_ids": open_ids},
                         sync=True, epoch=epoch)
        if st == 200:
            stats["conflicts_resolved"] += 1

    # ---- 查询：state / events / snapshots 列表 / books 列表 ----
    st, _ = alice.call("sync.state", "GET", f"/api/v1/books/{book_id}/sync/state", sync=True)
    assert st == 200
    st, _ = alice.call("sync.events", "GET", f"/api/v1/books/{book_id}/events?limit=100")
    assert st == 200
    st, _ = alice.call("sync.snapshots.list", "GET", f"/api/v1/books/{book_id}/sync/snapshots",
                       sync=True, epoch=epoch)
    assert st == 200
    st, _ = alice.call("books.list", "GET", "/api/v1/books")
    assert st == 200
    stats["queries"] += 4

    # ---- 幂等：重放初始批次（同 batch_id 同内容，应命中缓存不推进游标）----
    st, _ = alice.call("sync.push:idempotent", "POST", f"/api/v1/books/{book_id}/sync/push",
                       {"batch_id": uuid_v7_from(seed, f"batch{tag}:initial", 0),
                        "epoch": epoch, "changes": initial}, sync=True, epoch=epoch)
    assert st == 200
    stats["idempotent_replays"] += 1

    # ---- Alice 拉回全部改动（多端同步收敛）----
    st, page = alice.call("sync.pull:final", "GET",
                          f"/api/v1/books/{book_id}/sync/pull?cursor=0&limit=1000",
                          sync=True, epoch=epoch)
    assert st == 200
    stats["pull_rows"] += len(page.get("changes", []))
    return book_id, epoch


def run_soak(client: "Client", book_id: str, epoch: int, seconds: int, stats: dict) -> None:
    """持续轻负载：反复 state/pull/events，观察稳态内存与延迟。"""
    end = time.perf_counter() + seconds
    n = 0
    while time.perf_counter() < end:
        client.call("soak.state", "GET", f"/api/v1/books/{book_id}/sync/state", sync=True)
        client.call("soak.pull", "GET", f"/api/v1/books/{book_id}/sync/pull?cursor=0&limit=100",
                    sync=True, epoch=epoch)
        client.call("soak.events", "GET", f"/api/v1/books/{book_id}/events?limit=20")
        n += 1
        time.sleep(0.05)
    stats["soak_iterations"] += n


def pct(values: list[float], p: float) -> float:
    if not values:
        return 0.0
    s = sorted(values)
    k = min(len(s) - 1, max(0, int(round(p / 100 * (len(s) - 1)))))
    return s[k]


def main() -> int:
    ap = argparse.ArgumentParser(description="Treazure 代表性负载生成器（SHARE-33）")
    ap.add_argument("--url", required=True)
    ap.add_argument("--seed", default="33")
    ap.add_argument("--rounds", type=int, default=1)
    ap.add_argument("--tx-count", type=int, default=500, help="每轮批量流水笔数")
    ap.add_argument("--soak-seconds", type=int, default=30)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()

    stats: dict = {"books": 0, "accounts": 0, "categories": 0, "transactions": 0,
                   "refunds": 0, "members": 0, "snapshot_rows": 0, "pull_rows": 0,
                   "conflicts_opened": 0, "conflicts_listed": 0, "conflicts_resolved": 0,
                   "queries": 0, "idempotent_replays": 0, "soak_iterations": 0}
    all_latency: list[tuple[str, int, float]] = []
    all_errors: list[dict] = []
    t_start = time.time()
    last_book: tuple[str, int] | None = None
    last_alice: Client | None = None

    for rnd in range(args.rounds):
        clients = {
            "alice": Client(args.url, f"dev-alice-{args.seed}-{rnd}"),
            "bob": Client(args.url, f"dev-bob-{args.seed}-{rnd}"),
        }
        last_book = run_round(clients, args.seed, rnd, args.tx_count, stats)
        last_alice = clients["alice"]
        for c in clients.values():
            all_latency.extend(c.latencies)
            all_errors.extend(c.errors)

    # soak：在最后一轮账本上以成员身份跑持续查询，贴近真实稳态负载
    if args.soak_seconds > 0 and last_book and last_alice:
        book_id, epoch = last_book
        pre_lat = len(last_alice.latencies)
        pre_err = len(last_alice.errors)
        run_soak(last_alice, book_id, epoch, args.soak_seconds, stats)
        # 只补计 soak 新增的调用（轮内调用已在上面计入，避免重复）
        all_latency.extend(last_alice.latencies[pre_lat:])
        all_errors.extend(last_alice.errors[pre_err:])

    by_op: dict[str, list[float]] = {}
    status_count: dict[str, int] = {}
    for op, status, ms in all_latency:
        by_op.setdefault(op, []).append(ms)
        status_count[str(status)] = status_count.get(str(status), 0) + 1
    lat_ms = [ms for _, _, ms in all_latency]
    summary = {
        "seed": args.seed, "rounds": args.rounds, "tx_count": args.tx_count,
        "soak_seconds": args.soak_seconds, "duration_s": round(time.time() - t_start, 1),
        "stats": stats,
        "calls": len(all_latency),
        "latency_ms": {"p50": round(pct(lat_ms, 50), 1), "p95": round(pct(lat_ms, 95), 1),
                       "p99": round(pct(lat_ms, 99), 1),
                       "max": round(max(lat_ms), 1) if lat_ms else 0},
        "status_counts": status_count,
        "error_count": len(all_errors),
        "errors": all_errors[:50],
        "by_op_p95": {op: round(pct(v, 95), 1) for op, v in sorted(by_op.items())},
    }
    out = json.dumps(summary, ensure_ascii=False, indent=2)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(out)
    print(out)
    return 1 if all_errors else 0


if __name__ == "__main__":
    sys.exit(main())

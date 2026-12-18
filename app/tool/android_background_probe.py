"""Measure an already-running Treazure release on a named test device.

Foreground the app and exercise the flow first. This does not install, start,
clear or log into it. The single device interaction is Home. Emits JSON lines.
"""
import argparse
import json
import re
import subprocess
import time


def parse_meminfo(report):
    result = {}
    for label in ("PSS", "RSS", "SWAP PSS"):
        match = re.search(r"\bTOTAL " + label + r":\s*(\d+)\b", report)
        if match is None:
            raise ValueError(f"Missing TOTAL {label}; cannot verify budget")
        result[label.lower().replace(" ", "_") + "_kib"] = int(match.group(1))
    # App Summary categories are Android accounting bins, not Dart/Java object
    # sizes. In particular System can include SwapPss on recent API levels.
    categories = {}
    for label in ("Java Heap", "Native Heap", "Code", "Stack", "Graphics",
                  "Private Other", "System"):
        match = re.search(r"^\s*" + label + r":[ \t]*(\d+)(?:[ \t]+(\d+))?", report, re.M)
        if match:
            categories[label] = {"pss_kib": int(match.group(1))}
            if match.group(2):
                categories[label]["rss_kib"] = int(match.group(2))
    if categories:
        result["summary"] = categories
    return result


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--serial", required=True)
    args.add_argument("--package", default="com.isharechat.treazure")
    args.add_argument("--scenario", required=True)
    args.add_argument("--interval", type=int, default=5)
    opt = args.parse_args()
    if opt.interval < 1:
        args.error("interval must be positive")

    def shell(*cmd):
        return subprocess.check_output(
            ["adb", "-s", opt.serial, "shell", *cmd], text=True, timeout=20,
        ).strip()

    def emit(**fields):
        print(json.dumps(fields, ensure_ascii=False), flush=True)

    def pids():
        return sorted(int(x) for x in shell("pidof", opt.package).split())

    def foreground():
        lines = shell("dumpsys", "activity", "activities").splitlines()
        resumed = [s for s in lines if "topResumedActivity" in s or "mResumedActivity" in s]
        return any(opt.package + "/" in line for line in resumed)

    if not foreground():
        raise SystemExit("Open the app on the test device before recording.")
    pid = pids()
    if not pid:
        raise SystemExit("Missing target process.")
    emit(scenario=opt.scenario, model=shell("getprop", "ro.product.model"),
         sdk=shell("getprop", "ro.build.version.sdk"), pid=pid,
         foreground=parse_meminfo(shell("dumpsys", "meminfo", opt.package)))
    shell("input", "keyevent", "KEYCODE_HOME")
    begin = time.monotonic()
    samples = []
    for secs in sorted({30, 60, 120} | set(range(30, 121, opt.interval))):
        time.sleep(max(0, begin + secs - time.monotonic()))
        if pids() != pid or foreground():
            raise SystemExit("Process restarted/died, or app resumed: sample invalid.")
        sample = parse_meminfo(shell("dumpsys", "meminfo", opt.package))
        emit(elapsed_s=round(time.monotonic() - begin, 2), **sample)
        samples.append(sample)
    peak = max(s["pss_kib"] for s in samples) * 1024
    emit(sample_count=len(samples), sampled_peak_pss_bytes=peak,
         sampled_peak_rss_bytes=max(s["rss_kib"] for s in samples) * 1024,
         limit_bytes=100_000_000, pss_pass=peak <= 100_000_000)
    return 0 if peak <= 100_000_000 else 1


if __name__ == "__main__":
    raise SystemExit(main())

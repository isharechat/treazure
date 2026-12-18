"""Read macOS host footprint for the dedicated Simulator replay only."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import time

BUNDLE = 'com.isharechat.treazure'


def simctl(*args):
    env = dict(os.environ, SIMCTL_CHILD_TREAZURE_QA='1',
               SIMCTL_CHILD_TREAZURE_REPLAY='1')
    return subprocess.check_output(
        ['xcrun', 'simctl', *args], text=True, env=env, timeout=35,
    ).strip()


def launch(sim, app, *flags):
    result = simctl('launch', *flags, sim, app)
    return int(result.split(': ')[-1])


def footprint(pid):
    process = subprocess.check_output(
        ['ps', '-ww', '-p', str(pid), '-o', 'comm='], text=True)
    if 'Runner.app/Runner' not in process:
        raise RuntimeError('Lost simulator app process')
    report = subprocess.check_output(
        ['footprint', '-p', str(pid), '-f', 'bytes'], text=True, timeout=8)
    value = re.search(r'\bphys_footprint:\s*([\d,]+) B\b', report)
    if not value:
        raise RuntimeError('Missing phys_footprint in bytes')
    return int(value.group(1).replace(',', ''))


def record(sim, out):
    logs = [out / f'{stream}.log' for stream in ('stdout', 'stderr')]

    def marker(event, number):
        return any(p.exists() and f'TZ_SIM {event} {number}' in
                   p.read_text(errors='replace') for p in logs)

    pid = launch(sim, BUNDLE, '--stdout=' + str(logs[0]), '--stderr=' + str(logs[1]))
    print('Simulator only, Debug', pid, flush=True)
    for number in range(1, 4):
        if number > 1 and launch(sim, BUNDLE) != pid:
            raise RuntimeError('Resumed with a different PID')
        for _ in range(75):
            time.sleep(.5)
            if marker('active', number):
                break
        else:
            raise RuntimeError('No foreground exercise confirmation')
        print('Active round', number, 'bytes', footprint(pid), flush=True)
        if launch(sim, 'com.apple.Preferences') == pid:
            raise RuntimeError('Could not background the test app')
        start = time.monotonic()
        snapshots = []
        for seconds in range(30, 121, 5):
            time.sleep(max(0, start + seconds - time.monotonic()))
            if not marker('paused', number) or marker('resumed', number):
                raise RuntimeError('Not continuously in the background')
            size = footprint(pid)
            snapshots.append(dict(pid=pid, time_s=round(time.monotonic()-start, 2),
                                  bytes=size))
            (out / f'round-{number}.json').write_text(json.dumps(snapshots, indent=2))
        print('Complete', number, 'peak', max(r['bytes'] for r in snapshots), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sim', required=True, help='Isolated simulator UDID')
    parser.add_argument('--out', required=True, type=Path)
    opt = parser.parse_args()
    if not re.fullmatch(r'[A-Fa-f0-9-]{36}', opt.sim):
        parser.error('Specify an explicit QA simulator UDID')
    dest = opt.out.resolve()
    dest.mkdir(parents=True, exist_ok=True)
    if any(dest.iterdir()):
        parser.error('Use an empty output directory to preserve earlier samples')
    record(opt.sim, dest)

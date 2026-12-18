"""Reproduce the v1 release scenarios on a dedicated, seeded 1080x2400 AVD."""
import argparse
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import time

PKG = 'com.isharechat.treazure'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('mode', choices=('frames', 'memory', 'check'))
parser.add_argument('--serial', required=True)
parser.add_argument('--out', required=True, type=Path)
parser.add_argument('--rounds', type=int, default=3)
opt = parser.parse_args()
if not opt.serial.startswith('emulator-'):
    parser.error('Use only a dedicated test emulator with the local QA ledger')
opt.out.mkdir(exist_ok=True, parents=True)
adb = ['adb', '-s', opt.serial]


def shell(*cmd):
    return subprocess.check_output([*adb, 'shell', *map(str, cmd)], text=True,
                                   timeout=30).strip()


def shot(name):
    with (opt.out / (name+'.png')).open('wb') as dest:
        subprocess.run([*adb, 'exec-out', 'screencap', '-p'], stdout=dest, check=True)


def tap(x, y, duration=.23):
    shell('input', 'tap', x, y)
    time.sleep(duration)


def back():
    shell('input', 'keyevent', 4)
    time.sleep(.55)


def measure(label, action):
    time.sleep(.55)
    begin = int(shell('date', '+%s%3N')) * 1000
    action()
    time.sleep(.65)
    end = int(shell('date', '+%s%3N')) * 1000
    windows.append((label, begin, end))
    if opt.mode == 'check':
        (opt.out / (label + '.txt')).write_text(shell('dumpsys','meminfo','-d',PKG))
        shot(label)


def scroll():
    for start, end in [(1770, 670)] * 4 + [(670, 1770)] * 5:
        shell('input', 'swipe', 520, start, 520, end, 365)
        time.sleep(.26)


def tabs():
    for _ in range(7):
        tap(800, 2255, .17)
        tap(281, 2255, .17)


def drawer():
    for _ in range(3):
        tap(540, 2255, .47)
        back()
    tap(540, 2255, .52)


def categories():
    for _ in range(5):
        for x in [350, 540, 742, 150]:
            tap(x, 542, .106)


def keyboard():
    for _ in range(5):
        for x, y in [(145, 1800), (405, 1800), (923, 1800), (923, 1800)]:
            tap(x, y, .082)
    tap(150, 1800)
    tap(395, 1800)


def stats():
    for _ in range(3):
        tap(863, 210, .48)
        back()


def summarize(frames, hz):
    n = len(frames)
    if n < 1:
        raise RuntimeError('No FrameTiming samples')
    budget = 1000000 / hz
    result = dict(n=n, hz=hz)
    for j, name in enumerate(['build', 'raster', 'total'], 1):
        data = sorted(f[j] for f in frames)
        for q in (95, 99, 100):
            result[f'{name}_p{q}_ms'] = data[math.ceil(q*n/100)-1] / 1000
        result[name+'_miss'] = sum(v > budget for v in data)
    result['over'] = sum(max(f[1:3]) > budget for f in frames)
    result['over_pct'] = round(result['over'] * 100/n, 2)
    return result


if '1080x2400' not in shell('wm', 'size') or '420' not in shell('wm', 'density'):
    parser.error('Coordinates are specific to the reference AVD')
pid = None
windows = []
for i in range(opt.rounds):
    shell('am', 'start', '-W', '-n', PKG+'/.MainActivity')
    time.sleep(2.5)
    current = shell('pidof', PKG)
    if not current or (pid is not None and current != pid):
        raise RuntimeError('Process was lost')
    pid = current
    if i == 0:
        shot('initial')
    print('round', i+1, 'pid', pid, flush=True)
    measure('scroll', scroll)
    measure('tabs', tabs)
    measure('stats', stats)
    measure('drawer', drawer)
    measure('categories', categories)
    measure('keyboard', keyboard)
    back()
    if i == 0:
        shot('return')
        if opt.mode == 'check':
            (opt.out / 'return.txt').write_text(shell('dumpsys','meminfo','-d',PKG))
    if opt.mode == 'memory':
        with (opt.out/f'memory-{i+1}.jsonl').open('w') as dest:
            r = subprocess.run([sys.executable, str(Path(__file__).with_name(
                'android_background_probe.py')), '--serial', opt.serial,
                '--scenario', 'scroll tabs stats drawer categories keyboard'],
                stdout=dest)
        if r.returncode not in (0, 1):
            raise RuntimeError('Sample failed')
        peak = json.loads((opt.out/f'memory-{i+1}.jsonl').read_text().splitlines()[-1])
        if peak.get('sample_count') != 19:
            raise RuntimeError('Incomplete round')
        print(peak, flush=True)
    if shell('pidof', PKG) != pid:
        raise RuntimeError('Process restarted')
    if opt.mode == 'frames':
        time.sleep(1.4)
        logs = subprocess.check_output([*adb, 'logcat', '-d', '--pid='+pid,
                                       '-s', 'flutter:I'], text=True)
        batches = re.findall(r'TZQA ([0-9.]+) (\[.*\])', logs)
        if not batches:
            raise RuntimeError('Use the separate measure_release.dart entry point')
        hz = float(batches[0][0])
        raw = [frame for _, part in batches for frame in json.loads(part)]
        if i == 0:
            data = {k: [] for k, _, _ in windows}
        for key, a, b in windows[-6:]:
            selected = [f for f in raw if a <= f[0] <= b]
            if not selected:
                raise RuntimeError(f'Missing {key} frames in round {i+1}')
            data[key].extend(selected)
        (opt.out/'samples.json').write_text(json.dumps(dict(windows=windows, data=data)))
        summary = {k: summarize(v, hz) for k, v in data.items()}
        (opt.out/'summary.json').write_text(json.dumps(summary, indent=2))
        print(summary, flush=True)

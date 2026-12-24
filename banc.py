"""banc.py: builds the variants of Color and an empty application, starts them
in turn, and prints the medians of each step, in ms from the start of the
process. Variants: base (the sources), and one per *.patch beside this file."""
import json, os, platform, shutil, statistics as st, subprocess, sys, time
from pathlib import Path

here = Path(__file__).resolve().parent
mac = platform.system() == 'Darwin'
source = Path(os.environ['SOURCES']); flutter = os.environ['FLUTTER']
work = Path(os.environ['RUNNER_TEMP']) / 'banc'; work.mkdir(exist_ok=True)
system = 'macos' if mac else 'windows'


def run(*command, **more):
    print('$', ' '.join(str(c) for c in command), flush=True)
    done = subprocess.run([str(c) for c in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding='utf-8', errors='replace', **more)
    if done.returncode:
        print(done.stdout[-6000:]); sys.exit(done.returncode)
    return done.stdout


def core_of(root, name):
    env = dict(os.environ, CARGO_TARGET_DIR=str(work / 'cargo'))
    core = root / 'prototypes/native-swift-rust/core'
    run('cargo', 'rustc', '--release', '--lib', '--offline', '--frozen', '--no-default-features', '--features', 'deflate', '--crate-type', 'cdylib', cwd=str(core), env=env)
    file = 'libedupaint_core.dylib' if mac else 'edupaint_core.dll'
    kept = work / (name + '-' + file); shutil.copy2(str(work / 'cargo/release' / file), str(kept))
    return kept


def build(root, app, name, core):
    env = dict(os.environ)
    if core: env['EDUPAINT_CORE_LIBRARY'] = str(core)
    run(flutter, 'pub', 'get', cwd=str(app), env=env)
    run(flutter, 'build', system, '--release', '--no-pub', cwd=str(app), env=env)
    if mac:
        built = next((app / 'build/macos/Build/Products/Release').glob('*.app'))
        place = work / 'apps' / name / built.name; place.parent.mkdir(parents=True)
        run('ditto', built, place)
        if core:
            inside = place / 'Contents/Frameworks/libedupaint_core.dylib'; shutil.copy2(str(core), str(inside))
            run('codesign', '--force', '--sign', '-', inside)
            run('codesign', '--force', '--sign', '-', '--entitlements', app / 'macos/Runner/Release.entitlements', place)
        return next((place / 'Contents/MacOS').iterdir())
    built = next((app / 'build/windows').glob('*/runner/Release'))
    place = work / 'apps' / name; shutil.copytree(str(built), str(place))
    if core: shutil.copy2(str(core), str(place / 'edupaint_core.dll'))
    return next(place.glob('*.exe'))


programs = {}
patches = sorted(p for p in here.glob('*.patch') if not (mac and p.stem.endswith('-windows')))
for name, patch in [('base', None)] + [(p.stem, p) for p in patches]:
    root = work / 'src' / name
    shutil.copytree(str(source), str(root), ignore=shutil.ignore_patterns('.git', 'panneaux'))
    if patch: run('git', 'apply', '--whitespace=nowarn', patch, cwd=str(root))
    app = root / 'prototypes/flutter-rust'
    run(sys.executable, here / 'tracer.py', app, 'x')
    programs[name] = build(root, app, name, core_of(root, name))
run(flutter, 'create', '--platforms', system, '--project-name', 'temoin', 'temoin', cwd=str(work))
shutil.rmtree(str(work / 'temoin/test'), ignore_errors=True)
shutil.copy2(str(here / 'temoin.dart'), str(work / 'temoin/lib/main.dart'))
shutil.copy2(str(work / 'src/base/prototypes/flutter-rust/lib/mark.dart'), str(work / 'temoin/lib/mark.dart'))
programs['vide'] = build(None, work / 'temoin', 'vide', None)


for switches in [v for v in os.environ.get('SWITCHES', '').split(' ') if v]:
    if switches.partition('@')[0] in programs: programs[switches] = programs[switches.partition('@')[0]]


for name in (os.environ.get('MICRO', '').split()):
    shutil.copy2(str(here / (name + '.dart')), str(work / 'temoin/lib' / (name + '.dart')))
    run(flutter, 'build', system, '--release', '-t', 'lib/' + name + '.dart', cwd=str(work / 'temoin'))
    if mac: program = next((work / 'temoin/build/macos/Build/Products/Release').glob('*.app/Contents/MacOS/*'))
    else: program = next((work / 'temoin/build/windows').glob('*/runner/Release/*.exe'))
    for more in ([{}, {'MENUS': 'tous'}] if mac else [{}, {}]):
        try: print(subprocess.run([str(program)], env=dict(os.environ, **more), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, encoding='utf-8', errors='replace', timeout=90).stdout, flush=True)
        except subprocess.TimeoutExpired: print('RESULTAT trop long', name)


def start(program, name):
    env = dict(os.environ, COLOR_MARKS_EXIT='1', COLOR_X=name.partition('@')[2])
    at = time.time()
    p = subprocess.Popen([str(program)], env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, encoding='utf-8', errors='replace')
    try: said, more = p.communicate(timeout=60)
    except subprocess.TimeoutExpired:
        p.kill(); said, more = p.communicate(); print('trop long', program, said[-500:], more[-1500:])
    got = {}
    for line in (said + more).splitlines():
        words = line.split(' ')
        if words[0] == 'MARK' and len(words) == 3 and words[2] != 'end':
            got.setdefault(words[2], int(words[1]) / 1000 - at * 1000)
    return got


def table(title, seen):
    out = {n: {k: st.median(g[k] for g in v if k in g) for k in {k for g in v for k in g}} for n, v in seen.items()}
    steps = sorted({k for v in out.values() for k in v}, key=lambda k: min(v[k] for v in out.values() if k in v))
    print('\nRESULTAT ' + title); print('RESULTAT %-16s' % 'ms' + ''.join('%12s' % n.replace('essai@', '')[-11:] for n in out))
    for k in steps: print('RESULTAT %-16s' % k + ''.join('%12s' % ('%.0f' % v[k] if k in v else '-') for v in out.values()))
    for step in ('frame0.shown', 'frame1.shown', 'ready'):
        for n, v in seen.items():
            got = sorted(g[step] for g in v if step in g)
            if len(got) > 3: print('RESULTAT quartiles %-13s %-28s min %5.0f  q1 %5.0f  med %5.0f  q3 %5.0f  n %d' % (step, n, got[0], got[len(got) // 4], st.median(got), got[len(got) * 3 // 4], len(got)))
    print('RESULTAT étendue ', {n: [round(g.get('frame0.shown', -1)) for g in v] for n, v in seen.items()}, flush=True)


if mac and os.environ.get('PILES'):  # where the threads of Color are, each millisecond of its start
    for n in ('base', 'vide'):
        for k in range(3):
            file = work / ('pile-%s-%d.txt' % (n, k))
            watcher = subprocess.Popen(['sudo', 'sample', Path(programs[n]).name, '4', '1', '-wait', '-mayDie', '-fullPaths', '-file', str(file)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(2); p = subprocess.Popen([str(programs[n])], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            try: watcher.wait(40)
            except subprocess.TimeoutExpired: watcher.kill()
            p.kill(); time.sleep(1)
turns = int(os.environ.get('TURNS', '15'))
print('RESULTAT', platform.platform(), os.cpu_count())
first = {n: [start(p, n)] for n, p in programs.items()}
table('le tout premier', first)
if mac:
    cold = {n: [] for n in programs if '@' not in n}
    for _ in range(5):
        for n, p in programs.items():
            if '@' in n: continue
            subprocess.run(['sudo', 'purge']); time.sleep(1); cold[n].append(start(p, n))
    table('à froid (le cache du disque vidé)', cold)
hot = {n: [] for n in programs}
for _ in range(turns):
    for n, p in programs.items(): hot[n].append(start(p, n)); time.sleep(.3)
table('à chaud', hot)
json.dump({'premier': first, 'chaud': hot, 'froid': cold if mac else None}, open(str(work / 'mesures.json'), 'w'))

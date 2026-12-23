"""Starts Color and two witnesses in turn, on new simulators, and writes how
long each stage takes, and how busy the Mac is meanwhile."""
import importlib.util, json, os, re, subprocess, sys, threading, time
from pathlib import Path

MACHINE = int(os.environ.get('MACHINE', '0'))
TOURS = int(os.environ.get('TOURS', '3'))
PATIENCE = float(os.environ.get('PATIENCE', '900'))
out = Path(os.environ['RUNNER_TEMP']) / 'mesures'
out.mkdir(parents=True, exist_ok=True)
DEVICES = Path(os.environ.get('DEVICES', str(Path.home() / 'Library/Developer/CoreSimulator/Devices')))
built = Path(os.environ['COLOR_LOCAL_BUILD']) / 'mobiles/ios-applications/Color-essai.app'
witnesses = Path(os.environ['RUNNER_TEMP']) / 'temoins'
APPS = {'color': (built, 'fr.aisml.color'), 'flutter': (witnesses / 'Flutter.app', 'fr.aisml.temoin'),
        'natif': (witnesses / 'Natif.app', 'fr.aisml.natif')}
NAMES = list(APPS)


def ask(command, timeout=1500):
    start = time.time()
    try:
        done = subprocess.run([str(c) for c in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              universal_newlines=True, timeout=timeout)
        code, text = done.returncode, done.stdout
    except (OSError, subprocess.TimeoutExpired) as error:
        code, text = 127, str(error)
    return code, text, round(time.time() - start, 1)


def simctl(*words, **more):
    return ask(('xcrun', 'simctl') + words, **more)


def note(**fields):
    fields['machine'] = MACHINE
    line = json.dumps(fields, ensure_ascii=False)
    with open(out / 'mesures.jsonl', 'a', encoding='utf-8') as file:
        file.write(line + '\n')
    print('RESULTAT ' + line, flush=True)


busy = []  # (time, share of the processors in use, load, swap in Mo)


def watch():
    while True:
        _, text, _ = ask(('top', '-l', '2', '-s', '3', '-n', '6', '-o', 'cpu', '-stats', 'command,cpu'), 120)
        idle = re.findall(r'([\d.]+)% idle', text)
        swap = re.search(r'used = ([\d.]+)M', ask(('sysctl', 'vm.swapusage'), 60)[1])
        busy.append((time.time(), round(100 - float(idle[-1]), 1) if idle else None,
                     round(os.getloadavg()[0], 1), float(swap[1]) if swap else None))
        with open(out / 'machine.txt', 'a', encoding='utf-8') as file:
            file.write('%.0f %s\n%s\n' % (time.time(), busy[-1][1:], text[text.rfind('Processes:'):]))
        time.sleep(8)


def during(start, end):
    """How busy the Mac was between two times: the mean, the worst load, the swap."""
    seen = [b for b in busy if start <= b[0] <= end + 12]
    used = [b[1] for b in seen if b[1] is not None]
    return {'occupe': round(sum(used) / len(used)) if used else None,
            'charge': max((b[2] for b in seen), default=None),
            'echange_mo': max((b[3] or 0 for b in seen), default=None)}


def traces(udid, name):
    """The trace of `name`, read on the disk without asking the simulator."""
    for file in (DEVICES / udid / 'data/Containers/Data/Application').glob('*/tmp/trace.txt'):
        try:
            lines = [line.split(' ', 2) for line in file.read_text(encoding='utf-8').splitlines()]
        except OSError:
            continue
        if lines and len(lines[0]) == 3 and lines[0][1] == name:
            return file, [(float(line[0]), line[2]) for line in lines if len(line) == 3]
    return None, []


def cpu_time(pid):
    found = re.search(r'(?:(\d+):)?(\d+):([\d.]+)', ask(('ps', '-o', 'time=', '-p', pid), 60)[1])
    return round(int(found[1] or 0) * 3600 + int(found[2]) * 60 + float(found[3]), 1) if found else None


def launch(udid, name, **what):
    """One start: what the simulator takes, what the application takes."""
    old, _ = traces(udid, name)
    if old:
        old.unlink()
    start = time.time()
    code, text, asked = simctl('launch', udid, APPS[name][1])
    pid = (re.search(r': (\d+)', text) or [None, None])[1]
    folder = {}

    def container():  # the question the trial of Color asks, and stops asking after two minutes
        folder['code'], _, folder['s'] = simctl('get_app_container', udid, APPS[name][1], 'data')
    question = threading.Thread(target=container)
    question.start()
    steps, sampled = [], False
    while time.time() - start < PATIENCE:
        steps = traces(udid, name)[1]
        if any(step == 'fin' for _, step in steps):
            break
        if not sampled and pid and time.time() - start > asked + 60:
            sampled = True
            ask(('sample', pid, '3', '-file', out / ('pile-%s-%s-%d.txt' % (udid[:4], name, start))), 180)
        time.sleep(0.5)
    end = time.time()
    question.join()
    first = {}
    for at, step in steps:
        first.setdefault(step, round(at - start, 1))
    note(quoi='lancement', app=name, code=code, commande_s=asked, dossier_s=folder['s'], dossier_code=folder['code'],
         main_s=first.get('main'), fin_s=first.get('fin'), processeur_s=cpu_time(pid) if pid else None,
         etapes=first, **what, **during(start, end))
    simctl('terminate', udid, APPS[name][1])


def main():
    sources = Path(os.environ['SOURCES'])
    sys.path.insert(0, str(sources / 'scripts/macos'))
    spec = importlib.util.spec_from_file_location('essayer', str(sources / 'scripts/macos/essayer-ios.py'))
    trial = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(trial)

    class Quiet:
        keep = say = staticmethod(lambda *a: None)
    listing = trial.simulators(Quiet)
    runtime = trial.ios_runtime(listing)
    note(quoi='machine', ios=runtime['version'], processeurs=os.cpu_count(),
         memoire=ask(('sysctl', '-n', 'hw.memsize'))[1].strip())
    threading.Thread(target=watch, daemon=True).start()
    simctl('shutdown', 'all')
    for tour in range(TOURS):
        pair = []
        for rank, family in enumerate(('iPad', 'iPhone')):
            kind = trial.device_type(listing, runtime, family)
            udid = simctl('create', 'Mesure %s' % family, kind['identifier'], runtime['identifier'])[1].strip().split('\n')[-1]
            pair.append(udid)
            start = time.time()
            _, _, boot = simctl('boot', udid)
            _, _, ready = simctl('bootstatus', udid, '-b')
            what = {'tour': tour, 'appareil': family, 'puce': udid[:4]}
            note(quoi='demarrage', boot_s=boot, pret_s=round(time.time() - start, 1), **what, **during(start, time.time()))
            turn = (MACHINE * TOURS * 2 + MACHINE + tour * 2 + rank) % 3
            order = NAMES[turn:] + NAMES[:turn]
            for place, name in enumerate(order):
                code, text, took = simctl('install', udid, APPS[name][0])
                note(quoi='installation', app=name, code=code, s=took, dit=text.strip()[-200:], rang=place, **what)
                launch(udid, name, rang=place, fois=1, **what)
            for name in order:
                launch(udid, name, rang=9, fois=2, **what)
        if tour == TOURS - 1:  # the same Color, the same device, a Mac made busier and busier
            for load in (0, 6, 12, 24, 48):
                hogs = [subprocess.Popen(['yes'], stdout=subprocess.DEVNULL) for _ in range(load)]
                time.sleep(3)
                for again in range(2):
                    for name in NAMES:
                        launch(pair[0], name, rang=9, fois=3 + again, voisins=load, tour=tour, appareil='iPad', puce=pair[0][:4])
                for hog in hogs:
                    hog.kill()
        for udid in pair:
            simctl('shutdown', udid)
            simctl('delete', udid)


main()

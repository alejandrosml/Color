"""The trial of the iPhone and the iPad as it was on 23 December at 13:13,
line for line, on new simulators. Beside it, what it could not see: how long
each question to the simulator takes, and, read on the disk without asking
the simulator, whether Color had answered."""
import importlib.util, json, os, re, subprocess, sys, time
from pathlib import Path

MACHINE = int(os.environ.get('MACHINE', '0'))
TOURS = int(os.environ.get('TOURS', '3'))
out = Path(os.environ['RUNNER_TEMP']) / 'mesures'
out.mkdir(parents=True, exist_ok=True)
DEVICES = Path(os.environ.get('DEVICES', str(Path.home() / 'Library/Developer/CoreSimulator/Devices')))
sources = Path(os.environ['SOURCES'])
sys.path.insert(0, str(sources / 'scripts/macos'))
spec = importlib.util.spec_from_file_location('ancien', str(Path(__file__).with_name('ancien-essayer.py')))
old = importlib.util.module_from_spec(spec)
spec.loader.exec_module(old)
now = {}


def note(**fields):
    line = json.dumps(dict(fields, machine=MACHINE, **now), ensure_ascii=False)
    with open(out / 'rejoue.jsonl', 'a', encoding='utf-8') as file:
        file.write(line + '\n')
    print('RESULTAT ' + line, flush=True)


def timed(function, place):
    def call(*args, **more):
        command = [str(part) for part in args[place]]
        start = time.time()
        if 'launch' in command:
            now['depuis'] = start
        answer = function(*args, **more)
        code = answer[0] if isinstance(answer, tuple) else answer
        if 'simctl' in command:
            word = command[command.index('simctl') + 1]
            took = time.time() - start
            if took > 20 or word in ('launch', 'get_app_container', 'boot'):
                note(quoi='commande', mot=word, s=round(took, 1), code=code,
                     lancement_a=round(start - now['depuis'], 1) if 'depuis' in now else None)
        return answer
    return call


def on_disk(udid):
    """What Color wrote, and when, counted from its launch."""
    since = now.get('depuis', 0)
    found = {}
    for folder in (DEVICES / udid / 'data/Containers/Data/Application').glob('*'):
        for name in ('color-essai.json', 'color-essai-etapes.json'):
            file = folder / 'Library/Application Support' / name
            if file.exists():
                found[name] = round(file.stat().st_mtime - since, 1)
                if name == 'color-essai.json':
                    found['reussi'] = json.loads(file.read_text(encoding='utf-8')).get('passed')
        trace = folder / 'tmp/trace.txt'
        if trace.exists():
            for line in trace.read_text(encoding='utf-8').splitlines():
                parts = line.split(' ', 2)
                if len(parts) == 3 and parts[2] in ('main', 'fin'):
                    found['trace ' + parts[2]] = round(float(parts[0]) - since, 1)
    return found


log = old.device_log


def device_log(journal, udid, label, what):
    if what == 'essai':
        pid = subprocess.run(['pgrep', '-n', '-x', 'Runner'], stdout=subprocess.PIPE, universal_newlines=True).stdout.strip()
        cpu = subprocess.run(['ps', '-o', 'time=', '-p', pid], stdout=subprocess.PIPE, universal_newlines=True).stdout.strip() if pid else None
        note(quoi='verite', regarde_a=round(time.time() - now['depuis'], 1), disque=on_disk(udid), processeur=cpu, charge=round(os.getloadavg()[0]))
        if pid and 'color-essai.json' not in on_disk(udid):
            subprocess.run(['sample', pid, '3', '-file', str(out / ('pile-%s-%s.txt' % (udid[:4], label)))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', str(out / ('ecran-%s-%s.png' % (udid[:4], label)))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    log(journal, udid, label, what)


old.output = timed(old.output, 0)
old.output_apart = timed(old.output_apart, 0)
old.run = timed(old.run, 2)
old.device_log = device_log




def main():
    journal = old.Journal(Path(os.environ['TRAVAIL']), 'rejoue')
    apps = Path(os.environ['COLOR_LOCAL_BUILD']) / 'mobiles/ios-applications'
    listing = old.simulators(journal)
    runtime = old.ios_runtime(listing)
    for tour in range(TOURS):
        names = ('Color iPad', 'Color iPhone') if tour == 0 else ('Tour %d iPad' % tour, 'Tour %d iPhone' % tour)
        pair = [old.device(journal, listing, runtime, name, family) for name, family in zip(names, ('iPad', 'iPhone'))]
        for label, udid in zip(('ipad', 'iphone'), pair):
            now.clear()
            now.update(tour=tour, appareil=label, puce=udid[:4])
            start = time.time()
            try:
                old.boot(journal, udid)
                note(quoi='pret', s=round(time.time() - start, 1))
                results = old.trial_on(journal, udid, label, apps / 'Color-essai.app', apps / 'Color.app')
                note(quoi='ancien essai', dit='rien' if results is None else 'réussi' if results.get('passed') else 'échec',
                     echecs={k: v.get('error') for k, v in (results or {}).items() if isinstance(v, dict) and not v.get('ok')})
            except Exception as error:  # noqa: B902
                note(quoi='ancien essai', dit='arrêté', echecs=re.sub(r'\s+', ' ', str(error))[:300])
        for udid in pair:
            old.output(old.SIMCTL + ['shutdown', udid])
            old.output(old.SIMCTL + ['delete', udid])


main()

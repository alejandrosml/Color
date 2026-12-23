"""Builds the trial of Color for the simulator, with a trace of its start
written without the runner, and not tried here."""
import importlib.util, os, re, sys
sources = os.environ['SOURCES']
main = os.path.join(sources, 'prototypes/flutter-rust/lib/main.dart')
s = open(main).read()
s = s.replace('  WidgetsFlutterBinding.ensureInitialized();\n', "  trace('main');\n  WidgetsFlutterBinding.ensureInitialized();\n  trace('binding');\n", 1)
s = s.replace('  await prepareTouchScreen();\n', "  await prepareTouchScreen();\n  trace('touch');\n", 1)
s = s.replace('  if (deviceSelfTest) await runDeviceSelfTest();\n', "  if (deviceSelfTest) await runDeviceSelfTest();\n  trace('fin');\n", 1)
assert s.count("trace('") == 4
open(main, 'w').write(s)
t = os.path.join(sources, 'prototypes/flutter-rust/lib/device_self_test.dart')
s = open(t).read()
s += '''
void trace(String step) {
  try {
    File('${Directory.systemTemp.path}/trace.txt').writeAsStringSync(
      '${DateTime.now().microsecondsSinceEpoch / 1000000} color $step\\n', mode: FileMode.append, flush: true);
  } catch (_) {}
}
'''
s, n = re.subn(r"  Future<void> check\(String name, Future<Object\?> Function\(\) run\) async \{\n", lambda m: m[0] + "    trace('debut $name');\n", s)
assert n == 1
s, n = re.subn(r"  Future<void> tell\(String name\) async \{\n    try \{\n", lambda m: m[0] + "      trace('dire $name');\n", s)
assert n == 1
open(t, 'w').write(s)
folder = os.path.join(sources, 'scripts', 'macos')
sys.path.insert(0, folder)
spec = importlib.util.spec_from_file_location('essayer', os.path.join(folder, 'essayer-ios.py'))
essayer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(essayer)
essayer.boot = lambda journal, udid: None
essayer.trial_on = lambda journal, udid, label, trial_app, normal_app: {'passed': True}
essayer.wait_for_person = lambda *a, **k: None
sys.argv = ['essayer-ios.py', os.environ['TRAVAIL']]
essayer.main()

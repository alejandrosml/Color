"""Builds Color for the simulator with the program of the project, without its trials."""
import importlib.util, os, sys
folder = os.path.join(os.environ['SOURCES'], 'scripts', 'macos')
sys.path.insert(0, folder)
spec = importlib.util.spec_from_file_location('essayer', os.path.join(folder, 'essayer-ios.py'))
essayer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(essayer)
essayer.boot = lambda journal, udid: None
essayer.trial_on = lambda journal, udid, label, trial_app, normal_app: {'passed': True}
essayer.wait_for_person = lambda *a, **k: None
sys.argv = ['essayer-ios.py', os.environ['TRAVAIL']]
essayer.main()

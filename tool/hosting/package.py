"""Build a standalone Firebase CLI package from the release Web directory."""
import hashlib
import json
import shutil
from pathlib import Path

root = Path(__file__).resolve().parents[2]
web = root / 'build/web'
dest = root / 'build/hosting'
tools = root / 'tool/hosting'
bundle = (web / 'main.dart.js').read_bytes()
if json.loads((web / 'version.json').read_text())['version'] != '0.2.2':
    raise ValueError('Unexpected release version')
if b'https://miabzfiyvwbtiknerejd.supabase.co' not in bundle:
    raise ValueError('Unexpected deployment configuration')
config = json.loads((root / 'firebase.json').read_text())
config['hosting']['site'] = 'monitoring-app-web'
shutil.copytree(web, dest / 'build/web', ignore=shutil.ignore_patterns('.*'))
(dest / 'firebase.json').write_text(json.dumps(config, indent=2))
shutil.copyfile(root / '.firebaserc', dest / '.firebaserc')
template = (tools / 'deploy.cjs.in').read_text()
(dest / 'deploy.cjs').write_text(template.replace('__DIGEST__', hashlib.sha256(bundle).hexdigest()))
(dest / 'Deploy-Windows.cmd').write_bytes((tools / 'Deploy-Windows.cmd').read_text().replace('\n', '\r\n').encode())
shutil.copyfile(tools / 'Petunjuk.txt', dest / 'Petunjuk.txt')

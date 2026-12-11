import json
import subprocess
import sys

TOKEN = open('/tmp/ghtok').read().strip()
REPO = 'ahmedshaban-blip/voice-notes-flutter'


def api(path):
    out = subprocess.run(
        ['curl', '-sS', '-H', 'Authorization: Bearer ' + TOKEN,
         'https://api.github.com/repos/%s/%s' % (REPO, path)],
        capture_output=True, text=True).stdout
    return json.loads(out)


runs = api('actions/runs?per_page=6')['workflow_runs']
for r in runs:
    print(r['head_sha'][:7], r['status'], r['conclusion'], r['id'])
target = [r for r in runs if r['head_sha'].startswith('0ac3d83')]
if not target:
    sys.exit('no run')
jobs = api('actions/runs/%d/jobs' % target[0]['id'])['jobs']
for j in jobs:
    print(j['name'], j['conclusion'], j['id'])
    for s in j['steps']:
        print('   ', s['number'], s['name'], s['conclusion'])

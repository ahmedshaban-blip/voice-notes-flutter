import io
import subprocess
import sys
import zipfile

TOKEN = open('/tmp/ghtok').read().strip()
JOB = sys.argv[1]
out = subprocess.run(
    ['curl', '-sSL', '-H', 'Authorization: Bearer ' + TOKEN,
     'https://api.github.com/repos/ahmedshaban-blip/voice-notes-flutter/actions/jobs/%s/logs' % JOB],
    capture_output=True).stdout
text = ''
try:
    z = zipfile.ZipFile(io.BytesIO(out))
    for n in z.namelist():
        text += z.read(n).decode('utf-8', 'replace')
except zipfile.BadZipFile:
    text = out.decode('utf-8', 'replace')
open('/tmp/ci.log', 'w').write(text)
lines = text.splitlines()
needles = ('FAILURE', 'error:', 'Error:', 'What went wrong', 'e: ', 'Exception')
for i, line in enumerate(lines):
    if any(n in line for n in needles):
        print(i, line[:300])

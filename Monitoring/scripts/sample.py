"""Count exact responses on independent HTTP connections to the actual service IP."""
import collections
import datetime
import json
import pathlib
import sys
import urllib.request

phase, ip, revision = sys.argv[1:]
url = f"http://{ip}/"
client = urllib.request.build_opener(urllib.request.ProxyHandler({}))
v1, v2 = "Version: 1.0.0", "Version: 2.0.0"
expected = {"blue": 0, "prepare": 0, "canary": 0.25, "green": 1}[phase]
count = 400
results = collections.Counter()
start = datetime.datetime.now(datetime.timezone.utc)
for _ in range(count):
    with client.open(url, timeout=4) as response:
        value = response.read().decode()
        if response.status != 200 or value not in (v1, v2):
            sys.exit(f"Unexpected HTTP response {response.status} {value!r}")
        if value == v2 and response.headers.get("X-Release") != "2.0.0":
            sys.exit("Missing v2 release header")
        results[value] += 1
share = results[v2] / count
report = dict(phase=phase, url=url, utc=start.isoformat(), revision=revision,
              requests=count, v1=results[v1], v2=results[v2], v2_percent=share*100)
print(json.dumps(report))
# A concurrent Kuma probe may consume a slot in the 3:1 rotation.
if abs(share-expected) > (0.01 if phase == "canary" else 0):
    sys.exit("Unexpected traffic distribution")
pathlib.Path(f".state/{phase}.json").write_text(json.dumps(report, indent=2)+"\n")

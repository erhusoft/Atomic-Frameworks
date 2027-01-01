#!/usr/bin/env python3
"""Runs every scene of each benchmark binary in a process of its own, a few times, and keeps the medians.

Usage: run.py OUT.json NAME=BINARY [NAME=BINARY ...]
"""
import json
import statistics
import subprocess
import sys

scenes = ["grid", "list", "text", "shapes", "nested", "controls"]
keys = ["buildMs", "updateMedianMs", "updateP95Ms", "frameMedianMs", "updateCPUPercent", "memoryMB"]
repeats = 3
out = sys.argv[1]
binaries = dict(argument.split("=", 1) for argument in sys.argv[2:])

samples = {name: {scene: [] for scene in scenes} for name in binaries}
for index in range(repeats):
    order = list(binaries) if index % 2 == 0 else list(binaries)[::-1]
    for scene in scenes:
        for name in order:
            process = subprocess.run([binaries[name], "--scene", scene], capture_output=True, text=True, check=True)
            report = json.loads(process.stdout)
            samples[name][scene].append(report["scenes"][0])
            sys.stderr.write(process.stderr)

result = {}
for name in binaries:
    result[name] = {}
    for scene in scenes:
        runs = samples[name][scene]
        result[name][scene] = {key: statistics.median(run[key] for run in runs) for key in keys}
        result[name][scene]["what"] = runs[0]["what"]
with open(out, "w") as handle:
    json.dump(result, handle, indent=2, sort_keys=True)
print(json.dumps(result, indent=2, sort_keys=True))

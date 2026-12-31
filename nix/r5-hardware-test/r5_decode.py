#!/usr/bin/env python3
"""Decode every corpus case once through the R5 co-processor.

  r5_decode.py --runner RUNNER --bridge BRIDGE --cases runner-cases.txt
               --first-round N PREFIX

One runner process per case ("<id> <defects or ->" lines), rounds N, N+1, ...
(the route expects consecutive rounds). The runner validates the decode itself
and logs the raw response record. Writes PREFIX.records ("<id> <response hex>"
per decoded case, compared byte for byte with the golden records) and
PREFIX.json. The first failing case stops all further traffic.
"""

import argparse
import json
import os
import pathlib
import subprocess
import sys

ROUTE = [
    "--capability",
    "1",
    "--context",
    "1",
    "--source-endpoint",
    "1",
    "--decoder-endpoint",
    "1",
    "--route-version",
    "1",
]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--runner", required=True)
    ap.add_argument("--bridge", required=True)
    ap.add_argument("--cases", required=True)
    ap.add_argument("--first-round", type=int, required=True)
    ap.add_argument("prefix")
    a = ap.parse_args()
    prefix = pathlib.Path(a.prefix)
    cases = [l.split() for l in pathlib.Path(a.cases).read_text().splitlines() if l]
    records, failure = [], None
    for i, (case, defects) in enumerate(cases):
        log = prefix.with_name(f"{prefix.name}.{case}.hex")
        log.unlink(missing_ok=True)
        cmd = [
            a.runner,
            "--bridge",
            a.bridge,
            "--vfpga",
            "0",
            "--timeout-ms",
            "5000",
            *ROUTE,
            "--round",
            str(a.first_round + i),
            "--defects",
            "" if defects == "-" else defects,
        ]
        p = subprocess.run(
            cmd,
            env={**os.environ, "MICROBLOSSOM_RESPONSE_LOG": str(log)},
            capture_output=True,
            text=True,
            timeout=60,
        )
        prefix.with_name(f"{prefix.name}.{case}.txt").write_text(p.stdout + p.stderr)
        record = log.read_text().split()[0] if log.exists() and log.read_text() else None
        if record:
            records.append(f"{case} {record}\n")
        if p.returncode != 0 or "MICROBLOSSOM_COPROCESSOR_PASS " not in p.stdout:
            failure = f"{case}: runner exit {p.returncode}"
            break
    pathlib.Path(f"{prefix}.records").write_text("".join(records))
    summary = {"cases": len(cases), "decoded": len(records), "failure": failure}
    pathlib.Path(f"{prefix}.json").write_text(json.dumps(summary) + "\n")
    print(json.dumps(summary))
    return 1 if failure else 0


if __name__ == "__main__":
    sys.exit(main())

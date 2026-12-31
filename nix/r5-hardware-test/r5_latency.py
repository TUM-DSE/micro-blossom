#!/usr/bin/env python3
"""Host round-trip latency through the R5 co-processor, every response byte-exact.

  r5_latency.py --bridge BRIDGE --cases latency-cases.txt --repetitions M
                --route route.json --graph G PREFIX

One bridge process, one Coyote context: every case M times, repetition-major,
rounds from the route's latency_first_round (after the decode step's). The bridge times each exchange (request through the R5 to the
response) and compares every response with the golden one; the first mismatch
or error stops all traffic. Its raw samples (PREFIX.csv) are checked again here.

PREFIX.conditions records what was observed, compared byte for byte with the
expected conditions: sample and byte-exact counts, first and next round,
whether rounds are consecutive and the order repetition-major, whether the
bridge reported success, and per case its counts. PREFIX.json reports the
latency (nearest-rank p50/p99, min, max, per case); it is never gated.
"""

import argparse
import csv
import json
import pathlib
import re
import subprocess
import sys

LINE = re.compile(r"^R5_LATENCY graph=(\S+) samples=(\d+) .*byte_exact=(\d+)/(\d+) ")


def nearest_rank(ordered, percent):
    return ordered[max(1, (percent * len(ordered) + 99) // 100) - 1]


def stats(values):
    v = sorted(values)
    if not v:
        return {}
    return {
        "samples": len(v),
        "p50_ns": nearest_rank(v, 50),
        "p99_ns": nearest_rank(v, 99),
        "min_ns": v[0],
        "max_ns": v[-1],
    }


def conditions(rows, case_ids, first_round, bridge_ok):
    n = len(rows)
    exact = sum(r["byte_exact"] == "1" for r in rows)
    rounds = [int(r["round"]) for r in rows]
    consecutive = rounds == list(range(first_round, first_round + n))
    order = [r["case"] for r in rows] == [case_ids[i % len(case_ids)] for i in range(n)]
    reps = all(int(r["repetition"]) == i // len(case_ids) for i, r in enumerate(rows))
    out = [
        f"samples={n} byte_exact={exact}/{n} first_round={rounds[0] if rounds else '-'}"
        f" next_round={rounds[-1] + 1 if rounds else '-'}"
        f" rounds={'consecutive' if consecutive else 'gaps'}"
        f" order={'repetition-major' if order and reps else 'other'}"
        f" bridge={'pass' if bridge_ok else 'fail'}\n"
    ]
    for case in case_ids:
        mine = [r for r in rows if r["case"] == case]
        good = sum(r["byte_exact"] == "1" for r in mine)
        out.append(f"case={case} samples={len(mine)} byte_exact={good}/{len(mine)}\n")
    return "".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bridge", required=True)
    ap.add_argument("--cases", required=True)
    ap.add_argument("--repetitions", type=int, required=True)
    ap.add_argument("--route", required=True)
    ap.add_argument("--graph", required=True)
    ap.add_argument("prefix")
    a = ap.parse_args()
    prefix = a.prefix
    route = json.loads(pathlib.Path(a.route).read_text())
    a.first_round = route["latency_first_round"]
    a.response_bytes = route["response_bytes"]
    case_ids = [l.split()[0] for l in pathlib.Path(a.cases).read_text().splitlines() if l]
    cmd = [
        a.bridge,
        "--latency",
        a.cases,
        "--repetitions",
        str(a.repetitions),
        "--initial-round",
        str(a.first_round),
        "--csv",
        f"{prefix}.csv",
        "--graph",
        a.graph,
        "--response-bytes",
        str(a.response_bytes),
        "--vfpga",
        "0",
        "--timeout-ms",
        "5000",
        "--poll-us",
        "0",
    ]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=3600)
    log = p.stdout + p.stderr
    pathlib.Path(f"{prefix}.log").write_text(log)
    rows = []
    if pathlib.Path(f"{prefix}.csv").exists():
        with open(f"{prefix}.csv", newline="") as f:
            rows = [r for r in csv.DictReader(f) if r["graph"] == a.graph]
    total = len(case_ids) * a.repetitions
    lines = [m for m in map(LINE.match, log.splitlines()) if m and m.group(1) == a.graph]
    bridge_ok = (
        p.returncode == 0
        and "R5_LATENCY_FAIL" not in log
        and len(lines) == 1
        and lines[0].group(2) == str(total)
        and lines[0].group(3) == lines[0].group(4) == str(total)
    )
    pathlib.Path(f"{prefix}.conditions").write_text(
        conditions(rows, case_ids, a.first_round, bridge_ok)
    )
    summary = {
        **stats([int(r["latency_ns"]) for r in rows]),
        "cases": {
            c: stats([int(r["latency_ns"]) for r in rows if r["case"] == c])
            for c in case_ids
        },
    }
    pathlib.Path(f"{prefix}.json").write_text(json.dumps(summary, indent=1) + "\n")
    print(
        f"latency {a.graph}: {summary.get('samples', 0)} samples,"
        f" p50 {summary.get('p50_ns')} ns, p99 {summary.get('p99_ns')} ns"
    )
    return 0 if bridge_ok else 1


if __name__ == "__main__":
    sys.exit(main())

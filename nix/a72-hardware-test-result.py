#!/usr/bin/env python3
"""Turn an A72 decode log from a hardware test into its compared files.

  a72-hardware-test-result.py --reference BIN --graph GRAPH.json --cases CASES.defects
                              [--matchings] LOG PREFIX

LOG is the output of `microblossom-a72 ... decode CASES.defects` as copied
from the A72's console. Writes
  PREFIX.weights     microblossom_a72_reference canonical: per case the
                     weights of the A72's matching after checking that it is a
                     valid perfect matching whose correction reproduces the
                     syndrome (equal to fusion-blossom's minimum weights for a
                     correct decode)
  PREFIX.matchings   (--matchings) per case the defects and the matching
  PREFIX.conditions  the control path, mapping, accelerator identity, mode and
                     decode summary the run had
  PREFIX.json        the latency phases and summaries, reported with the check
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path


def fields(line):
    return dict(f.split("=", 1) for f in line.split()[1:] if "=" in f)


def first(lines, tag):
    return next((l for l in lines if l.split(" ", 1)[0] == tag), None)


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--reference", required=True)
    ap.add_argument("--graph", required=True)
    ap.add_argument("--cases", required=True)
    ap.add_argument("--matchings", action="store_true")
    ap.add_argument("log", type=Path)
    ap.add_argument("prefix")
    args = ap.parse_args(argv)
    lines = args.log.read_text().splitlines()
    prefix = args.prefix

    # An invalid matching still gets its line (invalid=...), so the check shows it.
    subprocess.run(
        [args.reference, "canonical", args.graph, args.cases, args.log, prefix + ".weights"],
        stdout=subprocess.DEVNULL,
    )
    if not Path(prefix + ".weights").exists():
        sys.exit(f"{args.reference} canonical wrote no {prefix}.weights")
    if args.matchings:
        case = re.compile(r"^A72_CASE (index=\d+ defects=\S+ matching=\S+) ")
        Path(prefix + ".matchings").write_text(
            "".join(m.group(1) + "\n" for l in lines if (m := case.match(l)))
        )

    window = fields(first(lines, "A72_WINDOW") or "A72_WINDOW")
    mapping = fields(first(lines, "A72_MAPPING") or "A72_MAPPING")
    hardware = fields(first(lines, "A72_HARDWARE") or "A72_HARDWARE")
    summary = fields(first(lines, "A72_SUMMARY") or "A72_SUMMARY")
    mapping_fallback = first(lines, "A72_MAPPING_FALLBACK")
    mode = "layer-fusion" if first(lines, "A72_LAYER_FUSION") else "batch"
    conditions = [
        f"window path={window.get('path', '?')} fallback={window.get('fallback', 'none')}",
        f"mapping kind={mapping.get('kind', '?')} fallback={'yes' if mapping_fallback else 'none'}",
        f"hardware info={hardware.get('info', '?')} offloading={hardware.get('offloading', '?')}",
        f"mode {mode}",
        "summary "
        + " ".join(
            f"{k}={summary.get(k, '?')}"
            for k in ("cases", "accelerator_errors", "repeat_mismatches")
        ),
    ]
    Path(prefix + ".conditions").write_text("".join(c + "\n" for c in conditions))

    latency = {}
    for l in lines:
        if l.startswith("A72_LATENCY "):
            f = fields(l)
            phase = f.pop("phase")
            latency[phase] = {k: float(v) for k, v in f.items()}
    report = {
        "mode": mode,
        "window": window.get("path"),
        "mapping": mapping.get("kind"),
        "latency": latency,
        "summary": summary,
    }
    fusion = first(lines, "A72_LAYER_FUSION_SUMMARY")
    if fusion:
        report["layer_fusion"] = fields(fusion)
    Path(prefix + ".json").write_text(json.dumps(report, indent=1) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

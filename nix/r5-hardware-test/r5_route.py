#!/usr/bin/env python3
"""Configure or tear down the QShell service and route of the R5 decoder.

  r5_route.py configure|teardown --route-config TOOL --decoder-contract F
              --graph-contract F --route route.json

The service is admitted the way QShell's admission derives it from the
decoder contract: exclusive, one stream, the queue model's records per
stream, the request record's beats, a service interval of
ceil(clock / service rate). The route (route.json, the route every golden
record carries) must use the decoder contract's schemas. microblossom-qshell-route-config
applies it in QShell's control-plane order with exact readback.
"""

import argparse
import json
import pathlib
import subprocess
import sys


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("operation", choices=["configure", "teardown"])
    for name in ("--route-config", "--decoder-contract", "--graph-contract", "--route"):
        ap.add_argument(name, required=True)
    a = ap.parse_args()
    decoder = json.loads(pathlib.Path(a.decoder_contract).read_text())
    graph = json.loads(pathlib.Path(a.graph_contract).read_text())
    route = json.loads(pathlib.Path(a.route).read_text())
    schemas = (
        decoder["syndrome_interface"]["schema_id"],
        decoder["correction_interface"]["schema_id"],
    )
    if schemas != (route["syndrome_schema"], route["correction_schema"]):
        sys.exit(f"decoder contract schemas {schemas} are not the golden records' {route}")
    if decoder["queue_model"]["kind"] != "exclusive":
        sys.exit("the decoder contract's queue model is not exclusive")
    timing = decoder["timing"]
    clock, rate = timing["clock_hz"], timing["service_rate_records_per_second"]
    args = {
        "endpoint": route["destination"],
        "capability": route["capability"],
        "context": route["context"],
        "source": route["source"],
        "correction": route["source"],
        "syndrome-schema": schemas[0],
        "correction-schema": schemas[1],
        "initial-round": route["initial_round"],
        "route-version": route["version"],
        "output-window": timing["output_window_rounds"],
        "queue-limit": decoder["queue_model"]["max_records_per_stream"],
        "max-streams": 1,
        "max-records-per-stream": decoder["queue_model"]["max_records_per_stream"],
        "max-record-beats": graph["protocol"]["request"]["beats"],
        "service-interval-cycles": (clock + rate - 1) // rate,
        "device": 0,
        "timeout-ms": 2000,
    }
    cmd = [a.route_config, a.operation]
    for key, value in args.items():
        cmd += [f"--{key}", str(value)]
    print(" ".join(cmd), flush=True)
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    print(p.stdout + p.stderr, end="")
    if p.returncode != 0:
        return p.returncode
    if a.operation == "configure" and "MICROBLOSSOM_QSHELL_ROUTE_CONFIG_PASS " not in p.stdout:
        sys.exit("the route configuration did not read back")
    return 0


if __name__ == "__main__":
    sys.exit(main())

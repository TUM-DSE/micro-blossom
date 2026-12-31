#!/usr/bin/env python3
"""Circuit-level R5 decode records: corpus requests, RTL golden, expected outputs.

Sizes, magics and graph data come from the firmware's own sources:
microblossom_graph_contract.h and qshell_abi_generated.h (with
microblossom_schema.h), graph-service-contract.json, microblossom_graph.rs
(weighted edges) and materializer.rs (the corpus: defects and SolverSerial's
minimum weight per case).

  cases     --contract-dir D --abi-header H --graph-rs G --corpus M --out cases.json
            the request record of every corpus case, as the coprocessor runner sends it
  rtl-table --cases cases.json --decodes decodes.jsonl --out table.txt
            the RTL co-simulation's decode of every corpus case (status, corrections,
            accelerator operations), each with SolverSerial's weight
  golden    --contract-dir D --abi-header H --graph-rs G --cases cases.json
            --capture capture.txt --out golden.json
            checks every response (header, graph identity, ascending in-range edges whose
            syndrome is the defects, total weight equal to SolverSerial's) and writes the
            golden only if all pass
  expected  --golden golden.json --first-round N --repetitions R --out DIR
            the hardware test's expected files (see cmd_expected)
"""

import argparse
import json
import pathlib
import re
import sys

# The route the test configures; the runner sends these fields and the router
# stamps destination and version.
ROUTE = {
    "context": 1,
    "round": 1,
    "source": 1,
    "destination": 1,
    "capability": 1,
    "version": 1,
}
CONTEXT, ROUND, SCHEMA, SOURCE, DESTINATION, CAPABILITY, VERSION, SEQUENCE = (
    16,
    20,
    24,
    28,
    32,
    36,
    40,
    44,
)
REQUEST_MAGIC = 0x314A424D
RESULT_MAGIC = 0x3152424D
SERVICE_VERSION = 1


def macro_values(path):
    out = {}
    for line in pathlib.Path(path).read_text().splitlines():
        m = re.match(r"#define\s+(\w+)\s+(.*)$", line)
        if m:
            n = re.search(r"(0x[0-9a-fA-F]+|\b\d+\b)", m.group(2))
            if n:
                out[m.group(1)] = int(n.group(1), 0)
    return out


def load_layout(contract_dir, abi_header):
    contract_h = pathlib.Path(contract_dir) / "microblossom_graph_contract.h"
    graph = macro_values(contract_h)
    abi = macro_values(abi_header)
    owned = macro_values(pathlib.Path(abi_header).with_name("microblossom_schema.h"))
    sha = re.search(
        r'#define\s+MICROBLOSSOM_GRAPH_SHA256\s+"([0-9a-f]{64})"', contract_h.read_text()
    ).group(1)
    contract = json.loads(
        (pathlib.Path(contract_dir) / "graph-service-contract.json").read_text()
    )
    return {
        "graph_id": contract["fixture"]["id"],
        "graph_sha": sha,
        "vertices": graph["MICROBLOSSOM_GRAPH_VERTEX_COUNT"],
        "edges": graph["MICROBLOSSOM_GRAPH_EDGE_COUNT"],
        "virtual": set(contract["graph"]["virtualVertices"]),
        "max_defects": graph["MICROBLOSSOM_MAX_DEFECTS"],
        "max_edges": graph["MICROBLOSSOM_MAX_CORRECTION_EDGES"],
        "request_bytes": graph["MICROBLOSSOM_REQUEST_PACKET_BYTES"],
        "response_bytes": graph["MICROBLOSSOM_RESPONSE_PACKET_BYTES"],
        "abi_version": abi["QSHELL_ABI_VERSION"],
        "magic": abi["QSHELL_MAGIC"],
        "header_bytes": abi["QSHELL_HEADER_BYTES"],
        "end_of_round": abi["QSHELL_FLAG_END_OF_ROUND"],
        "class_syndrome": abi["QSHELL_CLASS_SYNDROME"],
        "class_correction": abi["QSHELL_CLASS_CORRECTION"],
        "schema_request": owned["MICROBLOSSOM_SCHEMA_DECODE_REQUEST"],
        "schema_result": owned["MICROBLOSSOM_SCHEMA_DECODE_RESULT"],
    }


def load_weights(graph_rs):
    text = pathlib.Path(graph_rs).read_text()
    pattern = r"WeightedEdge::new\((\d+), (\d+), (\d+)\)"
    return [(int(a), int(b), int(w)) for a, b, w in re.findall(pattern, text)]


def load_corpus(materializer_rs, graph_rs):
    text = pathlib.Path(materializer_rs).read_text()
    n = re.search(
        r"pub const VERTEX_COUNT: usize = (\d+);", pathlib.Path(graph_rs).read_text()
    )
    block = {19: "D3_CASES", 433: "D9_CASES"}.get(int(n.group(1)) if n else None)
    if block is None:
        sys.exit("no corpus for this graph")
    start = text.index(f"const {block}: &[CorpusCase] = &[")
    end = text.index("];", start)
    cases = []
    for chunk in text[start:end].split("CorpusCase {")[1:]:
        defects = re.search(r"defects: &\[([^\]]*)\]", chunk).group(1)
        cases.append(
            {
                "name": re.search(r'name: "([^"]+)"', chunk).group(1),
                "defects": [int(x) for x in re.findall(r"\d+", defects)],
                "serial_weight": int(
                    re.search(r"solver_serial_minimum_weight: (\d+)", chunk).group(1)
                ),
            }
        )
    return cases


def u16(b, o):
    return int.from_bytes(b[o : o + 2], "little")


def u32(b, o):
    return int.from_bytes(b[o : o + 4], "little")


def build_request(layout, defects):
    h = bytearray(layout["header_bytes"])
    h[0:4] = layout["magic"].to_bytes(4, "little")
    h[4] = layout["abi_version"]
    h[5] = layout["class_syndrome"]
    h[6:8] = layout["end_of_round"].to_bytes(2, "little")
    h[8:10] = layout["header_bytes"].to_bytes(2, "little")
    payload = 40 + 2 * layout["max_defects"]
    h[12:16] = payload.to_bytes(4, "little")
    for offset, key in (
        (CONTEXT, "context"),
        (ROUND, "round"),
        (SOURCE, "source"),
        (DESTINATION, "destination"),
        (CAPABILITY, "capability"),
        (VERSION, "version"),
    ):
        h[offset : offset + 4] = ROUTE[key].to_bytes(4, "little")
    h[SCHEMA : SCHEMA + 4] = layout["schema_request"].to_bytes(4, "little")
    p = bytearray(payload)
    p[0:4] = REQUEST_MAGIC.to_bytes(4, "little")
    p[4:6] = SERVICE_VERSION.to_bytes(2, "little")
    p[6:8] = len(defects).to_bytes(2, "little")
    p[8:40] = bytes.fromhex(layout["graph_sha"])
    for i, d in enumerate(defects):
        p[40 + 2 * i : 42 + 2 * i] = d.to_bytes(2, "little")
    packet = bytes(h) + bytes(p)
    if len(packet) != layout["request_bytes"]:
        sys.exit(f"request is {len(packet)} bytes, the contract says {layout['request_bytes']}")
    return packet


def failures(layout, weights, case, packet):
    """Why a response is not a valid decode of the case (empty if it is)."""
    if len(packet) != layout["response_bytes"]:
        return [f"{len(packet)} bytes, expected {layout['response_bytes']}"]
    count = u16(packet, 88)
    if count > layout["max_edges"]:
        return ["edge count above capacity"]
    edges = [u16(packet, 92 + 2 * i) for i in range(count)]
    fails = []
    if u32(packet, 48) != RESULT_MAGIC or packet[5] != layout["class_correction"]:
        fails.append("record header or class")
    if u32(packet, SCHEMA) != layout["schema_result"]:
        fails.append("schema")
    if u16(packet, 54) != 0:
        fails.append(f"status {u16(packet, 54)}")
    if packet[56:88].hex() != layout["graph_sha"]:
        fails.append("graph identity")
    if any(packet[92 + 2 * count :]):
        fails.append("nonzero padding")
    if (u32(packet, SOURCE), u32(packet, DESTINATION)) != (
        ROUTE["destination"],
        ROUTE["source"],
    ):
        fails.append("endpoints not reversed")
    if any(e >= len(weights) for e in edges):
        return fails + ["edge out of range"]
    if any(b <= a for a, b in zip(edges, edges[1:])):
        fails.append("edges not strictly ascending")
    syndrome = set()
    for e in edges:
        for v in weights[e][:2]:
            if v not in layout["virtual"]:
                syndrome ^= {v}
    if sorted(syndrome) != sorted(case["defects"]):
        fails.append("syndrome of the correction differs from the defects")
    total = sum(weights[e][2] for e in edges)
    if total != case["serial_weight"]:
        fails.append(f"weight {total} != SolverSerial {case['serial_weight']}")
    return fails


def cmd_cases(a):
    layout = load_layout(a.contract_dir, a.abi_header)
    rows = []
    for c in load_corpus(a.corpus, a.graph_rs):
        for d in c["defects"]:
            if d >= layout["vertices"] or d in layout["virtual"]:
                sys.exit(f"{c['name']}: defect {d} is not a real vertex")
        rows.append(
            {
                "id": re.sub(r"[^A-Za-z0-9_.-]", "-", c["name"]),
                "defects": c["defects"],
                "serial_weight": c["serial_weight"],
                "request_hex": build_request(layout, c["defects"]).hex(),
            }
        )
    out = {"graph_id": layout["graph_id"], "graph_sha": layout["graph_sha"], "cases": rows}
    pathlib.Path(a.out).write_text(json.dumps(out, indent=1) + "\n")
    return 0


def cmd_rtl_table(a):
    cases = json.loads(pathlib.Path(a.cases).read_text())["cases"]
    decodes = [json.loads(line) for line in open(a.decodes) if line.strip()]
    corpus = [d for d in decodes if d.get("kind") == "corpus"]
    if len(corpus) != len(cases):
        sys.exit(f"{len(corpus)} corpus decodes for {len(cases)} cases")
    rows = []
    for c, d in zip(cases, corpus):
        if d["defects"] != c["defects"]:
            sys.exit(f"{c['id']}: the co-simulation decoded other defects")
        if d["status"] != 0 or not d["match"] or d["weight"] != c["serial_weight"]:
            sys.exit(f"{c['id']}: status {d['status']} weight {d['weight']}")
        defects = ",".join(map(str, c["defects"])) or "-"
        edges = ",".join(map(str, d["corrections"])) or "-"
        rows.append(
            f"{defects} {d['status']} {len(d['corrections'])} {edges} {d['operations']}\n"
        )
    pathlib.Path(a.out).write_text("".join(rows))
    return 0


def cmd_golden(a):
    layout = load_layout(a.contract_dir, a.abi_header)
    weights = load_weights(a.graph_rs)
    if len(weights) != layout["edges"]:
        sys.exit("the weighted edge table does not match the contract")
    cases = json.loads(pathlib.Path(a.cases).read_text())["cases"]
    got = {}
    for line in open(a.capture):
        parts = line.split()
        if len(parts) == 3 and parts[0] == "CASE":
            got[parts[1]] = parts[2].lower()
    if set(got) != {c["id"] for c in cases}:
        sys.exit(f"responses for {sorted(got)}, cases {[c['id'] for c in cases]}")
    golden, bad = [], []
    for c in cases:
        packet = bytes.fromhex(got[c["id"]])
        why = failures(layout, weights, c, packet)
        print(f"GOLDEN {c['id']} {'PASS' if not why else 'FAIL ' + '; '.join(why)}")
        bad += why
        golden.append(
            {
                "id": c["id"],
                "defects": c["defects"],
                "request_hex": c["request_hex"],
                "response_hex": packet.hex(),
            }
        )
    if bad:
        return 1
    out = {
        "graph_id": layout["graph_id"],
        "graph_sha": layout["graph_sha"],
        "syndrome_schema": layout["schema_request"],
        "correction_schema": layout["schema_result"],
        "cases": golden,
    }
    pathlib.Path(a.out).write_text(json.dumps(out, indent=1) + "\n")
    return 0


def with_round(record_hex, round_id):
    record = bytearray.fromhex(record_hex)
    record[ROUND : ROUND + 4] = round_id.to_bytes(4, "little")
    return record.hex()


def cmd_expected(a):
    """The test's inputs and expected files, in DIR:

    runner-cases.txt    "<id> <defects or ->" in corpus order
    decode.records      "<id> <response hex>", the golden record with the round the
                        decode of that case carries (first round, then one per case)
    latency-cases.txt   "<id> <request> <response>" for the bridge's latency mode: the
                        request as the host sends it (destination and version zero,
                        stamped by the router), the golden response
    latency.conditions  what the latency step must observe (see r5_latency.py)
    route.json          the route and its schemas, as every golden record carries them
    """
    golden = json.loads(pathlib.Path(a.golden).read_text())
    cases = golden["cases"]
    out = pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    for c in cases:
        req, resp = bytes.fromhex(c["request_hex"]), bytes.fromhex(c["response_hex"])
        want = {
            "request": {
                CAPABILITY: ROUTE["capability"],
                CONTEXT: ROUTE["context"],
                SOURCE: ROUTE["source"],
                DESTINATION: ROUTE["destination"],
                VERSION: ROUTE["version"],
                SCHEMA: golden["syndrome_schema"],
                SEQUENCE: 0,
            },
            "response": {
                CAPABILITY: ROUTE["capability"],
                CONTEXT: ROUTE["context"],
                SOURCE: ROUTE["destination"],
                DESTINATION: ROUTE["source"],
                VERSION: ROUTE["version"],
                SCHEMA: golden["correction_schema"],
                SEQUENCE: 0,
            },
        }
        for kind, packet in (("request", req), ("response", resp)):
            for offset, value in want[kind].items():
                if u32(packet, offset) != value:
                    sys.exit(f"{c['id']}: {kind} field at {offset} is not the route's")
        if req[ROUND : ROUND + 4] != resp[ROUND : ROUND + 4]:
            sys.exit(f"{c['id']}: request and response rounds differ")
    (out / "runner-cases.txt").write_text(
        "".join(f"{c['id']} {','.join(map(str, c['defects'])) or '-'}\n" for c in cases)
    )
    (out / "decode.records").write_text(
        "".join(
            f"{c['id']} {with_round(c['response_hex'], a.first_round + i)}\n"
            for i, c in enumerate(cases)
        )
    )
    lines = []
    for c in cases:
        request = bytearray.fromhex(c["request_hex"])
        request[DESTINATION : DESTINATION + 4] = bytes(4)
        request[VERSION : VERSION + 4] = bytes(4)
        lines.append(f"{c['id']} {request.hex()} {c['response_hex']}\n")
    (out / "latency-cases.txt").write_text("".join(lines))
    first = a.first_round + len(cases)
    total = len(cases) * a.repetitions
    (out / "latency.conditions").write_text(
        f"samples={total} byte_exact={total}/{total} first_round={first}"
        f" next_round={first + total} rounds=consecutive order=repetition-major bridge=pass\n"
        + "".join(
            f"case={c['id']} samples={a.repetitions} byte_exact={a.repetitions}/{a.repetitions}\n"
            for c in cases
        )
    )
    route = dict(ROUTE)
    del route["round"]
    route.update(
        initial_round=a.first_round,
        syndrome_schema=golden["syndrome_schema"],
        correction_schema=golden["correction_schema"],
        latency_first_round=first,
        repetitions=a.repetitions,
        response_bytes=len(bytes.fromhex(cases[0]["response_hex"])),
    )
    (out / "route.json").write_text(json.dumps(route, indent=1) + "\n")
    return 0


def main(argv):
    p = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = p.add_subparsers(dest="cmd", required=True)

    def graph_args(s):
        for name in ("--contract-dir", "--abi-header", "--graph-rs"):
            s.add_argument(name, required=True)

    s = sub.add_parser("cases")
    graph_args(s)
    s.add_argument("--corpus", required=True)
    s.add_argument("--out", required=True)
    s = sub.add_parser("rtl-table")
    for name in ("--cases", "--decodes", "--out"):
        s.add_argument(name, required=True)
    s = sub.add_parser("golden")
    graph_args(s)
    for name in ("--cases", "--capture", "--out"):
        s.add_argument(name, required=True)
    s = sub.add_parser("expected")
    s.add_argument("--golden", required=True)
    s.add_argument("--first-round", type=int, required=True)
    s.add_argument("--repetitions", type=int, required=True)
    s.add_argument("--out", required=True)
    a = p.parse_args(argv)
    return {
        "cases": cmd_cases,
        "rtl-table": cmd_rtl_table,
        "golden": cmd_golden,
        "expected": cmd_expected,
    }[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

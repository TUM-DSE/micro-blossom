# Expected results of the R5 d9 hardware test, from the RTL co-simulation and
# the firmware's own response builder.
# Environment: TOOLS (this directory), SOURCE (the firmware's service source
# tree), CONTRACT (graph service contract), MODEL_LIBRARY (the Rust service
# with the software accelerator, host build), CORPUS (materializer.rs), COSIM
# (corpus-only RTL co-simulation of the image's accelerator RTL), GRAPH_ID,
# FIRST_ROUND, REPETITIONS, out.
set -euo pipefail
records() { python3 -I "$TOOLS/circuit_records.py" "$@"; }
graph=(--contract-dir "$CONTRACT" --abi-header "$SOURCE/qshell_abi_generated.h"
  --graph-rs "$CONTRACT/microblossom_graph.rs")

# The co-simulation ran the decoder against the image's RTL on exactly the
# corpus, without a mismatch.
grep -q '^MICROBLOSSOM_R5_COSIM_RTL_PARITY identical ' "$COSIM/cosim.log"
grep -q "^MICROBLOSSOM_R5_COSIM graph=$GRAPH_ID offloading=false .* random=0 .* mismatches=0 " \
  "$COSIM/cosim.log"

records cases "${graph[@]}" --corpus "$CORPUS" --out cases.json
records rtl-table --cases cases.json --decodes "$COSIM/decodes.jsonl" --out rtl-table.txt
python3 -I -c 'import json, sys
for c in json.load(open(sys.argv[1]))["cases"]:
    print(c["id"], c["request_hex"])' cases.json >requests.txt

# The firmware's response builder (service.c), on the host, turns each RTL
# decode into the response record the R5 sends.
defs=()
for i in 0 1 2 3 4 5 6 7; do defs+=("-DCYT_PROVIDER_IDENTITY_WORD_$i=0"); done
cc -std=c11 -O1 -Wall -Wextra -Wno-unused-function -DMICROBLOSSOM_RUST_DECODER_LINKED=1 \
  -DMICROBLOSSOM_RUST_SOFTWARE_ACCELERATOR_LINKED=1 -DMICROBLOSSOM_SERVICE_MODEL=1 \
  -I"$SOURCE/coyote/sw/firmware/coprocessor" -I"$SOURCE" "${defs[@]}" \
  "$TOOLS/circuit_rtl_harness.c" "$SOURCE/service.c" "$MODEL_LIBRARY" \
  -lpthread -ldl -lm -o rtl-harness
./rtl-harness rtl-table.txt <requests.txt >capture.txt
./rtl-harness rtl-table.txt <requests.txt >capture-rerun.txt
cmp capture.txt capture-rerun.txt

mkdir -p "$out"
records golden "${graph[@]}" --cases cases.json --capture capture.txt --out "$out/golden.json"
records expected --golden "$out/golden.json" --first-round "$FIRST_ROUND" \
  --repetitions "$REPETITIONS" --out "$out"
cp rtl-table.txt "$out/"

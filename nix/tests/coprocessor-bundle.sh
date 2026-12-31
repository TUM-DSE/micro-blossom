# Usage: coprocessor-bundle.sh <out>
# Builds the co-processor bundle of one R5 service from its graph contract and
# checks its manifest and decoder contract; refuses an application of another
# graph and firmware of another accelerator variant. The service and the
# pinned revisions come from the environment (see qshell-coprocessor-contract).
set -euo pipefail
out=$1
work=$NAME
mkdir -p "$work"
jq -n --arg graphSha256 "$GRAPH_SHA256" '{
  application: {id: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"},
  shell: {compatibilityId: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"},
  provenance: {caller: {graphSha256: $graphSha256}}
}' >"$work/app.json"
jq -n --arg firmwareAbi "$FIRMWARE_ABI" --arg runtimeIdentity "$RUNTIME_IDENTITY" \
  '{firmwareAbi: $firmwareAbi, runtimeIdentity: $runtimeIdentity}' >"$work/firmware.json"
jq '.provenance.caller.graphSha256 = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"' \
  "$work/app.json" >"$work/wrong-app.json"

# build <application metadata> <output> [--abi-id ID]
build() {
  PYTHONPATH="$HOST_DIR${PYTHONPATH:+:$PYTHONPATH}" python3 "$BUNDLE_BUILDER" \
    --template "$TEMPLATE" \
    --graph-contract "$CONTRACT_ROOT/graph-service-contract.json" \
    --schema "$SCHEMA" \
    --abi-spec "$ABI_SPEC" \
    --application-metadata "$1" \
    --firmware-metadata "$work/firmware.json" \
    --output "$2" \
    --qshell-revision "$QSHELL_REVISION" \
    --coyote-revision "$COYOTE_REVISION" \
    --coyote-nix-revision "$COYOTE_NIX_REVISION" \
    --implementation-revision "$IMPLEMENTATION_REVISION" \
    "${@:3}"
}
manifest() { jq -er "$1" "$work/generated/manifest.json"; }

build "$work/app.json" "$work/generated" --abi-id "$ABI_ID"
test "$(manifest .graphSha256)" = "$GRAPH_SHA256"
test "$(manifest .abi.request.payloadBytes)" = "$REQUEST_PAYLOAD_BYTES"
test "$(manifest .abi.response.payloadBytes)" = "$RESPONSE_PAYLOAD_BYTES"
test "$(manifest .abi.request.beats)" = "$REQUEST_BEATS"
test "$(manifest .abi.response.beats)" = "$RESPONSE_BEATS"
test "$(jq -er .auxiliary.coprocessor.max_packet_beats "$work/generated/decoder-contract.json")" = \
  "$MAX_PACKET_BEATS"
test "$(jq -er .auxiliary.coprocessor.firmware_abi "$work/generated/decoder-contract.json")" = \
  "$FIRMWARE_ABI"
test "$(manifest .identities.firmwareRuntime)" = "$RUNTIME_IDENTITY"
test "$(manifest .dependencies.qshell)" = "$QSHELL_REVISION"
test "$(manifest .abi.applicationMmio)" = "microblossom-$ABI_ID-accelerator-v1"
if build "$work/wrong-app.json" "$work/wrong-generated"; then
  echo 'bundle builder accepted a graph-mismatched application' >&2
  exit 1
fi
if build "$work/app.json" "$work/wrong-abi-generated" --abi-id "$WRONG_ABI_ID"; then
  echo 'bundle builder accepted firmware of another accelerator variant' >&2
  exit 1
fi
mkdir -p "$out"
cp -r "$work/generated" "$out/$NAME"

# Usage: u280-xdb-d3.sh <simulation runtime> <xdb bridge>
# The d3 workload through the QShell U280 simulation in XSim (xdb): one
# correction with the expected weight and no Coyote protocol error. On failure
# it prints the core's handshake signals.
set -euo pipefail
mkdir -p "$out" "$TMPDIR/home" "$TMPDIR/xdb" "$TMPDIR/workspace"
export HOME="$TMPDIR/home"
export XDB_ROOT="$TMPDIR/xdb"
export XDB_SIM_WORKSPACE="$TMPDIR/workspace"
export XDB_SIM_SIMSET=sim_1
export XDB_SIM_TOP=tb_user
export XDB_SIM_MODE=behavioral
export XDB_SIM_SESSION=microblossom-u280-check

cleanup() {
  qshell-xdb-u280 sim close --force >/dev/null 2>&1 || true
}
trap cleanup EXIT

if ! qshell-xdb-u280 --debug sim launch \
  "$1"; then
  find "$XDB_SIM_WORKSPACE" "$XDB_ROOT" -type f \
    \( -name '*.log' -o -name '*.jou' \) -print -exec tail -n 200 '{}' \;
  exit 1
fi
if ! microblossom_d3_qshell_coyote \
  --bridge "$2" \
  --timeout-ms 30000 \
  2>&1 | tee "$out/workload.log"; then
  qshell-xdb-u280 sim time || true
  app=/tb_user/inst_DUT/inst_microblossom_qshell_application
  core=$app/inst_core
  accelerator=$core/inst_accelerator
  qshell-xdb-u280 sim read \
    /tb_user/aresetn \
    "$app"/slow_clk \
    "$app"/slow_aresetn \
    "$core"/m_axi_arvalid \
    "$core"/m_axi_arready \
    "$core"/m_axi_rvalid \
    "$core"/inst_frontend/state \
    "$accelerator"/reset \
    "$accelerator"/unburstify_result_rValid \
    "$accelerator"/rawFactory_readDataStage_valid \
    "$accelerator"/rawFactory_readHaltRequest \
    "$accelerator"/rawFactory_readDataStage_ready \
    "$accelerator"/counter_value \
    "$accelerator"/fsm_stateReg \
    "$accelerator"/streamFifoCC_2_io_push_valid \
    "$accelerator"/streamFifoCC_2_io_push_ready \
    "$accelerator"/streamFifoCC_2_io_pop_valid \
    "$accelerator"/fsmIsLastFindObstacle_data \
    "$accelerator"/fsmPushId_data \
    "$accelerator"/fsmPopId_data \
    "$accelerator"/streamFifoCC_2_io_pop_valid \
    "$accelerator"/slow_microBlossom_io_push_ready \
    "$accelerator"/slow_microBlossom_io_pop_valid \
    "$accelerator"/streamFifoCC_3_io_push_ready \
    "$accelerator"/streamFifoCC_3_io_pop_valid \
    "$accelerator"/streamFifoCC_3_io_pop_ready \
    "$accelerator"/streamFifoCC_3_io_pushOccupancy \
    "$accelerator"/streamFifoCC_3_io_popOccupancy ||
    true
  qshell-xdb-u280 sim coyote-status || true
  exit 1
fi
grep -F \
  'MICROBLOSSOM_D3_QSHELL_COYOTE_PASS defects=[0] correction_edges=[2] total_weight=2 operations=14' \
  "$out/workload.log" >/dev/null
qshell-xdb-u280 sim time >"$out/simulation-time.json"
qshell-xdb-u280 sim coyote-status >"$out/coyote-status.json"
qshell-xdb-u280 sim provenance >"$out/provenance.json"
qshell-xdb-u280 sim bundle --out "$out/bundle" >/dev/null
jq -e \
  '.host_write_count == 14 and .last_protocol_error == ""' \
  "$out/coyote-status.json" >/dev/null
test -s "$out/simulation-time.json"
test -s "$out/provenance.json"
test -s "$out/bundle/manifest.json"
cleanup
trap - EXIT

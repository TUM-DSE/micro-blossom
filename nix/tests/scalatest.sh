# Usage: scalatest.sh <microblossom.jar> <suite> <out>
# Runs one ScalaTest suite of the generator against the circuit-level d3 and
# d9 graphs ($MICROBLOSSOM_CIRCUIT_D3_GRAPH, $MICROBLOSSOM_CIRCUIT_D9_GRAPH).
set -euo pipefail
jar=$1 suite=$2 out=$3
mkdir -p "$out" "$TMPDIR/home"
export HOME="$TMPDIR/home"
cd "$TMPDIR"
timeout 900 java -Xmx8G -cp "$jar" org.scalatest.tools.Runner -oD -s "$suite" | tee "$out/test.log"
grep -F 'All tests passed.' "$out/test.log" >/dev/null
verilator --version >"$out/verilator-version.txt"

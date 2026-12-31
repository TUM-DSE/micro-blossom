# MicroBlossom Nix builds

Details of the flake outputs behind the README's Nix section. `nix flake show`
lists every output.

## Outputs

Software and generators:

- `microblossom-host`: native Rust primal decoder and graph tool (nightly
  `2023-11-16`);
- `microblossom-scala`: offline-built Scala/SpinalHDL generator JAR;
- `microblossom-qshell-protocol`: MBQ1 codec, QShell ABI-2 beat adapter and
  process-backed Coyote beat link;
- `microblossom-qshell-coyote-bridge`: Coyote bridge with exact stream beat
  boundaries (`LOCAL_READ` host to FPGA, `LOCAL_WRITE` FPGA to host);
- `coyote-driver-{ultrascale_plus,versal}-<host>`: Coyote kernel modules for
  the Doctor hosts' kernels;
- `verilator-5_014`: the simulator version of the upstream workflow.

Per graph and distance (`microblossom-<graph>-d<d>-…`, with the canonical d3
repetition fixture as `microblossom-d3-…`):

- `-graph`, `-rtl`, `-qshell-core`, `-qshell-app-hw-source`: graph,
  generated `MicroBlossomBus.v`, QShell envelope with the accelerator, and the
  application source;
- `-qshell-{u280,v80}-app`: host-driven QShell application against the QShell
  shell. Graphs: `code-capacity-repetition` d3/d5, `code-capacity-planar`
  d3/d5/d7, `code-capacity-rotated` odd d3–d27, `phenomenological-rotated` odd
  d3–d17, `circuit-level` odd d3–d17;
- `-v80-r5-app`: application for the QShell V80 R5 shell: routed partial PDI,
  R5 service ELF, host tools and the QShell compatibility metadata;
  `-v80-r5-firmware` is the R5 service ELF alone;
- `-qshell-v80-coprocessor-app` and `-v80-coprocessor-compatibility-bundle`:
  the lower-level packages the R5 application is made of.

Simulation and test runners for the d3 fixture:

- `microblossom-d3-qshell-{u280,v80}-sim`: packaged Coyote/QShell
  simulations; `microblossom-d3-qshell-{u280,v80}-xdb-run`: host workloads
  for an active xdb session;
- `microblossom-d3-sim-runner`, `microblossom-d3-golden-decode`,
  `microblossom-d3-qshell-golden-decode`: accelerator smoke and full decodes
  checked against the serial reference solver;
- `microblossom-d3-qshell-coyote-run`: the d3 workload against a physical
  Coyote device.

## Intermediate stages

The applications expose `-app-synth` (synthesis against the routed shell) and
the R5 applications also `-v80-r5-app-routed`. `qshell-u280-shell-synth` is
the QShell U280 shell's synthesis stage, useful to inspect resource and timing
reports before a long U280 route. Build a stage with `-o result-<stage>` to
keep it as a GC root.

## Checks

`nix flake check` runs every check. A few of them, each buildable alone as
`nix build .#checks.x86_64-linux.<name>`:

- `d3-behavior-smoke`: the embedded Rust hardware contract against the
  generated 64-bit AXI4 accelerator under Verilator 5.014;
- `d3-golden-decode`: defect `[0]` gives correction edge `[2]`, weight 2,
  checked against the serial MWPM reference;
- `qshell-frontend`: MBQ1 framing, lifecycle, AXI translation, backpressure,
  reset, errors and timeout quarantine;
- `qshell-clock`: the application's `BUFGCE_DIV/2` slow domain and its reset
  synchronization;
- `qshell-envelope`, `qshell-abi-generated`: two-beat ABI-2 framing and the
  generated QShell constants;
- `qshell-core`, `qshell-application`: MBQ1 against the accelerator, and the
  complete shell-facing hierarchy;
- `d3-qshell-golden-decode`: the d3 decode over the native QShell transport;
- `qshell-u280-xdb-d3`: the packaged QShell/MicroBlossom Coyote simulation
  running all 14 operations, with its xdb provenance and debug bundle;
- `qshell-coyote-bridge`: the Coyote bridge.

The canonical fixture is `nix/fixtures/code-capacity-repetition-d3.json`; its
graph hash and dimensions are checked during the build. Source checks verify
generated files, accelerator hashes and graph identity without building an
FPGA. Passing them does not show that timing, routing, partial
reconfiguration or firmware work on a board.

## Maintenance commands

```sh
# Regenerate the Rust, C and Python ABI bindings from the pinned QShell spec.
nix run .#update-qshell-abi

# Format the Nix and Rust sources maintained for the flake.
nix fmt -- flake.nix src/cpu/embedded/build.rs \
  src/cpu/blossom/src/bin/generate_nix_d3_fixture.rs
```

## U280 deployment by hand

```sh
nix build .#coyote-driver-ultrascale_plus-rose
nix build -o qshell-u280-shell .#qshell-u280-shell
deploy-hw qshell-u280-shell/bitstreams/cyt_top.bit
reconfigure-app --device 0 --vfpga 0 \
  /path/to/microblossom-u280-app/bitstreams/config_0/vfpga_c0_0.bin
nix run .#microblossom-d3-qshell-coyote-run -- --vfpga 0 --timeout-ms 10000
```

`deploy-hw` takes only a full `.bit`/`.pdi`, never a partial. The run passes
with exactly `MICROBLOSSOM_D3_QSHELL_COYOTE_PASS defects=[0]
correction_edges=[2] total_weight=2 operations=14`: the host solver exchanges
two-beat ABI-2/MBQ1 records over Coyote's host streams through the bridge. The
host library opens `/dev/coyote_ultrascale_plus_fpga_0_v0` (isolated driver)
or `/dev/coyote_fpga_0_v0` (legacy driver), whichever exists.

## Toolchain notes

Rust derivations use Crane to vendor dependencies and share one dependency
build across the host, simulator runner and golden decode; Fenix supplies the
pinned nightly toolchain. The accelerator needs no RISC-V CPU; the VexRiscv
Blinky demos stay in the repository but are not part of the generator JAR.

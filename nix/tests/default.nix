# Flake checks.
q:
let
  inherit (q)
    acceptedCircuitD9ClockDividerSha256
    acceptedCircuitD9Revision
    acceptedCircuitD9RtlSha256
    acceptedR5ShellCompatibilityId
    bundleTestRevision
    coyote
    crane
    inputs
    mkVerilator_5_014
    nixpkgs
    qshell
    self
    system
    systems
    treefmtEval
    v80R5CoyoteNixRevision
    v80R5CoyoteRevision
    v80R5QshellRevision
    ;

  pkgs = import nixpkgs { inherit system; };
  lib = pkgs.lib;
  coyoteNix = inputs."coyote-nix";
  doctor = inputs."doctor-cluster-xilinx".lib.mkXilinxContext { inherit pkgs system; };
  xilinxShareRoot = doctor.xilinxShareRoot;
  coyoteTools = coyoteNix.lib.mkTools {
    inherit pkgs xilinxShareRoot;
    coyoteRoot = coyote;
    platforms = systems;
  };
  qshellLib = qshell.lib.${system};
  verilator_5_014 = mkVerilator_5_014 pkgs;
  host = self.packages.${system}.microblossom-host;
  fixture = self.packages.${system}.microblossom-d3-graph;
  circuitD3Fixture = self.packages.${system}.microblossom-circuit-level-d3-graph;
  circuitD3Rtl = self.packages.${system}.microblossom-circuit-level-d3-rtl;
  circuitD9Fixture = self.packages.${system}.microblossom-circuit-level-d9-graph;
  circuitD9Rtl = self.packages.${system}.microblossom-circuit-level-d9-rtl;
  circuitD9Core = self.packages.${system}.microblossom-circuit-level-d9-qshell-core;
  circuitD9V80Default = self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-app;
  circuitD9V80CongestionSpread =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-app-congestion-spread-strict;
  circuitD9V80TimingDriven =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-app-timing-driven-strict;
  protocol = self.packages.${system}.microblossom-qshell-protocol;
  coyoteBridge = self.packages.${system}.microblossom-qshell-coyote-bridge;
  coyoteRunner = self.packages.${system}.microblossom-d3-qshell-coyote-run;
  scala = self.packages.${system}.microblossom-scala;
  simRunner = self.packages.${system}.microblossom-d3-sim-runner;
  rtl = self.packages.${system}.microblossom-d3-rtl;
  qshellCore = self.packages.${system}.microblossom-d3-qshell-core;
  qshellAppHwSource = self.packages.${system}.microblossom-d3-qshell-app-hw-source;
  qshellCoprocessorAppHwSource =
    self.packages.${system}.microblossom-d3-qshell-coprocessor-app-hw-source;
  qshellCoprocessorApp = self.packages.${system}.microblossom-d3-qshell-v80-coprocessor-app;
  acceptedR5Qshell = inputs."qshell-r5-accepted";
  acceptedR5Coyote = acceptedR5Qshell.inputs.coyote;
  acceptedR5CoyoteNix = acceptedR5Qshell.inputs."coyote-nix";
  acceptedR5Doctor = acceptedR5Qshell.inputs."doctor-cluster-xilinx";
  acceptedR5Shell = acceptedR5Qshell.packages.${system}.qshell-v80-r5-shell;
  acceptedR5ShellDrvPath = acceptedR5Shell.drvPath;
  acceptedR5ShellOutputPath = toString acceptedR5Shell;
  acceptedR5StaticOutputPath = toString acceptedR5Qshell.packages.${system}.qshell-v80-r5-static;
  circuitD9CoprocessorHwSource =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-coprocessor-app-hw-source;
  circuitD9CoprocessorApp =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-coprocessor-app-nonstrict;
  circuitD9CoprocessorProject =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-v80-coprocessor-app-project;
  circuitD9CoprocessorContract = circuitD9CoprocessorApp.microblossomCircuitD9R5PhysicalApplication;
  qshellSimulationHwSource = self.packages.${system}.microblossom-d3-qshell-simulation-hw-source;
  qshellXdbBridge = self.packages.${system}.microblossom-qshell-u280-xdb-bridge;
  qshellU280Simulation = self.packages.${system}.microblossom-d3-qshell-u280-sim;
  qshellAbiSource = qshell.lib.${system}.qshellAbiSource;
  qshellContractSource = qshell.lib.${system}.qshellContractSource;
  qshellAbiSpec = builtins.fromJSON (builtins.readFile "${qshellContractSource}/abi/qshell-abi.json");
  graphSpecs = import ../../nix/microblossom-graph-specs.nix;
  graphOutputNames = lib.concatMap (
    spec:
    let
      prefix = "microblossom-${spec.id}";
    in
    [
      "${prefix}-graph"
      "${prefix}-rtl"
      "${prefix}-qshell-core"
      "${prefix}-qshell-app-hw-source"
      "${prefix}-qshell-u280-app"
      "${prefix}-qshell-u280-app-synth"
      "${prefix}-qshell-v80-app"
      "${prefix}-qshell-v80-app-synth"
    ]
  ) graphSpecs;
  graphOutputsPresent = lib.all (
    name: builtins.hasAttr name self.packages.${system}
  ) graphOutputNames;
  circuitD9U280Integrated =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-u280-integrated-strict;
  circuitD9U280IntegratedSynth =
    self.packages.${system}.microblossom-circuit-level-d9-qshell-u280-integrated-strict-synth;
  circuitD9U280Graph = circuitD9U280Integrated.microblossomValidatedStaticGraph;
  circuitD9U280Static = circuitD9U280Graph.stages.static;
  qshellU280Validation =
    qshell.packages.${system}.qshell-u280-shell.coyoteTwoStage.physical.units.shell.validate;
  circuitD9U280FinalContext = builtins.getContext circuitD9U280Integrated.buildPhase;
  circuitD9U280StaticContext = builtins.getContext circuitD9U280Static.buildCommand;
  contextReferences =
    context: package: builtins.hasAttr (builtins.unsafeDiscardStringContext package.drvPath) context;
  r5ServiceCases = [
    {
      name = "legacy-d3";
      graphId = "code-capacity-repetition-d3";
      packagePrefix = "microblossom-d3";
      graphSha256 = "4b078d3b6c6db24ea9726414569a97b3899be4e532be1c0ebd84b5fa875316c5";
      requestPayloadBytes = 48;
      responsePayloadBytes = 48;
      requestPacketBytes = 96;
      responsePacketBytes = 96;
      requestBeats = 2;
      responseBeats = 2;
      exactCapacity = false;
      rustService = false;
    }
    {
      name = "circuit-d3";
      graphId = "circuit-level-d3";
      packagePrefix = "microblossom-circuit-level-d3";
      graphSha256 = "3e6bfdfeb3cfdb3d47bf29c5da334d84849aacfc548e0145b8db60d7f992b019";
      requestPayloadBytes = 64;
      responsePayloadBytes = 122;
      requestPacketBytes = 112;
      responsePacketBytes = 170;
      requestBeats = 2;
      responseBeats = 3;
      exactCapacity = true;
      rustService = true;
    }
    {
      name = "circuit-d9";
      graphId = "circuit-level-d9";
      packagePrefix = "microblossom-circuit-level-d9";
      graphSha256 = "9582b1c0539c72a7ea76e1a7ca7290df36ff89f8e84f53f65f77d86899bba41a";
      requestPayloadBytes = 760;
      responsePayloadBytes = 3518;
      requestPacketBytes = 808;
      responsePacketBytes = 3566;
      requestBeats = 13;
      responseBeats = 56;
      exactCapacity = true;
      rustService = true;
    }
    {
      name = "circuit-d3-offloading";
      graphId = "circuit-level-d3";
      packagePrefix = "microblossom-circuit-level-d3-offloading";
      graphSha256 = "3e6bfdfeb3cfdb3d47bf29c5da334d84849aacfc548e0145b8db60d7f992b019";
      requestPayloadBytes = 64;
      responsePayloadBytes = 122;
      requestPacketBytes = 112;
      responsePacketBytes = 170;
      requestBeats = 2;
      responseBeats = 3;
      exactCapacity = true;
      rustService = true;
      offloading = true;
      abiId = "circuit-level-d3-offloading";
    }
    {
      name = "circuit-d9-offloading";
      graphId = "circuit-level-d9";
      packagePrefix = "microblossom-circuit-level-d9-offloading";
      graphSha256 = "9582b1c0539c72a7ea76e1a7ca7290df36ff89f8e84f53f65f77d86899bba41a";
      requestPayloadBytes = 760;
      responsePayloadBytes = 3518;
      requestPacketBytes = 808;
      responsePacketBytes = 3566;
      requestBeats = 13;
      responseBeats = 56;
      exactCapacity = true;
      rustService = true;
      offloading = true;
      abiId = "circuit-level-d9-offloading";
    }
  ];
  r5CasePackages =
    service:
    let
      prefix = service.packagePrefix;
    in
    {
      offloading = false;
      abiId = service.graphId;
    }
    // service
    // {
      contract = self.packages.${system}."${prefix}-r5-service-contract";
      source = self.packages.${system}."${prefix}-r5-service-source";
      firmware = self.packages.${system}."${prefix}-r5-service-firmware";
      rustArchive =
        if service.rustService then self.packages.${system}."${prefix}-r5-rust-service" else null;
      rustModelLibrary =
        if service.rustService then
          self.packages.${system}."${prefix}-r5-rust-service-model-library"
        else
          null;
    };
  r5Services = map r5CasePackages r5ServiceCases;
  r5ServiceByName =
    name: lib.findFirst (service: service.name == name) (throw "missing R5 service case") r5Services;
  mkR5ServiceModelCheck =
    service:
    let
      contractRoot = "${service.contract}/share/microblossom/r5-service/${service.graphId}-v1";
      rustModelLibrary = service.rustModelLibrary;
      decoderFlags =
        if service.rustService then
          "-DMICROBLOSSOM_RUST_DECODER_LINKED=1 -DMICROBLOSSOM_RUST_SOFTWARE_ACCELERATOR_LINKED=1 -DMICROBLOSSOM_SERVICE_MODEL=1 -I${service.rustArchive}/include"
          + lib.optionalString service.offloading " -DMICROBLOSSOM_OFFLOADING=1"
        else
          "-DMICROBLOSSOM_TEST_SMOKE_DECODER=1";
      singletonTrace =
        if service.offloading then "operations=15 reads=8 writes=7" else "operations=20 reads=10 writes=10";
      decoderLibrary =
        if service.rustService then
          "${rustModelLibrary}/lib/libmicroblossom_r5_service.a -lpthread -ldl -lm"
        else
          "";
    in
    pkgs.runCommand "microblossom-r5-service-model-${service.name}"
      {
        nativeBuildInputs = [ pkgs.stdenv.cc ];
      }
      ''
        identity_flags=""
        for index in $(seq 0 7); do
          identity_flags="$identity_flags -DCYT_PROVIDER_IDENTITY_WORD_$index=0"
        done
        cc -std=c11 -Wall -Wextra -Werror $identity_flags \
          ${decoderFlags} \
          -I${inputs.coyote-r5-service-provider}/sw/firmware/coprocessor \
          -I${service.source} \
          -I${contractRoot} \
          ${service.source}/service.c ${service.source}/service_test.c \
          ${decoderLibrary} -o service-test
        ./service-test | tee service-test.log
        grep -F \
          'MICROBLOSSOM_R5_SERVICE_PASS graph=${service.graphId}-v1 request_beats=${toString service.requestBeats} response_beats=${toString service.responseBeats} storage_bytes=4096' \
          service-test.log >/dev/null
        grep -F \
          'request_storage_bytes=${toString (service.requestBeats * 64)} response_storage_bytes=4096' \
          service-test.log >/dev/null
        ${lib.optionalString service.rustService ''
          if grep -Eq \
            '^[[:space:]]*uint16_t[[:space:]]+microblossom_rust_service_decode[[:space:]]*\(' \
            ${service.source}/service_test.c; then
            echo 'hosted service model defines a mock Rust decoder' >&2
            exit 1
          fi
          ${pkgs.binutils}/bin/nm -A service-test > linked-symbols.txt
          grep -E '[[:space:]][Tt][[:space:]]+microblossom_rust_service_decode$' \
            linked-symbols.txt >/dev/null
          grep -E '[[:space:]][Tt][[:space:]]+microblossom_rust_software_accelerator_create$' \
            linked-symbols.txt >/dev/null
          grep -F \
            'MICROBLOSSOM_R5_PRODUCTION_TRACE graph=${service.graphId}-v1 case=empty operations=14 reads=8 writes=6 correction_edges=0 weight=0' \
            service-test.log >/dev/null
          grep -F \
            'MICROBLOSSOM_R5_PRODUCTION_TRACE graph=${service.graphId}-v1 case=singleton-smoke ${singletonTrace} correction_edges=1 weight=12' \
            service-test.log >/dev/null
        ''}
        mkdir -p "$out"
        cp service-test.log "$out/"
        ${lib.optionalString service.rustService ''
          cp linked-symbols.txt "$out/"
        ''}
      '';
  flakeLock = builtins.fromJSON (builtins.readFile ../../flake.lock);
in
{
  formatting = (treefmtEval system).config.build.check self;
  max-growable-reduction =
    pkgs.runCommand "microblossom-max-growable-reduction-check"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.jdk11
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out" "$TMPDIR/home"
        export HOME="$TMPDIR/home"
        export MICROBLOSSOM_CIRCUIT_D3_GRAPH=${circuitD3Fixture}/share/microblossom/fixtures/circuit-level-d3-v1/graph.json
        export MICROBLOSSOM_CIRCUIT_D9_GRAPH=${circuitD9Fixture}/share/microblossom/fixtures/circuit-level-d9-v1/graph.json
        cd "$TMPDIR"
        timeout 900 java -Xmx8G \
          -cp ${scala}/share/java/microblossom.jar \
          org.scalatest.tools.Runner \
          -oD -s microblossom.modules.MaxGrowableReductionTest \
          | tee "$out/test.log"
        grep -F 'All tests passed.' "$out/test.log" >/dev/null
        verilator --version > "$out/verilator-version.txt"
      '';
  conflict-reduction =
    pkgs.runCommand "microblossom-conflict-reduction-check"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.jdk11
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out" "$TMPDIR/home"
        export HOME="$TMPDIR/home"
        export MICROBLOSSOM_CIRCUIT_D3_GRAPH=${circuitD3Fixture}/share/microblossom/fixtures/circuit-level-d3-v1/graph.json
        export MICROBLOSSOM_CIRCUIT_D9_GRAPH=${circuitD9Fixture}/share/microblossom/fixtures/circuit-level-d9-v1/graph.json
        cd "$TMPDIR"
        timeout 900 java -Xmx8G \
          -cp ${scala}/share/java/microblossom.jar \
          org.scalatest.tools.Runner \
          -oD -s microblossom.modules.ConflictReductionTest \
          | tee "$out/test.log"
        grep -F 'All tests passed.' "$out/test.log" >/dev/null
        verilator --version > "$out/verilator-version.txt"
      '';
  max-growable-generated-registers =
    pkgs.runCommand "microblossom-max-growable-generated-registers-check"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.python3
        ];
      }
      ''
        d3=${circuitD3Rtl}/share/microblossom/rtl/circuit-level-d3-v1
        d9=${circuitD9Rtl}/share/microblossom/rtl/circuit-level-d9-v1
        d9_core=${circuitD9Core}/share/microblossom/qshell-core/circuit-level-d9-v1

        jq -e '
          .timing.broadcastDelay == 0 and
          .timing.distributedControlConsumerCount == 58 and
          .timing.distributedControlMaxFanout == 32 and
          .timing.distributedControlLatency == 1 and
          .timing.broadcastLatency == 1 and
          .timing.convergecastDelay == 1 and
          .timing.injectedRegisters == [] and
          .timing.executeLatency == 0 and
          .timing.maxGrowablePipelineLatency == 0 and
          .timing.readLatency == 2 and
          .timing.initiationInterval == 1
        ' "$d3/rtl-manifest.json" >/dev/null
        jq -e '
          .timing.broadcastDelay == 0 and
          .timing.distributedControlConsumerCount == 2170 and
          .timing.distributedControlMaxFanout == 32 and
          .timing.distributedControlLatency == 2 and
          .timing.broadcastLatency == 2 and
          .timing.convergecastDelay == 1 and
          .timing.injectedRegisters == ["execute2", "update"] and
          .timing.executeLatency == 2 and
          .timing.maxGrowablePipelineLatency == 2 and
          .timing.maxGrowablePipelineFanIn == 16 and
          .timing.readLatency == 7 and
          .timing.initiationInterval == 1 and
          .timing.executionCutPayload == [
            "state", "compactCommand", "valid", "context", "stall", "propagation"
          ]
        ' "$d9/rtl-manifest.json" >/dev/null
        jq -e --slurp '
          .[1].acceleratorTiming == .[0].timing and
          .[1].acceleratorClockDivideBy == 2
        ' "$d9/rtl-manifest.json" "$d9_core/core-manifest.json" >/dev/null

        D3_RTL="$d3/MicroBlossomBus.v" \
        D9_RTL="$d9/MicroBlossomBus.v" \
          python3 - <<'PY'
        import os
        import re
        from pathlib import Path

        d3 = Path(os.environ["D3_RTL"]).read_text()
        d9 = Path(os.environ["D9_RTL"]).read_text()
        if "maxGrowablePipeline_" in d3 or "pipelineAfter_execute2" in d3 or "pipelineAfter_update" in d3:
            raise SystemExit("circuit d3 unexpectedly contains circuit d9 pipeline registers")

        def register_indices(stage: int) -> set[int]:
            return {
                int(index)
                for index in re.findall(
                    rf"maxGrowablePipeline_{stage}_(\d+)_length", d9
                )
            }

        if register_indices(0) != set(range(256)):
            raise SystemExit("first max-growable boundary is not 256 complete ordered candidates")
        if register_indices(1) != set(range(16)):
            raise SystemExit("second max-growable boundary is not 16 complete ordered candidates")

        conflict_fields = (
            "node1",
            "node2",
            "touch1",
            "touch2",
            "vertex1",
            "vertex2",
            "valid",
        )
        if "conflictPipeline_" in d3:
            raise SystemExit("circuit d3 unexpectedly contains a conflict pipeline boundary")

        conflict_registers = {field: set() for field in conflict_fields}
        conflict_pattern = re.compile(
            r"\breg\s+(?:\[[^\]]+\]\s+)?conflictPipeline_(\d+)_"
            + "(" + "|".join(conflict_fields) + r")\s*;"
        )
        for index, field in conflict_pattern.findall(d9):
            conflict_registers[field].add(int(index))
        expected_conflict_registers = set(range(32))
        incomplete_fields = {
            field: sorted(indices)
            for field, indices in conflict_registers.items()
            if indices != expected_conflict_registers
        }
        if incomplete_fields:
            raise SystemExit(
                "conflict boundary is not 32 complete whole candidates: "
                f"{incomplete_fields}"
            )

        def has_reg(text: str, name: str) -> bool:
            return re.search(
                rf"\breg\s+(?:\[[^\]]+\]\s+)?{re.escape(name)}\s*;",
                text,
            ) is not None

        for field in conflict_fields:
            if has_reg(d3, f"selectedConflict_delay_1_{field}"):
                raise SystemExit("circuit d3 unexpectedly lengthens the conflict tail")
            if not has_reg(d9, f"selectedConflict_delay_1_{field}"):
                raise SystemExit(f"circuit d9 is missing first conflict tail register field {field}")
            if has_reg(d9, f"selectedConflict_delay_2_{field}"):
                raise SystemExit(f"circuit d9 retains a three-cycle conflict tail field {field}")
            if not has_reg(d9, f"convergecastedConflict_{field}"):
                raise SystemExit(f"circuit d9 is missing final conflict tail register field {field}")

        required_stage_fields = (
            "pipelineAfter_execute2_state",
            "pipelineAfter_execute2_compact_valid",
            "pipelineAfter_execute2_compact_isReset",
            "pipelineAfter_execute2_isStalled",
            "pipelineAfter_update_state",
            "pipelineAfter_update_compact_valid",
            "pipelineAfter_update_compact_isReset",
            "pipelineAfter_update_isStalled",
            "pipelineAfter_update_propagatingPeer",
        )
        missing = [field for field in required_stage_fields if field not in d9]
        if missing:
            raise SystemExit(f"generated circuit d9 is missing pipeline payload fields: {missing}")
        if "pipelineAfter_offload3" in d9:
            raise SystemExit("generated circuit d9 contains an unconfigured offload3 cut")
        PY

        mkdir -p "$out"
        cp "$d3/rtl-manifest.json" "$out/circuit-d3-rtl-manifest.json"
        cp "$d9/rtl-manifest.json" "$out/circuit-d9-rtl-manifest.json"
        cp "$d9_core/core-manifest.json" "$out/circuit-d9-core-manifest.json"
      '';
  distributed-control-fanout-test =
    pkgs.runCommand "microblossom-distributed-control-fanout-test"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.jdk11
          pkgs.python3
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out" "$TMPDIR/home"
        export HOME="$TMPDIR/home"
        export MICROBLOSSOM_CIRCUIT_D3_GRAPH=${circuitD3Fixture}/share/microblossom/fixtures/circuit-level-d3-v1/graph.json
        export MICROBLOSSOM_CIRCUIT_D9_GRAPH=${circuitD9Fixture}/share/microblossom/fixtures/circuit-level-d9-v1/graph.json
        cd "$TMPDIR"
        timeout 600 java -Xmx4G \
          -cp ${scala}/share/java/microblossom.jar \
          org.scalatest.tools.Runner \
          -oD -s microblossom.modules.DistributedDualControlFanoutTest \
          | tee "$out/test.log"
        grep -F 'All tests passed.' "$out/test.log" >/dev/null
        python3 ${../../nix/check-distributed-control-fanout.py} \
          --d3 ${circuitD3Rtl}/share/microblossom/rtl/circuit-level-d3-v1/MicroBlossomBus.v \
          --d9 ${circuitD9Rtl}/share/microblossom/rtl/circuit-level-d9-v1/MicroBlossomBus.v \
          | tee "$out/generated-topology.log"
        verilator --version > "$out/verilator-version.txt"
      '';
  circuit-d9-v80-physical-profiles =
    let
      strictPackages = [
        circuitD9V80Default
        circuitD9V80CongestionSpread
        circuitD9V80TimingDriven
      ];
      profilePackages = [
        circuitD9V80CongestionSpread
        circuitD9V80TimingDriven
      ];
      fullGraphIsStrict =
        package:
        let
          contract = package.coyoteTwoStage;
          finalContext = builtins.getContext package.buildPhase;
          references =
            dependency: builtins.hasAttr (builtins.unsafeDiscardStringContext dependency.drvPath) finalContext;
        in
        contract.kind == "app"
        && contract.board == "v80"
        && contract.xilinxVersion == "2025.1"
        && contract.hardwareSource == circuitD9V80Default.coyoteTwoStage.hardwareSource
        && contract.shellPackage == circuitD9V80Default.coyoteTwoStage.shellPackage
        && contract.expectedBitstreams == [ "config_0/vfpga_c0_0.pdi" ]
        && builtins.elem "-DEN_TIMING_CHECK:BOOL=ON" contract.appCmakeFlags
        && lib.hasInfix "-DIMPLEMENTATION_ENFORCE_TIMING:STRING=1" contract.stages.validate.buildPhase
        && contract.stages.routed.drvPath == contract.stages.validationGate.drvPath
        && references contract.stages.validate
        && references contract.stages.validationGate;
      profileStrategiesMatch =
        package:
        let
          profile = package.microblossomPhysicalProfile;
          directives = package.coyoteTwoStage.physical.directives;
        in
        profile.api == "microblossom.v80-physical-profile/v1"
        &&
          profile.stageStrategies == {
            inherit (directives) place physOpt route;
          };
    in
    assert circuitD9V80Default.pname == "microblossom-circuit-level-d9-qshell-v80-app";
    assert !(circuitD9V80Default ? microblossomPhysicalProfile);
    assert
      circuitD9V80CongestionSpread.pname
      == "microblossom-circuit-level-d9-qshell-v80-app-congestion-spread-strict";
    assert
      circuitD9V80TimingDriven.pname
      == "microblossom-circuit-level-d9-qshell-v80-app-timing-driven-strict";
    assert lib.all fullGraphIsStrict strictPackages;
    assert lib.all profileStrategiesMatch profilePackages;
    assert circuitD9V80CongestionSpread.microblossomPhysicalProfile.id == "congestion-spread";
    assert circuitD9V80TimingDriven.microblossomPhysicalProfile.id == "timing-driven";
    assert
      circuitD9V80CongestionSpread.coyoteTwoStage.physical.directives.place == "SSI_SpreadLogic_high";
    assert circuitD9V80CongestionSpread.coyoteTwoStage.physical.directives.physOpt == "Explore";
    assert circuitD9V80CongestionSpread.coyoteTwoStage.physical.directives.route == "AggressiveExplore";
    assert circuitD9V80TimingDriven.coyoteTwoStage.physical.directives.place == "ExtraNetDelay_high";
    assert circuitD9V80TimingDriven.coyoteTwoStage.physical.directives.physOpt == "AggressiveFanoutOpt";
    assert circuitD9V80TimingDriven.coyoteTwoStage.physical.directives.route == "NoTimingRelaxation";
    assert circuitD9V80Default.drvPath != circuitD9V80CongestionSpread.drvPath;
    assert circuitD9V80Default.drvPath != circuitD9V80TimingDriven.drvPath;
    assert circuitD9V80CongestionSpread.drvPath != circuitD9V80TimingDriven.drvPath;
    pkgs.runCommand "microblossom-circuit-d9-v80-physical-profiles" { } ''
      touch "$out"
    '';
  circuit-d9-u280-validated-static-graph =
    assert coyote.rev == v80R5CoyoteRevision;
    assert
      flakeLock.nodes.root.inputs.coyote == [
        "qshell"
        "coyote"
      ];
    assert flakeLock.nodes."coyote-nix".locked.rev == coyoteNix.rev;
    assert flakeLock.nodes."coyote-nix".locked.type == "github";
    assert flakeLock.nodes."coyote-nix".locked.owner == "TUM-DSE";
    assert flakeLock.nodes."coyote-nix".locked.repo == "coyote-nix";
    assert
      circuitD9U280Integrated.pname == "microblossom-circuit-level-d9-qshell-u280-integrated-strict";
    assert
      circuitD9U280IntegratedSynth.pname
      == "microblossom-circuit-level-d9-qshell-u280-integrated-strict-synth";
    assert circuitD9U280Integrated.drvPath != circuitD9U280IntegratedSynth.drvPath;
    assert circuitD9U280Graph.stages.synth.drvPath == circuitD9U280IntegratedSynth.drvPath;
    assert
      circuitD9U280Graph.acceleratorSourceBaseRevision == "990affc28ba7d8c1c5aa4fe38eb60f547e479e87";
    assert
      circuitD9U280Graph.graphSha256
      == "9582b1c0539c72a7ea76e1a7ca7290df36ff89f8e84f53f65f77d86899bba41a";
    assert circuitD9U280Graph.acceleratorTiming.broadcastLatency == 2;
    assert circuitD9U280Graph.acceleratorTiming.executeLatency == 2;
    assert circuitD9U280Graph.acceleratorTiming.maxGrowablePipelineLatency == 2;
    assert circuitD9U280Graph.acceleratorTiming.convergecastDelay == 1;
    assert circuitD9U280Graph.acceleratorTiming.readLatency == 7;
    assert circuitD9U280Graph.acceleratorTiming.initiationInterval == 1;
    assert circuitD9U280Graph.importedStatic == null;
    assert lib.hasInfix "-DEN_TIMING_CHECK:BOOL=ON" circuitD9U280IntegratedSynth.buildPhase;
    assert lib.hasInfix "-DIMPLEMENTATION_ENFORCE_TIMING:STRING=1"
      circuitD9U280IntegratedSynth.buildPhase;
    assert lib.hasInfix "-DEN_TIMING_CHECK:BOOL=ON" circuitD9U280Integrated.buildPhase;
    assert lib.hasInfix "-DIMPLEMENTATION_ENFORCE_TIMING:STRING=1" circuitD9U280Integrated.buildPhase;
    pkgs.runCommand "microblossom-circuit-d9-u280-validated-static-graph" { } ''
      touch "$out"
    '';
  graph-matrix-contract =
    assert builtins.length graphSpecs == 36;
    assert builtins.length (lib.unique (map (spec: spec.id) graphSpecs)) == 36;
    assert graphOutputsPresent;
    pkgs.runCommand "microblossom-graph-matrix-contract" { nativeBuildInputs = [ pkgs.jq ]; } ''
      cat > specs.json <<'EOF'
      ${builtins.toJSON graphSpecs}
      EOF
      jq -e '
        length == 36 and
        ([.[] | select(.generatorVariant == "repetition")] | length == 2) and
        ([.[] | select(.generatorVariant == "planar")] | length == 3) and
        ([.[] | select(.generatorVariant == "rotated")] | length == 13) and
        ([.[] | select(.generatorVariant == "phenomenological")] | length == 8) and
        ([.[] | select(.generatorVariant == "circuit")] | length == 8) and
        ([.[] | select(.generatorVariant == "stim-window")] | length == 2) and
        all(.[]; (.distance >= 3 and (.distance % 2) == 1) and
          (.physicalErrorRate > 0) and (.maxHalfWeight > 0) and
          (.graphSha256 | test("^[0-9a-f]{64}$")))
      ' specs.json >/dev/null
      cp specs.json "$out"
    '';
  qshell-protocol = self.packages.${system}.microblossom-qshell-protocol;
  qshell-u280-xdb-d3 =
    pkgs.runCommand "microblossom-d3-qshell-u280-xdb-check"
      {
        nativeBuildInputs = [
          coyoteTools.vivado
          doctor.xilinxShell
          host
          pkgs.jq
          qshell.packages.${system}.qshell-xdb-u280
        ];
        COYOTE_NIX_XILINX_SHELL = "${doctor.xilinxShell}/bin/xilinx-shell";
        COYOTE_NIX_XILINX_SHARE_ROOT = toString xilinxShareRoot;
        COYOTE_NIX_XILINX_VERSION = qshellLib.boards.u280.simXilinxVersion;
        COYOTE_NIX_NCURSES6_LIB = "${pkgs.ncurses6}/lib/libtinfo.so.6";
        __impureHostDeps = [ (toString xilinxShareRoot) ];
      }
      ''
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
          ${qshellU280Simulation}; then
          find "$XDB_SIM_WORKSPACE" "$XDB_ROOT" -type f \
            \( -name '*.log' -o -name '*.jou' \) -print -exec tail -n 200 '{}' \;
          exit 1
        fi
        if ! microblossom_d3_qshell_coyote \
          --bridge ${qshellXdbBridge}/bin/microblossom-qshell-u280-xdb-bridge \
          --timeout-ms 30000 \
          2>&1 | tee "$out/workload.log"; then
          qshell-xdb-u280 sim time || true
          qshell-xdb-u280 sim read \
            /tb_user/aresetn \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/slow_clk \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/slow_aresetn \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/m_axi_arvalid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/m_axi_arready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/m_axi_rvalid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_frontend/state \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/reset \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/unburstify_result_rValid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/rawFactory_readDataStage_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/rawFactory_readHaltRequest \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/rawFactory_readDataStage_ready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/counter_value \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/fsm_stateReg \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_2_io_push_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_2_io_push_ready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_2_io_pop_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/fsmIsLastFindObstacle_data \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/fsmPushId_data \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/fsmPopId_data \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_2_io_pop_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/slow_microBlossom_io_push_ready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/slow_microBlossom_io_pop_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_3_io_push_ready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_3_io_pop_valid \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_3_io_pop_ready \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_3_io_pushOccupancy \
            /tb_user/inst_DUT/inst_microblossom_qshell_application/inst_core/inst_accelerator/streamFifoCC_3_io_popOccupancy \
            || true
          qshell-xdb-u280 sim coyote-status || true
          exit 1
        fi
        grep -F \
          'MICROBLOSSOM_D3_QSHELL_COYOTE_PASS defects=[0] correction_edges=[2] total_weight=2 operations=14' \
          "$out/workload.log" >/dev/null
        qshell-xdb-u280 sim time > "$out/simulation-time.json"
        qshell-xdb-u280 sim coyote-status > "$out/coyote-status.json"
        qshell-xdb-u280 sim provenance > "$out/provenance.json"
        qshell-xdb-u280 sim bundle --out "$out/bundle" >/dev/null
        jq -e \
          '.host_write_count == 14 and .last_protocol_error == ""' \
          "$out/coyote-status.json" >/dev/null
        test -s "$out/simulation-time.json"
        test -s "$out/provenance.json"
        test -s "$out/bundle/manifest.json"
        cleanup
        trap - EXIT
      '';

  qshell-coyote-bridge = pkgs.runCommand "microblossom-qshell-coyote-bridge-check" { } ''
    ${coyoteBridge}/bin/microblossom-qshell-coyote-bridge --self-test \
      | tee bridge.log
    grep -F 'MICROBLOSSOM_QSHELL_COYOTE_BRIDGE_PASS' bridge.log >/dev/null
    touch "$out"
  '';

  qshell-route-config = pkgs.runCommand "microblossom-qshell-route-config-check" { } ''
    cd "$TMPDIR"
    ${self.packages.${system}.microblossom-qshell-route-config}/bin/microblossom-qshell-route-config \
      --self-test | tee route-config.log
    grep -F 'MICROBLOSSOM_QSHELL_ROUTE_CONFIG_SELFTEST_PASS' route-config.log >/dev/null
    touch "$out"
  '';

  qshell-xdb-bridge = pkgs.runCommand "microblossom-qshell-xdb-bridge-check" { } ''
    ${qshellXdbBridge}/bin/microblossom-qshell-u280-xdb-bridge --self-test \
      | tee bridge.log
    grep -F 'MICROBLOSSOM_QSHELL_XDB_BRIDGE_PASS' bridge.log >/dev/null
    touch "$out"
  '';

  qshell-abi-generated =
    pkgs.runCommand "microblossom-qshell-abi-generated"
      {
        nativeBuildInputs = [
          pkgs.diffutils
          pkgs.python3
        ];
      }
      ''
        python3 ${../../src/qshell/tools/generate_qshell_abi.py} \
          --spec ${qshellContractSource}/abi/qshell-abi.json \
          --rust-out generated.rs \
          --c-out generated.h \
          --python-out generated.py
        diff -u ${../../src/qshell/protocol/src/qshell_abi_generated.rs} generated.rs
        diff -u ${../../src/cpu/r5-service/qshell_abi_generated.h} generated.h
        diff -u ${../../src/qshell/host/qshell_abi_generated.py} generated.py
        if grep -n -E 'pub const (MICROBLOSSOM|QUEKUF)|QSHELL_SCHEMA_(MICROBLOSSOM|QUEKUF)|SCHEMA_(MICROBLOSSOM|QUEKUF)' generated.rs generated.h generated.py; then
          echo 'QShell ABI generator emitted a consumer-owned schema' >&2
          exit 1
        fi
        if grep -n -E \
            '#define QSHELL_(MAGIC|ABI|HEADER_BYTES|CLASS|FLAG|.*SCHEMA)' \
            ${../../src/cpu/r5-service/service.c}; then
          echo "R5 service contains a hand-written QSH2 definition" >&2
          exit 1
        fi
        if grep -n -E \
            '0x32485351|qshell_magic|QSHELL_MAGIC|BEAT_BYTES = [0-9]' \
            ${../../src/qshell/host/microblossom_qshell_coyote_bridge.cpp} \
            ${../../src/qshell/host/microblossom_qshell_xdb_bridge.py}; then
          echo "host bridge contains a hand-written QSH2 definition" >&2
          exit 1
        fi
        PYTHONPATH=${../../src/qshell/host}:$PYTHONPATH python3 ${../../src/qshell/tools/check_qshell_wire_fixture.py} \
          --spec ${qshellContractSource}/abi/qshell-abi.json \
          --fixtures ${../../src/qshell/protocol/wire-fixture.json}
        touch "$out"
      '';
  qshell-coprocessor-mmio =
    pkgs.runCommand "microblossom-qshell-coprocessor-mmio-check"
      { nativeBuildInputs = [ pkgs.iverilog ]; }
      ''
        iverilog -g2012 -DSYNTHESIS -s tb_coprocessor_mmio -o simulation \
          ${../../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          ${../../src/qshell/tests/microblossom_coprocessor_mmio_tb.sv}
        vvp simulation | tee simulation.log
        grep -F MICROBLOSSOM_COPROCESSOR_MMIO_PASS simulation.log >/dev/null
        touch "$out"
      '';

  qshell-coprocessor-application =
    pkgs.runCommand "microblossom-qshell-coprocessor-application-check"
      { nativeBuildInputs = [ verilator_5_014 ]; }
      ''
        core=${qshellCore}/share/microblossom/qshell-core/code-capacity-repetition-d3-v1
        verilator --lint-only --timing --assert -Wno-fatal \
          -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
          --top-module microblossom_coprocessor_application \
          "$core/MicroBlossomBus.v" \
          "$core/microblossom_qshell_clock_div2.sv" \
          ${../../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          ${../../src/qshell/rtl/microblossom_coprocessor_application.sv}
        touch "$out"
      '';

  qshell-coprocessor-contract =
    pkgs.runCommand "microblossom-qshell-coprocessor-contract-check"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.python3Packages.jsonschema
        ];
      }
      ''
        mkdir -p "$out"
        template=${../../src/qshell/contracts/microblossom-d3-coprocessor.template.json}
        ${lib.concatMapStringsSep "\n" (
          service:
          let
            contractRoot = "${service.contract}/share/microblossom/r5-service/${service.graphId}-v1";
            runtimeIdentity = service.firmware.coyoteR5Firmware.runtimeIdentity;
            firmwareAbi = service.firmware.coyoteR5Firmware.firmwareAbi;
          in
          ''
            mkdir -p ${service.name}
            jq -n \
              --arg graphSha256 ${service.graphSha256} \
              '{
                application: {id: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"},
                shell: {compatibilityId: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"},
                provenance: {caller: {graphSha256: $graphSha256}}
              }' > ${service.name}/app.json
            jq -n \
              --arg firmwareAbi ${firmwareAbi} \
              --arg runtimeIdentity ${runtimeIdentity} \
              '{firmwareAbi: $firmwareAbi, runtimeIdentity: $runtimeIdentity}' \
              > ${service.name}/firmware.json
            PYTHONPATH=${../../src/qshell/host}:$PYTHONPATH python3 ${../../src/qshell/tools/build_coprocessor_bundle.py} \
              --template "$template" \
              --graph-contract ${contractRoot}/graph-service-contract.json \
              --schema ${qshellContractSource}/contracts/decoder-contract.schema.json \
              --abi-spec ${qshellContractSource}/abi/qshell-abi.json \
              --application-metadata ${service.name}/app.json \
              --firmware-metadata ${service.name}/firmware.json \
              --output ${service.name}/generated \
              --abi-id ${service.abiId} \
              --qshell-revision ${v80R5QshellRevision} \
              --coyote-revision ${v80R5CoyoteRevision} \
              --coyote-nix-revision ${v80R5CoyoteNixRevision} \
              --implementation-revision ${bundleTestRevision}
            generated=${service.name}/generated
            test "$(jq -er '.graphSha256' "$generated/manifest.json")" = ${service.graphSha256}
            test "$(jq -er '.abi.request.payloadBytes' "$generated/manifest.json")" = ${toString service.requestPayloadBytes}
            test "$(jq -er '.abi.response.payloadBytes' "$generated/manifest.json")" = ${toString service.responsePayloadBytes}
            test "$(jq -er '.abi.request.beats' "$generated/manifest.json")" = ${toString service.requestBeats}
            test "$(jq -er '.abi.response.beats' "$generated/manifest.json")" = ${toString service.responseBeats}
            test "$(jq -er '.auxiliary.coprocessor.max_packet_beats' "$generated/decoder-contract.json")" = ${toString (lib.max service.requestBeats service.responseBeats)}
            test "$(jq -er '.auxiliary.coprocessor.firmware_abi' "$generated/decoder-contract.json")" = ${firmwareAbi}
            test "$(jq -er '.identities.firmwareRuntime' "$generated/manifest.json")" = ${runtimeIdentity}
            test "$(jq -er '.dependencies.qshell' "$generated/manifest.json")" = ${v80R5QshellRevision}
            jq '.provenance.caller.graphSha256 = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"' \
              ${service.name}/app.json > ${service.name}/wrong-app.json
            if PYTHONPATH=${../../src/qshell/host}:$PYTHONPATH python3 ${../../src/qshell/tools/build_coprocessor_bundle.py} \
              --template "$template" \
              --graph-contract ${contractRoot}/graph-service-contract.json \
              --schema ${qshellContractSource}/contracts/decoder-contract.schema.json \
              --abi-spec ${qshellContractSource}/abi/qshell-abi.json \
              --application-metadata ${service.name}/wrong-app.json \
              --firmware-metadata ${service.name}/firmware.json \
              --output ${service.name}/wrong-generated \
              --qshell-revision ${v80R5QshellRevision} \
              --coyote-revision ${v80R5CoyoteRevision} \
              --coyote-nix-revision ${v80R5CoyoteNixRevision} \
              --implementation-revision ${bundleTestRevision}; then
              echo 'bundle builder accepted a graph-mismatched application' >&2
              exit 1
            fi
            test "$(jq -er '.abi.applicationMmio' "$generated/manifest.json")" = \
              'microblossom-${service.abiId}-accelerator-v1'
            if PYTHONPATH=${../../src/qshell/host}:$PYTHONPATH python3 ${../../src/qshell/tools/build_coprocessor_bundle.py} \
              --template "$template" \
              --graph-contract ${contractRoot}/graph-service-contract.json \
              --schema ${qshellContractSource}/contracts/decoder-contract.schema.json \
              --abi-spec ${qshellContractSource}/abi/qshell-abi.json \
              --application-metadata ${service.name}/app.json \
              --firmware-metadata ${service.name}/firmware.json \
              --output ${service.name}/wrong-abi-generated \
              --abi-id ${if service.offloading then service.graphId else "${service.graphId}-offloading"} \
              --qshell-revision ${v80R5QshellRevision} \
              --coyote-revision ${v80R5CoyoteRevision} \
              --coyote-nix-revision ${v80R5CoyoteNixRevision} \
              --implementation-revision ${bundleTestRevision}; then
              echo 'bundle builder accepted firmware of another accelerator variant' >&2
              exit 1
            fi
            cp -r "$generated" "$out/${service.name}"
          ''
        ) r5Services}
      '';

  r5-graph-package-contract =
    pkgs.runCommand "microblossom-r5-graph-package-contract" { nativeBuildInputs = [ pkgs.jq ]; }
      ''
        ${lib.concatMapStringsSep "\n" (
          service:
          let
            appSource = self.packages.${system}."${service.packagePrefix}-qshell-coprocessor-app-hw-source";
            contractRoot = "${service.contract}/share/microblossom/r5-service/${service.graphId}-v1";
          in
          ''
            cmp ${appSource}/metadata/graph-service-contract.json \
              ${contractRoot}/graph-service-contract.json
            jq -e --slurpfile contract ${contractRoot}/graph-service-contract.json '
              .graphSha256 == $contract[0].graph.sha256 and
              .coprocessor.requestPacketBytes == $contract[0].protocol.request.packetBytes and
              .coprocessor.responsePacketBytes == $contract[0].protocol.response.packetBytes and
              .coprocessor.requestBeats == $contract[0].protocol.request.beats and
              .coprocessor.responseBeats == $contract[0].protocol.response.beats
            ' ${appSource}/core-manifest.json >/dev/null
          ''
        ) r5Services}
        touch "$out"
      '';

  r5-service-contract = (r5ServiceByName "legacy-d3").contract;
  r5-service-contract-circuit-d3 = (r5ServiceByName "circuit-d3").contract;
  r5-service-contract-circuit-d9 = (r5ServiceByName "circuit-d9").contract;
  r5-service-model = mkR5ServiceModelCheck (r5ServiceByName "legacy-d3");
  r5-service-model-circuit-d3 = mkR5ServiceModelCheck (r5ServiceByName "circuit-d3");
  r5-service-model-circuit-d9 = mkR5ServiceModelCheck (r5ServiceByName "circuit-d9");
  r5-service-model-circuit-d3-offloading = mkR5ServiceModelCheck (
    r5ServiceByName "circuit-d3-offloading"
  );
  r5-service-model-circuit-d9-offloading = mkR5ServiceModelCheck (
    r5ServiceByName "circuit-d9-offloading"
  );
  r5-rust-service-circuit-d3 = (r5ServiceByName "circuit-d3").rustArchive;
  r5-rust-service-circuit-d9 = (r5ServiceByName "circuit-d9").rustArchive;
  r5-rust-materializer-circuit-d3 =
    self.packages.${system}.microblossom-circuit-level-d3-r5-rust-materializer-test;
  r5-rust-materializer-circuit-d9 =
    self.packages.${system}.microblossom-circuit-level-d9-r5-rust-materializer-test;
  r5-rust-materializer-circuit-d3-offloading =
    self.packages.${system}.microblossom-circuit-level-d3-offloading-r5-rust-materializer-test;
  r5-rust-materializer-circuit-d9-offloading =
    self.packages.${system}.microblossom-circuit-level-d9-offloading-r5-rust-materializer-test;
  r5-service-firmware-circuit-d3-offloading = (r5ServiceByName "circuit-d3-offloading").firmware;
  r5-service-firmware-circuit-d9-offloading = (r5ServiceByName "circuit-d9-offloading").firmware;
  r5-rtl-cosim-circuit-d3-offloading =
    self.packages.${system}.microblossom-circuit-level-d3-offloading-r5-rtl-cosim;
  r5-service-firmware = (r5ServiceByName "legacy-d3").firmware;
  r5-service-firmware-circuit-d3 = (r5ServiceByName "circuit-d3").firmware;
  r5-service-firmware-circuit-d9 = (r5ServiceByName "circuit-d9").firmware;
  r5-firmware-storage-contract =
    pkgs.runCommand "microblossom-r5-firmware-storage-contract" { nativeBuildInputs = [ pkgs.jq ]; }
      ''
        ${lib.concatMapStringsSep "\n"
          (service: ''
            firmware=${service.firmware}
            symbols="$firmware/analysis/symbols.txt"
            map="$firmware/firmware/r5.map"
            grep -E '[[:space:]][bB][[:space:]]+response_packet$' "$symbols" >/dev/null
            grep -E '[[:space:]][bB][[:space:]]+correction_edges$' "$symbols" >/dev/null
            grep -F '__bss_end' "$map" >/dev/null
            grep -F 'rust-service/libmicroblossom_r5_service.a' "$map" >/dev/null
            test -s "$firmware/metadata/binary-policy.json"
            test "$(jq -er '.firmwareAbi' "$firmware/metadata/firmware.json")" = \
              '${service.firmware.coyoteR5Firmware.firmwareAbi}'
            test "$(jq -er '.runtimeIdentity' "$firmware/metadata/firmware.json")" = \
              '${service.firmware.coyoteR5Firmware.runtimeIdentity}'
            archive_sha256="$(cat ${service.rustArchive}/metadata/archive-sha256)"
            test "$(jq -er '.rustService.archiveSha256' \
              "$firmware/metadata/firmware.json")" = "$archive_sha256"
            test "$(jq -er '.rustService.decodeEnabled' \
              "$firmware/metadata/firmware.json")" = true
            jq -e '
              .hardFloatAbi == false and .unwind == false and
              .allocator == false and .dynamic == false and .tls == false and
              .initializedWritableData == false and
              (.unresolvedSymbols | length) == 0
            ' "$firmware/metadata/binary-policy.json" >/dev/null
          '')
          [
            (r5ServiceByName "circuit-d3")
            (r5ServiceByName "circuit-d9")
            (r5ServiceByName "circuit-d3-offloading")
            (r5ServiceByName "circuit-d9-offloading")
          ]
        }
        touch "$out"
      '';
  d3-golden-decode = self.packages.${system}.microblossom-d3-golden-decode;
  d3-qshell-golden-decode = self.packages.${system}.microblossom-d3-qshell-golden-decode;

  qshell-clock =
    pkgs.runCommand "microblossom-qshell-clock"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        mkdir -p "$out"
        verilator --binary --timing --assert -Wno-fatal \
          -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
          --Mdir obj_dir-u280 \
          --top-module tb_clock_div2 \
          ${../../src/qshell/rtl/microblossom_qshell_clock_div2.sv} \
          ${../../src/qshell/tests/microblossom_qshell_clock_div2_tb.sv}
        ./obj_dir-u280/Vtb_clock_div2 2>&1 | tee "$out/u280-test.log"
        grep -F 'MICROBLOSSOM_QSHELL_CLOCK_DIV2_U280_PASS' \
          "$out/u280-test.log" >/dev/null

        verilator --binary --timing --assert -Wno-fatal \
          -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
          -DMICROBLOSSOM_VERSAL_HBM \
          --Mdir obj_dir-v80 \
          --top-module tb_clock_div2 \
          ${../../src/qshell/rtl/microblossom_qshell_clock_div2.sv} \
          ${../../src/qshell/tests/microblossom_qshell_clock_div2_tb.sv}
        ./obj_dir-v80/Vtb_clock_div2 2>&1 | tee "$out/v80-test.log"
        grep -F 'MICROBLOSSOM_QSHELL_CLOCK_DIV2_V80_PASS' \
          "$out/v80-test.log" >/dev/null
        verilator --version > "$out/verilator-version.txt"
      '';

  qshell-envelope =
    pkgs.runCommand "microblossom-qshell-envelope"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.jq
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        abi=${qshellAbiSource}/src/abi/hdl
        test -s "$abi/qshell_abi_generated.svh"
        test "$(jq -er '.nodes.qshell.locked.rev' ${../../flake.lock})" = \
          ${v80R5QshellRevision}
        mkdir -p "$out"
        verilator --binary --timing --assert -Wno-fatal \
          -I"$abi" -I${../../src/qshell/rtl} \
          --top-module tb_envelope \
          ${../../src/qshell/rtl/microblossom_qshell_envelope.sv} \
          ${../../src/qshell/tests/microblossom_qshell_envelope_tb.sv}
        ./obj_dir/Vtb_envelope 2>&1 | tee "$out/test.log"
        grep -F 'MICROBLOSSOM_QSHELL_ENVELOPE_PASS' "$out/test.log" >/dev/null
        cp "$abi/qshell_abi_generated.svh" "$out/"
        cp ${../../src/qshell/rtl/microblossom_schema.svh} "$out/"
        verilator --version > "$out/verilator-version.txt"
      '';

  host-graph-identity =
    pkgs.runCommand "microblossom-host-graph-identity"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.verilator
          pkgs.gnumake
          pkgs.gcc
        ];
      }
      ''
        mkdir -p "$out"
        python ${../../src/qshell/tests/test_render_host_wrapper.py} \
          ${../../src/qshell/render_host_wrapper.py} | tee "$out/renderer.log"
        ${lib.concatMapStringsSep "\n"
          (
            spec:
            let
              app =
                if spec.id == "code-capacity-repetition-d3" then
                  qshellAppHwSource
                else
                  self.packages.${system}."microblossom-${spec.id}-qshell-app-hw-source";
              other = lib.findFirst (item: item.id == "circuit-level-d3") null graphSpecs;
              packed =
                sha:
                lib.concatStrings (lib.reverseList (builtins.genList (i: builtins.substring (2 * i) 2 sha) 32));
            in
            ''
              mkdir ${spec.id}
              cd ${spec.id}
              app=${app}/src/microblossom
              hdl="$app/hdl"
              if python ${../../src/qshell/render_host_wrapper.py} \
                ${../../src/qshell/app/src/microblossom/vfpga_top.svh} \
                ${app}/core-manifest.json ${other.graphSha256} rejected.svh; then
                echo 'Mismatched selected graph/core identity was accepted' >&2
                exit 1
              fi
              python ${../../src/qshell/tests/inert_accelerator.py} "$hdl/MicroBlossomBus.v" > inert.sv
              verilator --binary --timing --assert -Wno-fatal \
                -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
                --top-module tb_host_identity -I"$app" -I"$hdl" \
                "$hdl/microblossom_qshell_frontend.sv" \
                "$hdl/microblossom_qshell_core.sv" \
                "$hdl/microblossom_qshell_clock_div2.sv" \
                "$hdl/microblossom_qshell_envelope.sv" \
                "$hdl/microblossom_qshell_application.sv" \
                inert.sv ${../../src/qshell/tests/microblossom_host_identity_tb.sv}
              ./obj_dir/Vtb_host_identity +correct=${packed spec.graphSha256} \
                +wrong=${packed other.graphSha256} | tee "$out/${spec.id}.log"
              cp "$app/vfpga_top.svh" "$out/${spec.id}-vfpga_top.svh"
              cd ..
            ''
          )
          (
            builtins.filter (
              spec:
              builtins.elem spec.id [
                "code-capacity-repetition-d3"
                "circuit-level-d9"
              ]
            ) graphSpecs
          )
        }
      '';

  qshell-app-source =
    pkgs.runCommand "microblossom-qshell-app-source"
      {
        nativeBuildInputs = [
          pkgs.jq
          verilator_5_014
        ];
      }
      ''
        app=${qshellAppHwSource}/src/microblossom
        hdl="$app/hdl"
        test -s ${qshellAppHwSource}/CMakeLists.txt
        test -s ${qshellSimulationHwSource}/CMakeLists.txt
        grep -F 'QSHELL_APPLICATION_SOURCE_DIRS' \
          ${qshellSimulationHwSource}/CMakeLists.txt >/dev/null
        test -s ${qshellSimulationHwSource}/src/shell/hdl/qshell_dynamic_service.sv
        test -s ${qshellSimulationHwSource}/src/app/microblossom/vfpga_top.svh
        test -s "$app/vfpga_top.svh"
        test -s "$app/init_ip.tcl"
        test -s "$app/microblossom_qshell_timing.xdc"
        grep -F 'set_false_path -to $mb_local_reset_clear_pins' \
          "$app/microblossom_qshell_timing.xdc" >/dev/null
        grep -F 'set_max_delay -datapath_only 4.000' \
          "$app/microblossom_qshell_timing.xdc" >/dev/null
        grep -F 'set_bus_skew 8.000' \
          "$app/microblossom_qshell_timing.xdc" >/dev/null
        grep -F 'get_cells -quiet -hierarchical' \
          "$app/microblossom_qshell_timing.xdc" >/dev/null
        if grep -E '^(if|foreach) ' "$app/microblossom_qshell_timing.xdc"; then
          echo 'timing XDC contains unsupported Tcl control flow' >&2
          exit 1
        fi
        grep -F 'USED_IN_IMPLEMENTATION true' "$app/init_ip.tcl" >/dev/null
        grep -F 'MICROBLOSSOM_VERSAL_HBM' "$app/init_ip.tcl" >/dev/null
        grep -F 'xcv80*' "$app/init_ip.tcl" >/dev/null
        grep -F '.SIM_DEVICE("VERSAL_HBM")' \
          "$hdl/microblossom_qshell_clock_div2.sv" >/dev/null

        clock_divider="$hdl/microblossom_qshell_clock_div2.sv"
        verilator -E -P \
          "$clock_divider" > clock-divider-u280.sv
        verilator -E -P \
          -DMICROBLOSSOM_VERSAL_HBM \
          "$clock_divider" > clock-divider-v80.sv
        test "$(grep -Fc '.HARDSYNC_CLR("TRUE")' clock-divider-v80.sv)" = 1
        if grep -F 'HARDSYNC_CLR' clock-divider-u280.sv; then
          echo 'U280 clock divider enables Versal-only hard CLR synchronization' >&2
          exit 1
        fi
        grep -F '.SIM_DEVICE("VERSAL_HBM")' clock-divider-v80.sv >/dev/null
        grep -F '.SIM_DEVICE("ULTRASCALE")' clock-divider-u280.sv >/dev/null
        grep -F 'vfpga_src_dir/hdl' \
          ${coyote}/scripts/cr_prjcts/cr_user.tcl.in >/dev/null
        test ! -e "$app/microblossom_qshell_application.sv"
        for source in \
          MicroBlossomBus.v \
          microblossom_schema.svh \
          microblossom_qshell_frontend.sv \
          microblossom_qshell_core.sv \
          microblossom_qshell_clock_div2.sv \
          microblossom_qshell_envelope.sv \
          microblossom_qshell_application.sv \
          qshell_abi_generated.svh; do
          test -s "$hdl/$source"
        done
        grep -F 'load_apps(VFPGA_C0_0 "src/microblossom")' \
          ${qshellAppHwSource}/CMakeLists.txt >/dev/null
        test "$(jq -er '.graphSha256' ${qshellAppHwSource}/core-manifest.json)" = \
          4b078d3b6c6db24ea9726414569a97b3899be4e532be1c0ebd84b5fa875316c5
        test "$(jq -er '.qshellRevision' ${qshellAppHwSource}/core-manifest.json)" = \
          ${v80R5QshellRevision}
        touch "$out"
      '';

  qshell-coprocessor-package =
    assert qshell.rev == v80R5QshellRevision;
    assert coyote.rev == v80R5CoyoteRevision;
    assert qshell.inputs."coyote-nix".rev == v80R5CoyoteNixRevision;
    assert qshellLib.applicationContract.recordAbi == qshellAbiSpec.version;
    assert qshellLib.applicationContract.controlAbi == "qshell-control";
    assert qshellLib.applicationContract.coyoteExternalServiceInterface == 1;
    assert qshellLib.applicationContract.coyoteResidentControlInterface == 1;
    assert qshellCoprocessorApp.coyoteTwoStage.kind == "app";
    assert qshellCoprocessorApp.coyoteTwoStage.board == "v80";
    assert
      qshell.packages.${system}.qshell-v80-r5-shell
      == qshell.packages.${system}.qshell-v80-coprocessor-shell;
    assert
      qshellCoprocessorApp.coyoteTwoStage.shellPackage == qshell.packages.${system}.qshell-v80-r5-shell;
    pkgs.runCommand "microblossom-qshell-coprocessor-package" { nativeBuildInputs = [ pkgs.jq ]; } ''
      test "$(jq -er '.nodes.qshell.locked.rev' ${../../flake.lock})" = \
        ${v80R5QshellRevision}
      test "$(jq -er '.coprocessor.logicalPort' \
        ${qshellCoprocessorAppHwSource}/core-manifest.json)" = 0
      test "$(jq -er '.coprocessor.streamAbi' \
        ${qshellCoprocessorAppHwSource}/core-manifest.json)" = 1
      test "$(jq -er '.coprocessor.mmioAbi' \
        ${qshellCoprocessorAppHwSource}/core-manifest.json)" = 1
      test "$(jq -er '.coprocessor.integrationState' \
        ${qshellCoprocessorAppHwSource}/core-manifest.json)" = connected
      grep -F 'microblossom_coprocessor_application' \
        ${qshellCoprocessorAppHwSource}/src/microblossom-coprocessor/vfpga_top.svh >/dev/null
      grep -F 'axis_coprocessor_recv[0]' \
        ${qshellCoprocessorAppHwSource}/src/microblossom-coprocessor/vfpga_top.svh >/dev/null
      test -s ${qshellCoprocessorAppHwSource}/src/microblossom/hdl/microblossom_coprocessor_mmio.sv
      test -s ${qshellCoprocessorAppHwSource}/src/microblossom/hdl/microblossom_coprocessor_application.sv
      coprocessor_cmake=${qshellCoprocessorAppHwSource}/CMakeLists.txt
      floorplan="$(sed -n 's/^set(FPLAN_PATH "\(.*\)")$/\1/p' \
        "$coprocessor_cmake")"
      validation_line="$(grep -n '^validation_checks_hw()' "$coprocessor_cmake" | cut -d: -f1)"
      floorplan_line="$(grep -n '^set(FPLAN_PATH ' "$coprocessor_cmake" | cut -d: -f1)"
      create_line="$(grep -n '^create_hw()' "$coprocessor_cmake" | cut -d: -f1)"
      test "$validation_line" -lt "$floorplan_line"
      test "$floorplan_line" -lt "$create_line"
      test -s "$floorplan"
      parent_floorplan=${qshell.outPath}/hw/floorplans/qshell_v80.xdc
      grep -F 'BUFGCE_DIV_X6Y0:BUFGCE_DIV_X6Y3' "$parent_floorplan" >/dev/null
      grep -F 'set_property NOC_HIGH_ID_MIN 6' "$parent_floorplan" >/dev/null
      grep -F 'set_property NOC_HIGH_ID_MAX 63' "$parent_floorplan" >/dev/null
      if grep -E 'BUFGCE_DIV_X(5|7)' "$parent_floorplan"; then
        echo 'V80 parent floorplan captures a static clock tile' >&2
        exit 1
      fi
      floorplan_extension=${../../src/qshell/app/src/microblossom-coprocessor/microblossom_v80_floorplan_extension.xdc}
      if grep -F 'resize_pblock' "$floorplan_extension"; then
        echo 'packaged application attempts to resize the routed parent pblock' >&2
        exit 1
      fi
      if grep -E '^(if|foreach) ' "$floorplan_extension"; then
        echo 'floorplan XDC contains unsupported Tcl control flow' >&2
        exit 1
      fi
      app_link=${coyote}/scripts/dyn/flow_app_link.tcl.in
      grep -F 'add_files -fileset [get_filesets constrs_1] "$cfg(fplan_path)"' \
        "$app_link" >/dev/null
      grep -F 'set_property PROCESSING_ORDER LATE' "$app_link" >/dev/null
      touch "$out"
    '';

  circuit-d9-r5-physical-application-contract =
    assert acceptedR5Shell == acceptedR5Qshell.packages.${system}.qshell-v80-r5-shell;
    assert toString acceptedR5Shell == acceptedR5ShellOutputPath;
    assert acceptedR5Shell.drvPath == acceptedR5ShellDrvPath;
    assert circuitD9CoprocessorApp.coyoteTwoStage.kind == "app";
    assert circuitD9CoprocessorApp.coyoteTwoStage.board == "v80";
    assert circuitD9CoprocessorApp.coyoteTwoStage.fpgaPart == "xcv80-lsva4737-2MHP-e-S";
    assert circuitD9CoprocessorApp.coyoteTwoStage.xilinxVersion == "2025.1";
    assert circuitD9CoprocessorApp.coyoteTwoStage.shellPackage == acceptedR5Shell;
    assert circuitD9CoprocessorApp.coyoteTwoStage.coyoteSource == toString acceptedR5Coyote;
    assert
      circuitD9CoprocessorApp.coyoteTwoStage.hardwareSource == toString circuitD9CoprocessorHwSource;
    assert circuitD9CoprocessorContract.acceptedAcceleratorRevision == acceptedCircuitD9Revision;
    assert circuitD9CoprocessorContract.acceleratorRtlSha256 == acceptedCircuitD9RtlSha256;
    assert circuitD9CoprocessorContract.clockDividerSha256 == acceptedCircuitD9ClockDividerSha256;
    assert circuitD9CoprocessorContract.graph.id == "circuit-level-d9";
    assert
      circuitD9CoprocessorContract.graph.sha256
      == "9582b1c0539c72a7ea76e1a7ca7290df36ff89f8e84f53f65f77d86899bba41a";
    assert circuitD9CoprocessorContract.graph.vertexNum == 433;
    assert circuitD9CoprocessorContract.graph.edgeNum == 1737;
    assert circuitD9CoprocessorContract.graph.virtualVertexNum == 73;
    assert
      circuitD9CoprocessorContract.acceleratorTiming.injectedRegisters == [
        "execute2"
        "update"
      ];
    assert circuitD9CoprocessorContract.acceleratorTiming.maxGrowablePipelineLatency == 2;
    assert circuitD9CoprocessorContract.acceleratorTiming.initiationInterval == 1;
    assert circuitD9CoprocessorContract.applicationClock.periodNs == 4.000;
    assert circuitD9CoprocessorContract.applicationClock.frequencyMHz == 250;
    assert circuitD9CoprocessorContract.shell.profile == "non-strict-4ns";
    assert circuitD9CoprocessorContract.shell.derivationPath == acceptedR5ShellDrvPath;
    assert circuitD9CoprocessorContract.shell.outputPath == acceptedR5ShellOutputPath;
    assert circuitD9CoprocessorContract.shell.staticPackage == acceptedR5StaticOutputPath;
    assert circuitD9CoprocessorContract.shell.compatibilityId == acceptedR5ShellCompatibilityId;
    assert circuitD9CoprocessorContract.shell.capacityStatus == "expanded-r5-application-region";
    assert
      circuitD9CoprocessorContract.shell.resourceEnvelope == {
        slice = "SLICE_X204Y192:SLICE_X323Y767";
        bufgceDiv = "BUFGCE_DIV_X6Y0:BUFGCE_DIV_X6Y3";
        nocHighIdMin = 6;
        nocHighIdMax = 63;
      };
    assert circuitD9CoprocessorContract.implementation.kind == "application-only";
    assert circuitD9CoprocessorContract.implementation.enforceTiming == false;
    assert circuitD9CoprocessorContract.implementation.timingViolationsRemainVisible;
    assert circuitD9CoprocessorContract.buildInterpretation == "physical-application-integration";
    assert circuitD9CoprocessorContract.routeCompatibility == "required-by-package";
    assert circuitD9CoprocessorContract.physicalAcceptance == "requires-successful-package-build";
    assert circuitD9CoprocessorContract.firmwareIncluded == false;
    assert circuitD9CoprocessorContract.serviceCorrectness == "not-claimed";
    assert circuitD9CoprocessorContract.r5DecoderRuntimeAcceptance == "not-claimed";
    assert
      circuitD9CoprocessorProject.microblossomCircuitD9R5PhysicalApplication
      == circuitD9CoprocessorContract;
    assert lib.elem "-DN_COPROCESSOR_PORTS:STRING=1"
      circuitD9CoprocessorApp.coyoteTwoStage.appCmakeFlags;
    assert lib.elem "-DSHELL_PATH=${acceptedR5Shell}"
      circuitD9CoprocessorApp.coyoteTwoStage.appCmakeFlags;
    assert lib.elem "-DEN_TIMING_CHECK:BOOL=OFF" circuitD9CoprocessorApp.coyoteTwoStage.appCmakeFlags;
    assert !(lib.any (lib.hasPrefix "-DACLK_F") circuitD9CoprocessorApp.coyoteTwoStage.appCmakeFlags);
    # Source manifests name future physical outputs as provenance.
    # Check generated source files without realizing those outputs.
    pkgs.runCommand "microblossom-circuit-d9-r5-physical-application-contract"
      { nativeBuildInputs = [ pkgs.jq ]; }
      ''
        core=${circuitD9Core}/share/microblossom/qshell-core/circuit-level-d9-v1
        candidate=${circuitD9CoprocessorHwSource}/src/microblossom/hdl
        for source in MicroBlossomBus.v microblossom_qshell_frontend.sv \
          microblossom_qshell_core.sv microblossom_qshell_clock_div2.sv \
          microblossom_qshell_envelope.sv microblossom_qshell_application.sv \
          qshell_abi_generated.svh; do
          cmp "$core/$source" "$candidate/$source"
        done
        cmp ${../../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          "$candidate/microblossom_coprocessor_mmio.sv"
        cmp ${../../src/qshell/rtl/microblossom_coprocessor_application.sv} \
          "$candidate/microblossom_coprocessor_application.sv"
        if grep -F 'set(FPLAN_PATH ' ${circuitD9CoprocessorHwSource}/CMakeLists.txt; then
          echo 'application source overrides the exported parent floorplan' >&2
          exit 1
        fi
        test "$(sha256sum "$candidate/MicroBlossomBus.v" | cut -d' ' -f1)" = \
          ${acceptedCircuitD9RtlSha256}
        test "$(sha256sum "$candidate/microblossom_qshell_clock_div2.sv" | cut -d' ' -f1)" = \
          ${acceptedCircuitD9ClockDividerSha256}
        jq -e '
          .fixtureId == "circuit-level-d9-v1"
          and .graphSha256 == "9582b1c0539c72a7ea76e1a7ca7290df36ff89f8e84f53f65f77d86899bba41a"
          and .acceleratorClockDivideBy == 2
          and .acceleratorTiming.injectedRegisters == ["execute2", "update"]
          and .acceleratorTiming.maxGrowablePipelineLatency == 2
          and .acceleratorTiming.initiationInterval == 1
        ' "$core/core-manifest.json" >/dev/null
        jq -e --slurpfile core "$core/core-manifest.json" '
          def identity: {fixtureId, graphSha256, acceleratorRtlSha256,
            acceleratorClockDivideBy, acceleratorTiming, protocolVersion,
            internalRecordBytes, codeDistance, measurementRounds};
          identity == ($core[0] | identity)
          and .coprocessor == {logicalPort: 0, streamAbi: 1, mmioAbi: 1,
            integrationState: "hardware-only"}
          and .physicalApplication.graph.sha256 == .graphSha256
          and .physicalApplication.acceleratorRtlSha256 == .acceleratorRtlSha256
        ' ${circuitD9CoprocessorHwSource}/core-manifest.json >/dev/null
        jq -e --arg qshell ${acceptedR5Qshell.rev} \
          --arg coyote ${acceptedR5Coyote.rev} \
          --arg tooling ${acceptedR5CoyoteNix.rev} \
          --arg doctor ${inputs.qshell-r5-accepted.inputs.doctor-cluster-xilinx.rev} '
            .physicalApplication.shell |
            .qshellRevision == $qshell and .coyoteRevision == $coyote and
            .coyoteNixRevision == $tooling and .doctorRevision == $doctor
          ' ${circuitD9CoprocessorHwSource}/core-manifest.json >/dev/null
        if grep -F 'FPLAN_PATH' ${../../src/qshell/app/CMakeLists.txt}; then
          echo 'application source overrides the exported parent floorplan' >&2
          exit 1
        fi
        touch "$out"
      '';

  qshell-application =
    pkgs.runCommand "microblossom-qshell-application"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        core=${qshellCore}/share/microblossom/qshell-core/code-capacity-repetition-d3-v1
        mkdir -p "$out"
        verilator --binary --timing --assert -Wno-fatal \
          -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
          -I"$core" \
          --top-module tb_application \
          "$core/MicroBlossomBus.v" \
          "$core/microblossom_qshell_frontend.sv" \
          "$core/microblossom_qshell_core.sv" \
          "$core/microblossom_qshell_clock_div2.sv" \
          "$core/microblossom_qshell_envelope.sv" \
          "$core/microblossom_qshell_application.sv" \
          ${../../src/qshell/tests/microblossom_qshell_application_tb.sv}
        timeout 120 ./obj_dir/Vtb_application 2>&1 | tee "$out/test.log"
        grep -F 'MICROBLOSSOM_QSHELL_APPLICATION_PASS' "$out/test.log" >/dev/null
        cp "$core/core-manifest.json" "$out/"
        verilator --version > "$out/verilator-version.txt"
      '';

  qshell-core =
    pkgs.runCommand "microblossom-qshell-core"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.jq
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        core=${qshellCore}/share/microblossom/qshell-core/code-capacity-repetition-d3-v1
        test "$(jq -er '.outerQshellEnvelope' "$core/core-manifest.json")" = 'QShell ABI 2'
        test "$(jq -er '.qshellRevision' "$core/core-manifest.json")" = \
          ${v80R5QshellRevision}
        test "$(sha256sum "$core/MicroBlossomBus.v" | cut -d' ' -f1)" = \
          "$(jq -er '.acceleratorRtlSha256' "$core/core-manifest.json")"
        test "$(sha256sum "$core/microblossom_qshell_clock_div2.sv" | cut -d' ' -f1)" = \
          "$(jq -er '.clockDividerSha256' "$core/core-manifest.json")"
        test "$(sha256sum "$core/microblossom_qshell_envelope.sv" | cut -d' ' -f1)" = \
          "$(jq -er '.envelopeSha256' "$core/core-manifest.json")"
        test "$(sha256sum "$core/microblossom_qshell_application.sv" | cut -d' ' -f1)" = \
          "$(jq -er '.applicationSha256' "$core/core-manifest.json")"
        test "$(sha256sum "$core/qshell_abi_generated.svh" | cut -d' ' -f1)" = \
          "$(jq -er '.qshellAbiSha256' "$core/core-manifest.json")"
        test "$(sha256sum "$core/microblossom_schema.svh" | cut -d' ' -f1)" = \
          "$(jq -er '.microblossomSchemaSha256' "$core/core-manifest.json")"
        mkdir -p "$out"
        verilator --binary --timing --assert -Wno-fatal \
          --top-module tb_core \
          "$core/MicroBlossomBus.v" \
          "$core/microblossom_qshell_frontend.sv" \
          "$core/microblossom_qshell_core.sv" \
          ${../../src/qshell/tests/microblossom_qshell_core_tb.sv}
        timeout 120 ./obj_dir/Vtb_core 2>&1 | tee "$out/test.log"
        grep -F 'MICROBLOSSOM_QSHELL_CORE_PASS' "$out/test.log" >/dev/null
        verilator --lint-only -Wno-fatal \
          -DMICROBLOSSOM_SIM_CLOCK_DIVIDER \
          -I"$core" \
          --top-module microblossom_qshell_application \
          "$core/MicroBlossomBus.v" \
          "$core/microblossom_qshell_frontend.sv" \
          "$core/microblossom_qshell_core.sv" \
          "$core/microblossom_qshell_clock_div2.sv" \
          "$core/microblossom_qshell_envelope.sv" \
          "$core/microblossom_qshell_application.sv"
        cp "$core/core-manifest.json" "$out/"
        verilator --version > "$out/verilator-version.txt"
      '';

  qshell-frontend =
    pkgs.runCommand "microblossom-qshell-frontend"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        mkdir -p "$out"
        verilator --binary --timing --assert -Wno-fatal \
          --top-module tb \
          ${../../src/qshell/rtl/microblossom_qshell_frontend.sv} \
          ${../../src/qshell/tests/microblossom_qshell_frontend_tb.sv}
        ./obj_dir/Vtb 2>&1 | tee "$out/test.log"
        grep -F 'MICROBLOSSOM_QSHELL_FRONTEND_PASS' "$out/test.log" >/dev/null
        verilator --version > "$out/verilator-version.txt"
      '';

  rust-package-contract = pkgs.runCommand "microblossom-rust-package-contract" { } ''
    test -x ${coyoteBridge}/bin/microblossom-qshell-coyote-bridge
    test -x ${coyoteRunner}/bin/microblossom-d3-qshell-coyote-run
    ${coyoteRunner}/bin/microblossom-d3-qshell-coyote-run --help \
      | grep -F 'Run the canonical d3 workload through a QShell Coyote beat bridge' >/dev/null
    test -x ${host}/bin/micro_blossom
    test -x ${host}/bin/generate_nix_d3_fixture
    test -x ${host}/bin/microblossom_d3_qshell_coyote
    test ! -e ${host}/lib

    test -x ${simRunner}/bin/micro_blossom
    test -x ${simRunner}/bin/generate_nix_d3_fixture
    test -x ${simRunner}/bin/embedded_simulator
    test ! -e ${simRunner}/lib

    contract=${protocol}/share/microblossom/qshell-protocol
    test -s "$contract/Cargo.toml"
    test -s "$contract/Cargo.lock"
    test -s "$contract/README.md"
    test -s "$contract/src/lib.rs"
    test -s "$contract/src/qshell_abi_generated.rs"
    test -x ${protocol}/bin/microblossom_d3_coprocessor
    test -x ${protocol}/bin/microblossom_coprocessor
    test -s "$contract/src/bin/microblossom_d3_coprocessor.rs"
    test -s "$contract/src/bin/microblossom_coprocessor.rs"
    cmp ${../../src/qshell/protocol/src/lib.rs} "$contract/src/lib.rs"
    cmp ${../../src/qshell/protocol/src/qshell_abi_generated.rs} \
      "$contract/src/qshell_abi_generated.rs"
    cmp ${../../src/qshell/protocol/src/bin/microblossom_d3_coprocessor.rs} \
      "$contract/src/bin/microblossom_d3_coprocessor.rs"
    cmp ${../../src/qshell/protocol/src/bin/microblossom_coprocessor.rs} \
      "$contract/src/bin/microblossom_coprocessor.rs"
    cmp ${../../src/qshell/README.md} "$contract/README.md"
    touch "$out"
  '';

  scala-package-contract =
    pkgs.runCommand "microblossom-scala-package-contract"
      {
        nativeBuildInputs = [ pkgs.unzip ];
      }
      ''
        jar=${scala}/share/java/microblossom.jar
        test -s "$jar"
        unzip -l "$jar" > "$TMPDIR/jar-contents"
        grep -F 'microblossom/MicroBlossomBusGenerator' "$TMPDIR/jar-contents" >/dev/null
        if grep -E 'Blinky(Asm|Power)|vexriscv/' "$TMPDIR/jar-contents" >/dev/null; then
          echo "VexRiscv demo classes leaked into the baseline generator JAR" >&2
          exit 1
        fi
        touch "$out"
      '';

  d3-behavior-smoke =
    pkgs.runCommand "microblossom-d3-behavior-smoke"
      {
        nativeBuildInputs = [
          simRunner
          pkgs.coreutils
          pkgs.gnumake
          pkgs.jdk11
          pkgs.stdenv.cc
          verilator_5_014
        ];
      }
      ''
        fixture=${fixture}/share/microblossom/fixtures/code-capacity-repetition-d3-v1
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${scala}/share/java/microblossom.jar
        export MICROBLOSSOM_SIM_WORKDIR="$TMPDIR/work"
        export MICROBLOSSOM_JAVA_HEAP=4G
        export BUS_TYPE=Axi4
        export USE_64_BUS=1
        export CLOCK_DIVIDE_BY=2
        export NO_WAVEFORM=1
        export NO_DEBUGGER_FILES=1
        mkdir -p "$MICROBLOSSOM_SIM_WORKDIR" "$out"

        timeout 600 embedded_simulator "$fixture/graph.json" 2>&1 | \
          tee "$out/smoke.log"
        grep -F 'Test MicroBlossom' "$out/smoke.log" >/dev/null
        grep -F '9. Test Context Switching' "$out/smoke.log" >/dev/null
        verilator --version > "$out/verilator-version.txt"
        cp "$fixture/manifest.json" "$out/fixture-manifest.json"
      '';

  # The vFPGA bridge folds the 64 KiB user window onto the
  # accelerator's register map and selects the 32-bit write lane.
  a72-vfpga-bridge =
    pkgs.runCommand "microblossom-a72-vfpga-bridge"
      {
        nativeBuildInputs = [
          pkgs.gnumake
          pkgs.python3
          pkgs.stdenv.cc
          pkgs.verilator
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out"
        cd "$TMPDIR"
        verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style \
          --top-module microblossom_a72_vfpga_bridge_tb -o tb \
          ${../../src/a72/coyote/hdl/microblossom_a72_vfpga_bridge.sv} \
          ${../../src/a72/coyote/test/microblossom_a72_vfpga_bridge_tb.sv} >"$out/build.log" 2>&1
        ./obj_dir/tb | tee "$out/tb.log"
        grep -q '^A72_VFPGA_BRIDGE_TB PASS words=8$' "$out/tb.log"
      '';

  # The AArch64 decoder under qemu-user, reaching the RTL accelerator
  # simulation through 32-bit MMIO, must agree with serial MWPM.
  a72-sim-e2e =
    pkgs.runCommand "microblossom-a72-sim-e2e"
      {
        nativeBuildInputs = [
          self.packages.${system}.microblossom-a72-sim-e2e
          pkgs.coreutils
          pkgs.gnugrep
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out"
        microblossom-a72-sim-e2e --workdir "$TMPDIR/a72" --cases 200 2>&1 | tee "$out/e2e.log"
        # 200 random syndromes and 4 edge cases (none, one, a pair, all 20 vertices)
        grep -E '^A72_COMPARE cases=204 checked=204 mismatches=0$' "$out/e2e.log" >/dev/null
        grep -E '^A72_EXPECTED_MATCH ' "$out/e2e.log" >/dev/null
        grep -E '^A72_RTL_PARITY identical ' "$out/e2e.log" >/dev/null
        cp "$TMPDIR"/a72/*.log "$TMPDIR"/a72/*.txt "$TMPDIR"/a72/cases.defects "$out/"
      '';

  # Layer fusion on the d=3 circuit-level memory graph: the rounds arrive
  # one by one (load-stall emulator, modeled A72 time) and every decode
  # must still be a minimum-weight perfect matching.
  a72-layer-fusion-sim-e2e =
    pkgs.runCommand "microblossom-a72-layer-fusion-sim-e2e"
      {
        nativeBuildInputs = [
          self.packages.${system}.microblossom-a72-circuit-level-d3-layer-fusion-sim-e2e
          pkgs.coreutils
          pkgs.gnugrep
        ];
      }
      ''
        set -o pipefail
        mkdir -p "$out"
        microblossom-a72-circuit-level-d3-layer-fusion-sim-e2e --workdir "$TMPDIR/a72" --skip-contract \
          --cases 100 --error-rate 0.05 --layer-fusion 2>&1 | tee "$out/e2e.log"
        # 100 random syndromes and 4 edge cases (none, one, a pair, all 12 vertices)
        grep -E '^A72_COMPARE cases=104 checked=104 mismatches=0$' "$out/e2e.log" >/dev/null
        grep -E '^A72_EXPECTED_MATCH ' "$out/e2e.log" >/dev/null
        grep -E '^A72_LAYER_FUSION layers=3 .* modeled_time=1$' "$out/e2e.log" >/dev/null
        grep -E '^A72_LATENCY phase=last_round samples=208 ' "$out/e2e.log" >/dev/null
        grep -E '^A72_SUMMARY .* repeat_mismatches=0$' "$out/e2e.log" >/dev/null
        cp "$TMPDIR"/a72/*.log "$TMPDIR"/a72/*.txt "$TMPDIR"/a72/cases.defects "$out/"
      '';

  rtl-contract =
    pkgs.runCommand "microblossom-d3-rtl-contract"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.jq
          verilator_5_014
        ];
      }
      ''
        root=${rtl}/share/microblossom/rtl/code-capacity-repetition-d3-v1
        test -s "$root/MicroBlossomBus.v"
        test -s "$root/graph-manifest.json"
        test -s "$root/rtl-manifest.json"
        grep -E '^module MicroBlossomBus([ (]|$)' "$root/MicroBlossomBus.v" >/dev/null
        grep -E '^  input +slow_reset[, ]' "$root/MicroBlossomBus.v" >/dev/null
        test "$(grep -c 'ram_style = \"block\"' "$root/MicroBlossomBus.v")" = 2
        test "$(jq -er '.graphSha256' "$root/rtl-manifest.json")" = \
          "$(jq -er '.generated.graphSha256' "$root/graph-manifest.json")"
        test "$(sha256sum "$root/MicroBlossomBus.v" | cut -d' ' -f1)" = \
          "$(jq -er '.rtlSha256' "$root/rtl-manifest.json")"
        verilator --lint-only -Wno-fatal --top-module MicroBlossomBus \
          "$root/MicroBlossomBus.v"
        touch "$out"
      '';

  fixture-contract =
    pkgs.runCommand "microblossom-fixture-contract"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.jq
        ];
      }
      ''
        root=${fixture}/share/microblossom/fixtures/code-capacity-repetition-d3-v1
        test -s "$root/graph.json"
        test -s "$root/config.json"
        test -s "$root/manifest.json"

        test "$(jq -er '.fixture.fixtureId' "$root/manifest.json")" = \
          'code-capacity-repetition-d3-v1'
        test "$(jq -er '.fixture.code.distance' "$root/manifest.json")" = 3
        test "$(jq -er '.fixture.accelerator.busType' "$root/manifest.json")" = Axi4
        test "$(jq -er '.provenance.rustToolchain' "$root/manifest.json")" = \
          nightly-2023-11-16

        expected="$(jq -er '.fixture.expectedGraph.sha256' "$root/manifest.json")"
        recorded="$(jq -er '.generated.graphSha256' "$root/manifest.json")"
        actual="$(sha256sum "$root/graph.json" | cut -d' ' -f1)"
        test "$actual" = "$expected"
        test "$actual" = "$recorded"

        test "$(jq -er '.generated.vertexNum' "$root/manifest.json")" = \
          "$(jq -er '.fixture.expectedGraph.vertexNum' "$root/manifest.json")"
        test "$(jq -er '.generated.edgeNum' "$root/manifest.json")" = \
          "$(jq -er '.fixture.expectedGraph.edgeNum' "$root/manifest.json")"
        test "$(jq -er '.generated.virtualVertexNum' "$root/manifest.json")" = \
          "$(jq -er '.fixture.expectedGraph.virtualVertexNum' "$root/manifest.json")"
        touch "$out"
      '';

  crane-input-contract =
    pkgs.runCommand "microblossom-crane-input-contract"
      {
        nativeBuildInputs = [ pkgs.jq ];
      }
      ''
        lock=${../../flake.lock}
        crane() { jq -er --arg path "$1" '.nodes[.nodes.root.inputs.crane] | getpath($path | split("."))' "$lock"; }
        test "$(crane locked.type)" = github
        test "$(crane locked.owner)" = ipetkov
        test "$(crane locked.repo)" = crane
        test "$(crane locked.rev)" = \
          10e6e3cb966f7cfcc789fe5eee7a85f3188ce08b
        test "$(crane original.ref)" = v0.23.4
        test -n "$(crane locked.narHash)"

        test "$(jq -r '[.nodes[] | .locked.type? // empty] | any(. == "path")' "$lock")" = false
        touch "$out"
      '';

  microblossom-v80-clock-config =
    pkgs.runCommand "microblossom-v80-clock-config"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          coyoteTools.vivado
          doctor.xilinxShell
        ];
        COYOTE_NIX_XILINX_SHELL = "${doctor.xilinxShell}/bin/xilinx-shell";
        COYOTE_NIX_XILINX_VERSION = "2025.1";
        COYOTE_NIX_XILINX_SHARE_ROOT = toString xilinxShareRoot;
        __impureHostDeps = [ (toString xilinxShareRoot) ];
      }
      ''
        set -euo pipefail
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME" "$TMPDIR/run" "$out"
        vivado -mode batch -source ${../../nix/ooc/check_microblossom_v80_clock_config.tcl} \
          -notrace -tclargs \
          ${qshellAppHwSource}/src/microblossom \
          ${../../nix/ooc/microblossom_v80_clock_config_top.sv} \
          "$TMPDIR/run" 2>&1 | tee "$TMPDIR/run/vivado.log"
        grep -Fx 'MICROBLOSSOM_V80_CLOCK_CONFIG_PASS' \
          "$TMPDIR/run/configuration.txt" >/dev/null
        cp -R "$TMPDIR/run/." "$out/"
      '';

  toolchain-contract = pkgs.runCommand "microblossom-toolchain-contract" { } ''
    grep -Fx 'channel = "nightly-2023-11-16"' \
      ${../../src/cpu/blossom/rust-toolchain.toml} >/dev/null
    grep -Fx 'channel = "nightly-2023-11-16"' \
      ${../../src/cpu/blossom-nostd/rust-toolchain.toml} >/dev/null
    grep -Fx 'channel = "nightly-2023-11-16"' \
      ${../../src/cpu/embedded/rust-toolchain} >/dev/null
    grep -Fx 'channel = "nightly-2023-11-16"' \
      ${../../src/cpu/r5-service-rust/rust-toolchain.toml} >/dev/null
    grep -Fx 'targets = ["armv7r-none-eabi"]' \
      ${../../src/cpu/r5-service-rust/rust-toolchain.toml} >/dev/null
    touch "$out"
  '';
  # Every example and its images evaluate to derivations; nothing is built.
  examples-evaluate = pkgs.writeText "microblossom-examples-evaluate" (
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: example:
        "${name} ${builtins.unsafeDiscardOutputDependency example.drvPath} "
        + lib.concatStringsSep " " (
          lib.mapAttrsToList (_: image: builtins.unsafeDiscardOutputDependency image.drvPath) example.images
        )
      ) self.legacyPackages.${system}.examples
    )
  );
}

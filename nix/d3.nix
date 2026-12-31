# The d=3 golden decodes, fixture, RTL and QShell applications.
q:
let
  inherit (q)
    coyote
    coyoteNix
    coyoteTools
    craneLib
    doctor
    graphSpecs
    hostCargoArtifacts
    hostCommonArgs
    lib
    microblossomHost
    microblossomScala
    pkgs
    qshell
    qshellAbiSource
    qshellAbiSpec
    qshellLib
    rustToolchain
    self
    systems
    verilator_5_014
    xilinxShareRoot
    ;

  d3GoldenDecode = craneLib.mkCargoDerivation (
    hostCommonArgs
    // {
      pname = "microblossom-d3-golden-decode";
      cargoArtifacts = hostCargoArtifacts;
      nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnumake
        pkgs.jdk11
        pkgs.stdenv.cc
        verilator_5_014
      ];
      buildPhaseCargoCommand = lib.concatStringsSep " " [
        "cargo test --profile release --locked"
        "--test nix_d3_golden --no-run"
      ];
      doCheck = true;
      checkPhaseCargoCommand = ''
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
        export MICROBLOSSOM_SIM_WORKDIR="$TMPDIR/sim"
        export MICROBLOSSOM_JAVA_HEAP=4G
        mkdir -p "$MICROBLOSSOM_SIM_WORKDIR"

        timeout 600 cargo test --profile release --locked \
          --test nix_d3_golden -- --nocapture 2>&1 | tee "$TMPDIR/golden.log"
        grep -F 'NIX_D3_GOLDEN defects=[0] correction_edges=[2] total_weight=2' \
          "$TMPDIR/golden.log" >/dev/null
      '';
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out"
        cp "$TMPDIR/golden.log" "$out/golden.log"
        verilator --version > "$out/verilator-version.txt"
      '';
      meta = {
        description = "Golden d3 primal/AXI4-dual decode comparison";
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  simMaxGrowablePipelineLatency = craneLib.mkCargoDerivation (
    hostCommonArgs
    // {
      pname = "microblossom-sim-max-growable-pipeline-latency";
      cargoArtifacts = hostCargoArtifacts;
      nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnumake
        pkgs.jdk11
        pkgs.stdenv.cc
        verilator_5_014
      ];
      buildPhaseCargoCommand = lib.concatStringsSep " " [
        "cargo test --profile release --locked"
        "--test sim_max_growable_pipeline_latency --no-run"
      ];
      doCheck = true;
      checkPhaseCargoCommand = ''
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
        d3_fixtures=${d3Fixture}/share/microblossom/fixtures
        export MICROBLOSSOM_SIM_GRAPH=$d3_fixtures/code-capacity-repetition-d3-v1/graph.json
        export MICROBLOSSOM_SIM_WORKDIR="$TMPDIR/sim"
        export MICROBLOSSOM_JAVA_HEAP=4G
        mkdir -p "$MICROBLOSSOM_SIM_WORKDIR"

        timeout 900 cargo test --profile release --locked \
          --test sim_max_growable_pipeline_latency -- --nocapture 2>&1 | tee "$TMPDIR/latency.log"
        grep -F 'SIM_MAX_GROWABLE_PIPELINE_LATENCY_RTL identical' \
          "$TMPDIR/latency.log" >/dev/null
      '';
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out"
        cp "$TMPDIR/latency.log" "$out/latency.log"
        verilator --version > "$out/verilator-version.txt"
      '';
      meta = {
        description = "Simulator elaborates the generator RTL for max growable pipeline latency 2";
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  d3QshellGoldenDecode = craneLib.mkCargoDerivation (
    hostCommonArgs
    // {
      pname = "microblossom-d3-qshell-golden-decode";
      cargoArtifacts = hostCargoArtifacts;
      nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnumake
        pkgs.jdk11
        pkgs.stdenv.cc
        verilator_5_014
      ];
      buildPhaseCargoCommand = lib.concatStringsSep " " [
        "cargo test --profile release --locked"
        "--test nix_d3_qshell_golden --no-run"
      ];
      doCheck = true;
      checkPhaseCargoCommand = ''
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
        export MICROBLOSSOM_SIM_WORKDIR="$TMPDIR/sim"
        export MICROBLOSSOM_JAVA_HEAP=4G
        mkdir -p "$MICROBLOSSOM_SIM_WORKDIR"

        timeout 600 cargo test --profile release --locked \
          --test nix_d3_qshell_golden -- --nocapture 2>&1 | tee "$TMPDIR/golden.log"
        grep -F 'NIX_D3_QSHELL_GOLDEN defects=[0] correction_edges=[2] total_weight=2' \
          "$TMPDIR/golden.log" >/dev/null
      '';
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out"
        cp "$TMPDIR/golden.log" "$out/golden.log"
        verilator --version > "$out/verilator-version.txt"
      '';
      meta = {
        description = "Golden d3 decode through the native QShell record transport";
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  d3Fixture =
    pkgs.runCommand "microblossom-code-capacity-repetition-d3-v1"
      {
        nativeBuildInputs = [
          microblossomHost
          pkgs.coreutils
          pkgs.jq
        ];
      }
      ''
        mkdir -p "$out/share/microblossom/fixtures/code-capacity-repetition-d3-v1"
        fixture="$out/share/microblossom/fixtures/code-capacity-repetition-d3-v1"

        generate_nix_d3_fixture "$fixture/graph.json"
        cp ${./fixtures/code-capacity-repetition-d3.json} "$fixture/config.json"

        graph_sha256="$(sha256sum "$fixture/graph.json" | cut -d' ' -f1)"
        vertex_num="$(jq -er '.vertex_num' "$fixture/graph.json")"
        edge_num="$(jq -er '.weighted_edges | length' "$fixture/graph.json")"
        virtual_vertex_num="$(jq -er '.virtual_vertices | length' "$fixture/graph.json")"

        test "$graph_sha256" = "$(jq -er '.expectedGraph.sha256' "$fixture/config.json")"
        test "$vertex_num" = "$(jq -er '.expectedGraph.vertexNum' "$fixture/config.json")"
        test "$edge_num" = "$(jq -er '.expectedGraph.edgeNum' "$fixture/config.json")"
        test "$virtual_vertex_num" = \
          "$(jq -er '.expectedGraph.virtualVertexNum' "$fixture/config.json")"

        smoke_left="$(jq -er '.smoke.edge.left' "$fixture/config.json")"
        smoke_virtual="$(jq -er '.smoke.edge.virtual' "$fixture/config.json")"
        smoke_weight="$(jq -er '.smoke.edge.weight' "$fixture/config.json")"
        jq -e \
          --argjson left "$smoke_left" \
          --argjson virtual "$smoke_virtual" \
          --argjson weight "$smoke_weight" \
          '.weighted_edges | any(.l == $left and .r == $virtual and .w == $weight)' \
          "$fixture/graph.json" >/dev/null
        jq -e --argjson virtual "$smoke_virtual" \
          '.virtual_vertices | index($virtual) != null' \
          "$fixture/graph.json" >/dev/null

        jq -n \
          --slurpfile config "$fixture/config.json" \
          --arg graphSha256 "$graph_sha256" \
          --arg sourceRevision '${self.rev or "dirty"}' \
          --arg rustToolchain 'nightly-2023-11-16' \
          --argjson vertexNum "$vertex_num" \
          --argjson edgeNum "$edge_num" \
          --argjson virtualVertexNum "$virtual_vertex_num" \
          '{
            schemaVersion: 1,
            fixture: $config[0],
            generated: {
              graphFile: "graph.json",
              graphSha256: $graphSha256,
              vertexNum: $vertexNum,
              edgeNum: $edgeNum,
              virtualVertexNum: $virtualVertexNum
            },
            provenance: {
              microblossomRevision: $sourceRevision,
              rustToolchain: $rustToolchain
            }
          }' > "$fixture/manifest.json"
      '';

  d3Rtl =
    pkgs.runCommand "microblossom-code-capacity-repetition-d3-rtl-v1"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.jdk11
          pkgs.jq
        ];
      }
      ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME" "$TMPDIR/generated"
        fixture=${d3Fixture}/share/microblossom/fixtures/code-capacity-repetition-d3-v1

        java -Xmx4G \
          -cp ${microblossomScala}/share/java/microblossom.jar \
          microblossom.MicroBlossomBusGenerator \
          --graph "$fixture/graph.json" \
          --output-dir "$TMPDIR/generated" \
          --bus-type Axi4 \
          --language-hdl verilog \
          --base-address 0 \
          --broadcast-delay 0 \
          --convergecast-delay 1 \
          --context-depth 1 \
          --conflict-channels 1 \
          --clock-divide-by 2

        test -s "$TMPDIR/generated/MicroBlossomBus.v"
        mkdir -p "$out/share/microblossom/rtl/code-capacity-repetition-d3-v1"
        rtl="$out/share/microblossom/rtl/code-capacity-repetition-d3-v1"
        cp -R "$TMPDIR/generated"/. "$rtl/"
        cp "$fixture/manifest.json" "$rtl/graph-manifest.json"

        rtl_sha256="$(sha256sum "$rtl/MicroBlossomBus.v" | cut -d' ' -f1)"
        jar_sha256="$(sha256sum ${microblossomScala}/share/java/microblossom.jar | cut -d' ' -f1)"
        jq -n \
          --arg rtlSha256 "$rtl_sha256" \
          --arg generatorJarSha256 "$jar_sha256" \
          --arg graphSha256 "$(jq -er '.generated.graphSha256' "$fixture/manifest.json")" \
          '{
            schemaVersion: 1,
            fixtureId: "code-capacity-repetition-d3-v1",
            topModule: "MicroBlossomBus",
            busType: "Axi4",
            graphSha256: $graphSha256,
            rtlSha256: $rtlSha256,
            generatorJarSha256: $generatorJarSha256
          }' > "$rtl/rtl-manifest.json"
      '';

  d3QshellCore =
    pkgs.runCommand "microblossom-d3-qshell-core-v1"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.jq
        ];
      }
      ''
        src=${d3Rtl}/share/microblossom/rtl/code-capacity-repetition-d3-v1
        core="$out/share/microblossom/qshell-core/code-capacity-repetition-d3-v1"
        mkdir -p "$core"
        cp "$src/MicroBlossomBus.v" "$core/"
        cp "$src/graph-manifest.json" "$src/rtl-manifest.json" "$core/"
        cp ${../src/qshell/rtl/microblossom_qshell_frontend.sv} \
          "$core/microblossom_qshell_frontend.sv"
        cp ${../src/qshell/rtl/microblossom_qshell_core.sv} \
          "$core/microblossom_qshell_core.sv"
        cp ${../src/qshell/rtl/microblossom_qshell_clock_div2.sv} \
          "$core/microblossom_qshell_clock_div2.sv"
        cp ${../src/qshell/rtl/microblossom_qshell_envelope.sv} \
          "$core/microblossom_qshell_envelope.sv"
        cp ${../src/qshell/rtl/microblossom_qshell_application.sv} \
          "$core/microblossom_qshell_application.sv"
        cp ${qshellAbiSource}/src/abi/hdl/qshell_abi_generated.svh \
          "$core/qshell_abi_generated.svh"
        cp ${../src/qshell/rtl/microblossom_schema.svh} \
          "$core/microblossom_schema.svh"
        cp ${../src/qshell/README.md} "$core/protocol.md"

        sha() { sha256sum "$1" | cut -d' ' -f1; }
        timing_xdc=${../src/qshell/app/src/microblossom/microblossom_qshell_timing.xdc}
        jq -n \
          --arg graphSha256 "$(jq -er '.graphSha256' "$src/rtl-manifest.json")" \
          --arg acceleratorRtlSha256 "$(sha "$core/MicroBlossomBus.v")" \
          --arg frontendSha256 "$(sha "$core/microblossom_qshell_frontend.sv")" \
          --arg coreSha256 "$(sha "$core/microblossom_qshell_core.sv")" \
          --arg clockDividerSha256 "$(sha "$core/microblossom_qshell_clock_div2.sv")" \
          --arg timingConstraintsSha256 "$(sha "$timing_xdc")" \
          --arg envelopeSha256 "$(sha "$core/microblossom_qshell_envelope.sv")" \
          --arg applicationSha256 "$(sha "$core/microblossom_qshell_application.sv")" \
          --arg qshellAbiSha256 "$(sha "$core/qshell_abi_generated.svh")" \
          --arg microblossomSchemaSha256 "$(sha "$core/microblossom_schema.svh")" \
          --arg qshellRevision '${qshell.rev}' \
          '{
            schemaVersion: 1,
            fixtureId: "code-capacity-repetition-d3-v1",
            topModule: "microblossom_qshell_application",
            protocol: "MBQ1",
            protocolVersion: 1,
            streamDataBits: 512,
            internalRecordBytes: 64,
            axiDataBits: 64,
            axiAddressBits: 23,
            timeoutCyclesDefault: 1024,
            acceleratorClockDivideBy: 2,
            acceleratorClockInput: "slow_clk",
            acceleratorResetStrategy: "independent-fast-slow",
            acceleratorCdcPayloadMemory: "dual-clock-block-ram",
            applicationClockInputMHz: {
              u280: 250,
              v80: 333
            },
            applicationClockStrategy: "BUFGCE_DIV/2",
            outerQshellEnvelope: "QShell ABI 2",
            outerQshellRequestBeats: 2,
            outerQshellResponseBeats: 2,
            qshellRevision: $qshellRevision,
            graphSha256: $graphSha256,
            acceleratorRtlSha256: $acceleratorRtlSha256,
            frontendSha256: $frontendSha256,
            coreSha256: $coreSha256,
            clockDividerSha256: $clockDividerSha256,
            timingConstraintsSha256: $timingConstraintsSha256,
            envelopeSha256: $envelopeSha256,
            applicationSha256: $applicationSha256,
            qshellAbiSha256: $qshellAbiSha256,
            microblossomSchemaSha256: $microblossomSchemaSha256
          }' > "$core/core-manifest.json"
      '';

  d3QshellAppHwSource = pkgs.runCommand "microblossom-d3-qshell-app-hw-source-v1" { } ''
    cp -R ${../src/qshell/app}/. "$out"
    chmod -R u+w "$out"
    app="$out/src/microblossom"
    hdl="$app/hdl"
    core=${d3QshellCore}/share/microblossom/qshell-core/code-capacity-repetition-d3-v1
    ${pkgs.python3}/bin/python ${../src/qshell/render_host_wrapper.py} \
      "$app/vfpga_top.svh" "$core/core-manifest.json" \
      ${
        (lib.findFirst (spec: spec.id == "code-capacity-repetition-d3") null graphSpecs).graphSha256
      } "$app/vfpga_top.svh"
    mkdir -p "$hdl"
    cp "$core/MicroBlossomBus.v" "$hdl/"
    cp "$core/microblossom_qshell_frontend.sv" "$hdl/"
    cp "$core/microblossom_qshell_core.sv" "$hdl/"
    cp "$core/microblossom_qshell_clock_div2.sv" "$hdl/"
    cp "$core/microblossom_qshell_envelope.sv" "$hdl/"
    cp "$core/microblossom_qshell_application.sv" "$hdl/"
    cp "$core/qshell_abi_generated.svh" "$hdl/"
    cp "$core/microblossom_schema.svh" "$hdl/"
    cp "$core/core-manifest.json" "$out/"
  '';

  d3QshellSimulationHwSource =
    let
      name = "microblossom-d3-qshell-simulation-hw-source-v1";
    in
    pkgs.runCommand name { } ''
      cp -R ${qshellLib.qshellShellHwSource}/. "$out"
      chmod -R u+w "$out"
      rm -rf "$out/src/app/service"
      mkdir -p "$out/src/app/microblossom"
      cp -R ${d3QshellAppHwSource}/src/microblossom/. \
        "$out/src/app/microblossom/"
      vfpga="$out/src/app/microblossom/vfpga_top.svh"
      mv "$vfpga" "$vfpga.body"
      printf '`define MICROBLOSSOM_SIM_CLOCK_DIVIDER\n' > "$vfpga"
      for source in \
        MicroBlossomBus.v \
        microblossom_qshell_frontend.sv \
        microblossom_qshell_core.sv \
        microblossom_qshell_clock_div2.sv \
        microblossom_qshell_envelope.sv \
        microblossom_qshell_application.sv; do
        printf '`include "hdl/%s"\n' "$source" >> "$vfpga"
      done
      cat "$vfpga.body" >> "$vfpga"
      rm "$vfpga.body"
      cp ${d3QshellAppHwSource}/core-manifest.json "$out/"
    '';

  d3QshellSimulationPackages = coyoteNix.lib.mkCoyoteBoardPackages {
    inherit pkgs xilinxShareRoot;
    tools = coyoteTools;
    coyoteRoot = coyote;
    xilinxShell = doctor.xilinxShell;
    hwSource = d3QshellSimulationHwSource;
    pnamePrefix = "microblossom-d3-qshell-simulation";
    projectName = "qshell-fpga";
    version = "0.1.0";
    boards = lib.mapAttrs (
      board: cfg:
      cfg
      // {
        simPname = "microblossom-d3-qshell-${board}-sim";
        simCmakeFlags = [
          "-DBUILD_APP:STRING=0"
          "-DBUILD_STATIC:STRING=0"
          "-DBUILD_SHELL:STRING=1"
          "-DEN_PR:STRING=1"
          "-DEN_SHELL_PBLOCK:STRING=${if board == "u280" then "1" else "0"}"
          "-DSIM_EXTERNAL_DYNAMIC_SERVICE:STRING=1"
          "-DQSHELL_APPLICATION_SOURCE_DIRS:STRING=src/app/microblossom"
        ];
      }
    ) qshellLib.boards;
  };

  mkD3QshellApp =
    board:
    qshellLib.mkQshellAppPackage {
      pname = "microblossom-d3-qshell-${board}-app";
      hwSource = d3QshellAppHwSource;
      inherit board;
      provenance = {
        application = "microblossom-d3-host-baseline";
        graphSha256 = "4b078d3b6c6db24ea9726414569a97b3899be4e532be1c0ebd84b5fa875316c5";
        qshellRecordAbi = qshellAbiSpec.version;
        mbqProtocol = 1;
        acceleratorClockDivideBy = 2;
      };
    };

  d3QshellApps = {
    u280 = mkD3QshellApp "u280";
    v80 = mkD3QshellApp "v80";
  };
in
{
  inherit
    d3GoldenDecode
    simMaxGrowablePipelineLatency
    d3QshellGoldenDecode
    d3Fixture
    d3Rtl
    d3QshellCore
    d3QshellAppHwSource
    d3QshellSimulationHwSource
    d3QshellSimulationPackages
    mkD3QshellApp
    d3QshellApps
    ;
}

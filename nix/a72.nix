# The A72 decoder and the A72-controlled accelerators (Coyote V80 A72 example).
q:
let
  inherit (q)
    a72Target
    crane
    craneLib
    d3Fixture
    fenix
    graphMatrix
    hostCargoArtifacts
    hostCommonArgs
    inputs
    lib
    microblossomScala
    pkgs
    rustManifestSha256
    system
    systems
    verilator_5_014
    ;

  a72CrossPkgs = pkgs.pkgsCross.aarch64-multiplatform;

  a72Nightly = {
    channel = "nightly";
    date = "2023-11-16";
    sha256 = rustManifestSha256;
  };

  a72RustToolchain =
    let
      fenixPkgs = fenix.packages.${system};
      host = fenixPkgs.toolchainOf a72Nightly;
    in
    fenixPkgs.combine [
      host.cargo
      host.rustc
      host.rust-std
      (fenixPkgs.targets.${a72Target}.toolchainOf a72Nightly).rust-std
    ];

  a72CraneLib = (crane.mkLib pkgs).overrideToolchain a72RustToolchain;

  a72Source = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../src/cpu/a72
      ../src/cpu/blossom-nostd
      ../src/cpu/embedded
    ];
  };

  # `supportOffloading` only selects what the compiled-in embedded
  # contract test expects of the accelerator; `decode` follows the
  # hardware flags at run time.
  mkMicroblossomA72 =
    {
      supportOffloading,
    }:
    a72CraneLib.buildPackage (
      {
        pname = "microblossom-a72";
        version = "0.1.0";
        src = a72Source;
        cargoLock = ../src/cpu/a72/Cargo.lock;
        postUnpack = ''
          sourceRoot="$sourceRoot/src/cpu/a72"
        '';
        strictDeps = true;
        # path dependencies carry build scripts; build in one derivation
        cargoArtifacts = null;
        doCheck = false;
        depsBuildBuild = [ pkgs.stdenv.cc ];
        nativeBuildInputs = [ a72CrossPkgs.stdenv.cc ];
        CARGO_BUILD_TARGET = a72Target;
        CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "${a72CrossPkgs.stdenv.cc.targetPrefix}cc";
        CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS = lib.concatStringsSep " " [
          "-C target-feature=+crt-static"
          "-L native=${a72CrossPkgs.glibc.static}/lib"
        ];
        HOST_CC = "cc";
        MICROBLOSSOM_SKIP_CBINDGEN = "1";
        # `contract` runs the embedded accelerator test main for the
        # canonical d3 graph (edge 1-2 with weight 2).
        EMBEDDED_BLOSSOM_MAIN = "test_micro_blossom";
        EDGE_0_LEFT = "1";
        EDGE_0_VIRTUAL = "2";
        EDGE_0_WEIGHT = "2";
        meta = {
          description = lib.concatStrings [
            "MicroBlossom primal decoder for Linux"
            " on the Versal Cortex-A72 (32-bit MMIO)"
          ];
          license = lib.licenses.mit;
          platforms = systems;
          mainProgram = "microblossom-a72";
        };
      }
      // lib.optionalAttrs supportOffloading { SUPPORT_OFFLOADING = "1"; }
    );

  microblossomA72SimTools = craneLib.buildPackage (
    hostCommonArgs
    // {
      pname = "microblossom-a72-sim-tools";
      cargoArtifacts = hostCargoArtifacts;
      cargoExtraArgs = lib.concatStringsSep " " [
        "--locked"
        "--bin microblossom_a72_mmio_bridge"
        "--bin microblossom_a72_reference"
        "--bin microblossom_graph_from_initializer"
        "--bin microblossom_qshell_bench_decode"
      ];
      doCheck = false;
      meta = {
        description = lib.concatStrings [
          "32-bit MMIO simulation bridge and MWPM reference checker"
          " for the A72 decoder"
        ];
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  # The accelerator an A72-driven Coyote vFPGA carries. This one
  # configuration feeds the RTL generator for the vFPGA build and the
  # Verilator simulation behind the A72 end-to-end check, so both run
  # the same accelerator. The A72 reaches the vFPGA through Coyote's
  # 64 KiB user control window with aligned 32-bit accesses, hence the
  # 32-bit AXI4-Lite register map and the readout block aliased at
  # 0x8000 by the vFPGA bridge.
  a72Accelerator = rec {
    graphId = "code-capacity-planar-d5";
    graph = lib.concatStrings [
      "${graphMatrix.${graphId}.fixture}"
      "/share/microblossom/fixtures/${graphId}-v1/graph.json"
    ];
    busType = "AxiLite4Bus32";
    clockDivideBy = 2;
    broadcastDelay = 0;
    convergecastDelay = 1;
    maxGrowablePipelineLatency = 0;
    contextDepth = 1;
    conflictChannels = 1;
    window = "coyote-user-64k";
    windowBytes = "0x10000";
    readoutBase = "0x8000";
    # Every real vertex of the d5 graph as a defect: 20 of the 30
    # vertices, below the primal module's limit of half the
    # accelerator's node space (2^6 / 2 with 6 vertex bits).
    maxDefects = 20;
    # Pre-matching in hardware (MicroBlossom's offloading): the
    # accelerator matches isolated defect pairs and defect-boundary
    # pairs itself and never reports them, so fewer obstacles cross the
    # bus. The A72 decoder completes those pairs from the graph.
    supportOffloading = true;
    # Pipeline registers (`--inject-registers`). null selects upstream
    # MicroBlossom's choice for the offloading setting: with offloading
    # the execute/update/offload/convergecast chain is too long for one
    # accelerator cycle (lattice-surgery, 125 MHz: 26 LUT levels,
    # -1.7 ns), so offloading builds register "execute" and "update" as
    # upstream's offloading configurations do; without offloading none.
    injectRegisters = null;
    # simulation settings that select the same accelerator
    # (offloading is added from `supportOffloading`)
    simEnv = {
      BUS_TYPE = "AxiLite4";
      USE_32_BUS = "1";
      CLOCK_DIVIDE_BY = toString clockDivideBy;
      BROADCAST_DELAY = toString broadcastDelay;
      CONVERGECAST_DELAY = toString convergecastDelay;
      CONTEXT_DEPTH = toString contextDepth;
      CONFLICT_CHANNELS = toString conflictChannels;
    };
  };

  mkA72Accelerator =
    prefix: requested:
    let
      a72Accelerator = requested // {
        injectRegisters =
          if requested.injectRegisters or null != null then
            requested.injectRegisters
          else if requested.supportOffloading then
            [
              "execute"
              "update"
            ]
          else
            [ ];
      };
      decoder = mkMicroblossomA72 { inherit (a72Accelerator) supportOffloading; };
      pipelineLatency = toString a72Accelerator.maxGrowablePipelineLatency;
      layerFusionFlag = lib.optionalString (a72Accelerator.supportLayerFusion or false
      ) "--support-layer-fusion";
      manifestExtension = lib.concatStrings [
        "$config + {topModule: \"MicroBlossomBus\","
        " graphSha256: $graphSha256, rtlSha256: $rtlSha256}"
      ];
      clockDivider = ../src/qshell/rtl/microblossom_qshell_clock_div2.sv;
      modelTime = a72Accelerator.modelTime;
      d3ContractGraph = lib.concatStrings [
        "${d3Fixture}/share/microblossom/fixtures"
        "/code-capacity-repetition-d3-v1/graph.json"
      ];
      simEnv =
        a72Accelerator.simEnv
        // (
          if a72Accelerator.supportOffloading then
            {
              SUPPORT_OFFLOADING = "1";
            }
          else
            {
              NO_OFFLOADING = "1";
            }
        )
        // lib.optionalAttrs (a72Accelerator.injectRegisters != [ ]) {
          INJECT_REGISTERS = lib.concatStringsSep "," a72Accelerator.injectRegisters;
        };
      microblossomA72AcceleratorRtl =
        pkgs.runCommand "${prefix}-accelerator-rtl"
          {
            nativeBuildInputs = [
              pkgs.coreutils
              pkgs.jdk11
              pkgs.jq
            ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME" "$TMPDIR/generated" "$out"
            java -Xmx8G \
              -cp ${microblossomScala}/share/java/microblossom.jar \
              microblossom.MicroBlossomBusGenerator \
              --graph ${a72Accelerator.graph} \
              --output-dir "$TMPDIR/generated" \
              --bus-type ${a72Accelerator.busType} \
              --language-hdl verilog \
              --base-address 0 \
              --broadcast-delay ${toString a72Accelerator.broadcastDelay} \
              --convergecast-delay ${toString a72Accelerator.convergecastDelay} \
              --max-growable-pipeline-latency ${pipelineLatency} \
              --context-depth ${toString a72Accelerator.contextDepth} \
              --conflict-channels ${toString a72Accelerator.conflictChannels} \
              --clock-divide-by ${toString a72Accelerator.clockDivideBy} \
              ${lib.optionalString a72Accelerator.supportOffloading "--support-offloading"} \
              ${
                lib.optionalString (
                  a72Accelerator.injectRegisters != [ ]
                ) "--inject-registers ${lib.escapeShellArgs a72Accelerator.injectRegisters}"
              } \
              ${layerFusionFlag} \
              ${lib.optionalString (a72Accelerator.supportLoadStallEmulator or false
              ) "--support-load-stall-emulator"}
            test -s "$TMPDIR/generated/MicroBlossomBus.v"
            cp -R "$TMPDIR/generated"/. "$out/"
            cp ${a72Accelerator.graph} "$out/graph.json"
            jq -n \
              --arg graphId ${a72Accelerator.graphId} \
              --arg graphSha256 "$(sha256sum ${a72Accelerator.graph} | cut -d' ' -f1)" \
              --arg rtlSha256 "$(sha256sum "$out/MicroBlossomBus.v" | cut -d' ' -f1)" \
              --argjson config '${
                builtins.toJSON (
                  removeAttrs a72Accelerator (
                    [
                      "graph"
                      "simEnv"
                      "modelTime"
                    ]
                    # configurations without pipeline registers keep their manifest
                    ++ lib.optional (a72Accelerator.injectRegisters == [ ]) "injectRegisters"
                  )
                )
              }' \
              '${manifestExtension}' \
              > "$out/accelerator-manifest.json"
          '';

      # vFPGA body for a Coyote V80 shell with the A72: the accelerator
      # RTL behind the folded 64 KiB user window (src/a72/coyote).
      microblossomA72VfpgaSource = pkgs.runCommand "${prefix}-vfpga-source" { } ''
        cp -R ${../src/a72/coyote}/. "$out"
        chmod -R u+w "$out"
        cp ${microblossomA72AcceleratorRtl}/MicroBlossomBus.v "$out/hdl/"
        cp ${clockDivider} "$out/hdl/microblossom_qshell_clock_div2.sv"
        cp ${microblossomA72AcceleratorRtl}/accelerator-manifest.json "$out/"
      '';

      microblossomA72SimE2e = pkgs.writeShellApplication {
        name = "${prefix}-sim-e2e";
        runtimeInputs = [
          microblossomA72SimTools
          pkgs.coreutils
          pkgs.file
          pkgs.gnugrep
          pkgs.gnumake
          pkgs.gnused
          pkgs.diffutils
          pkgs.findutils
          pkgs.jdk11
          pkgs.qemu-user
          pkgs.stdenv.cc
          verilator_5_014
        ];
        text = ''
          export JAVA=${pkgs.jdk11}/bin/java
          export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
          export MICROBLOSSOM_A72_BIN="''${MICROBLOSSOM_A72_BIN:-${decoder}/bin/microblossom-a72}"
          export MICROBLOSSOM_A72_RUNNER="''${MICROBLOSSOM_A72_RUNNER-qemu-aarch64}"
          export MICROBLOSSOM_A72_CONTRACT_GRAPH=${d3ContractGraph}
          export MICROBLOSSOM_A72_DECODE_GRAPH=${a72Accelerator.graph}
          export MICROBLOSSOM_A72_WINDOW=${a72Accelerator.window}
          export MICROBLOSSOM_A72_WINDOW_BYTES=${a72Accelerator.windowBytes}
          export MICROBLOSSOM_A72_READOUT_BASE=${a72Accelerator.readoutBase}
          export MICROBLOSSOM_A72_MAX_DEFECTS=${toString a72Accelerator.maxDefects}
          export MICROBLOSSOM_A72_APP_RTL=${microblossomA72AcceleratorRtl}/MicroBlossomBus.v
        ''
        + lib.optionalString (a72Accelerator ? modelTime) ''
          export MICROBLOSSOM_A72_MODEL_TIME="''${MICROBLOSSOM_A72_MODEL_TIME-${modelTime}}"
        ''
        + "unset SUPPORT_OFFLOADING NO_OFFLOADING INJECT_REGISTERS\n"
        + lib.concatStrings (lib.mapAttrsToList (name: value: "export ${name}=${value}\n") simEnv)
        + builtins.readFile ./a72-sim-e2e.sh;
      };

      # the vFPGA built into Coyote's V80 A72 static and shell
      # (coyote-nix v80Apu.mkApplication): { hw, bootImage, software }.
      # `suffix` names a variant, `cmakeSettings` are further Coyote
      # CMake variables of its build.
      mkCoyoteApplication =
        {
          suffix ? "",
          cmakeSettings ? { },
        }:
        let
          v80Apu = inputs.coyote-nix.legacyPackages.${system}.v80Apu or { };
        in
        if v80Apu ? mkApplication then
          v80Apu.mkApplication (
            {
              name = builtins.replaceStrings [ "-" ] [ "_" ] (prefix + suffix);
              vfpgaSource = microblossomA72VfpgaSource;
            }
            // lib.optionalAttrs (cmakeSettings != { }) { inherit cmakeSettings; }
          )
        else
          throw "microblossom: the coyote-nix input has no v80Apu.mkApplication (A72 support)";
    in
    {
      inherit decoder;
      config = a72Accelerator;
      rtl = microblossomA72AcceleratorRtl;
      vfpgaSource = microblossomA72VfpgaSource;
      simE2e = microblossomA72SimE2e;
      inherit mkCoyoteApplication;
      coyoteApplication = mkCoyoteApplication { };
      # The same with Coyote's direct A72 control window: the A72
      # reaches the vFPGA's registers at 0x4_1012_0000 over one clock
      # crossing instead of the shell's control interconnect; the shell
      # window at 0x4_0012_0000 stays.
      coyoteApplicationDirectControl = mkCoyoteApplication {
        suffix = "-direct-control";
        cmakeSettings = directControlSettings;
      };
    };

  # Coyote settings of the direct A72 control window
  directControlSettings = {
    EN_APU_DIRECT_CTRL = 1;
    APU_DIRECT_CTRL_STAGES = 1;
  };

  # An accelerator whose configuration can be overridden, e.g.
  # `.override { supportOffloading = false; }`.
  mkOverridableA72Accelerator =
    prefix: config:
    let
      make = overrides: mkA72Accelerator prefix (config // overrides);
    in
    lib.makeOverridable make { };
  # The accelerator "microblossom-a72-<name>" of `config`.
  variant = name: mkOverridableA72Accelerator "microblossom-a72-${name}";

  a72Default = mkOverridableA72Accelerator "microblossom-a72" a72Accelerator;

  microblossomA72 = a72Default.decoder;

  microblossomA72AcceleratorRtl = a72Default.rtl;

  microblossomA72VfpgaSource = a72Default.vfpgaSource;

  microblossomA72SimE2e = a72Default.simE2e;

  # The same accelerator configuration for the decoding graph of a
  # distance-3 Z-Z lattice-surgery program (two rotated patches: 3
  # memory, 3 merged, 3 memory rounds; SI1000 noise at p = 0.001;
  # 152 detectors, one virtual vertex per boundary edge, even weights
  # up to 14), decoded as one window.
  a72LatticeSurgeryConfig = a72Accelerator // {
    graphId = "lattice-surgery-zz-d3-si1000-p0.001";
    graph = ./fixtures/lattice-surgery-zz-d3-si1000-p0.001.json;
    # the largest syndromes of the shipped sets stay far below the
    # primal module's limit of 2^10 / 2 nodes
    maxDefects = 152;
  };

  a72LatticeSurgery = variant "lattice-surgery" a72LatticeSurgeryConfig;

  # MicroBlossom's layer fusion on an A72 accelerator: the vertices of
  # every measurement round stay virtual until the decoder loads the
  # round (LoadDefectsExternal), and the load-stall emulator releases
  # round k only at arrival + k * interval, so the decoder solves the
  # rounds received so far while later ones are still being measured.
  # The simulation models the A72's time with the per-access costs
  # fitted to rose run r02 (ns per read, ns per posted write, ns per
  # accelerator cycle), so the accelerator's timer measures modeled time.
  withLayerFusion =
    config:
    config
    // {
      supportLayerFusion = true;
      supportLoadStallEmulator = true;
      modelTime = "362.0,153.3,4";
      simEnv = config.simEnv // {
        SUPPORT_LAYER_FUSION = "1";
        SUPPORT_LOAD_STALL_EMULATOR = "1";
      };
    };

  a72LatticeSurgeryLayerFusion = variant "lattice-surgery-layer-fusion" (
    withLayerFusion a72LatticeSurgeryConfig
  );

  # d=3 circuit-level memory (3 rounds), the smallest graph with rounds
  a72CircuitD3Config = a72Accelerator // {
    graphId = "circuit-level-d3";
    graph = "${
      graphMatrix."circuit-level-d3".fixture
    }/share/microblossom/fixtures/circuit-level-d3-v1/graph.json";
    # every real vertex (12 of 19)
    maxDefects = 12;
  };

  a72CircuitD3LayerFusion = variant "circuit-level-d3-layer-fusion" (
    withLayerFusion a72CircuitD3Config
  );

  # d=9 circuit-level memory (433 vertices, 1737 edges, 73 virtual; the R5
  # co-processor's graph, here as a file so the image does not depend on the
  # graph fixture's derivation) with offloading and layer fusion. Two
  # register stages in the max-growable convergecast and registered
  # execute/update keep the accelerator clock closed for 1737 edges.
  # maxDefects is every real vertex (360).
  a72CircuitD9LayerFusion =
    let
      config = withLayerFusion (
        a72Accelerator
        // {
          graphId = "circuit-level-d9";
          graph = ./fixtures/circuit-level-d9.json;
          supportOffloading = true;
          maxGrowablePipelineLatency = 2;
          injectRegisters = [
            "execute2"
            "update"
          ];
          maxDefects = 360;
          simEnv = a72Accelerator.simEnv // {
            MAX_GROWABLE_PIPELINE_LATENCY = "2";
          };
        }
      );
    in
    variant "circuit-level-d9-layer-fusion" config;

  # A register between the looper's instruction (the loop-back grow
  # computed from the convergecast maximum growth) and the dual
  # module's control fanout (generator option --broadcast-delay 1).
  # It takes that path out of one slow-clock cycle at the cost of one
  # more cycle per instruction round trip.
  withRegisteredBroadcast =
    config:
    config
    // {
      broadcastDelay = 1;
      simEnv = config.simEnv // {
        BROADCAST_DELAY = "1";
      };
    };

  a72LatticeSurgeryLayerFusionRegisteredBroadcast =
    let
      config = withRegisteredBroadcast (withLayerFusion a72LatticeSurgeryConfig);
    in
    variant "lattice-surgery-layer-fusion-registered-broadcast" config;

  a72CircuitD3LayerFusionRegisteredBroadcast =
    let
      config = withRegisteredBroadcast (withLayerFusion a72CircuitD3Config);
    in
    variant "circuit-level-d3-layer-fusion-registered-broadcast" config;

  # Two register stages inside the max-growable convergecast tree
  # (generator option --max-growable-pipeline-latency 2; one stage
  # holds at most 256 candidates and the lattice-surgery graph has
  # 900). They split the path from the control fanout through the
  # vertices and edges into the selected maximum growth, at the cost
  # of two more cycles per instruction round trip.
  withPipelinedMaxGrowable =
    config:
    config
    // {
      maxGrowablePipelineLatency = 2;
      simEnv = config.simEnv // {
        MAX_GROWABLE_PIPELINE_LATENCY = "2";
      };
    };

  a72LatticeSurgeryLayerFusionPipelinedMaxGrowable =
    let
      config = withPipelinedMaxGrowable (withLayerFusion a72LatticeSurgeryConfig);
    in
    variant "lattice-surgery-layer-fusion-pipelined-max-growable" config;

  a72CircuitD3LayerFusionPipelinedMaxGrowable =
    let
      config = withPipelinedMaxGrowable (withLayerFusion a72CircuitD3Config);
    in
    variant "circuit-level-d3-layer-fusion-pipelined-max-growable" config;

  # both registers of the instruction loop
  a72LatticeSurgeryLayerFusionPipelinedLoop =
    let
      config = withRegisteredBroadcast (
        withPipelinedMaxGrowable (withLayerFusion a72LatticeSurgeryConfig)
      );
    in
    variant "lattice-surgery-layer-fusion-pipelined-loop" config;

  a72CircuitD3LayerFusionPipelinedLoop = variant "circuit-level-d3-layer-fusion-pipelined-loop" (
    withRegisteredBroadcast (withPipelinedMaxGrowable (withLayerFusion a72CircuitD3Config))
  );
in
{
  inherit
    a72CrossPkgs
    a72Nightly
    a72RustToolchain
    a72CraneLib
    a72Source
    mkMicroblossomA72
    microblossomA72SimTools
    a72Accelerator
    mkA72Accelerator
    directControlSettings
    mkOverridableA72Accelerator
    a72Default
    microblossomA72
    microblossomA72AcceleratorRtl
    microblossomA72VfpgaSource
    microblossomA72SimE2e
    a72LatticeSurgeryConfig
    a72LatticeSurgery
    withLayerFusion
    a72LatticeSurgeryLayerFusion
    a72CircuitD3Config
    a72CircuitD3LayerFusion
    a72CircuitD9LayerFusion
    withRegisteredBroadcast
    a72LatticeSurgeryLayerFusionRegisteredBroadcast
    a72CircuitD3LayerFusionRegisteredBroadcast
    withPipelinedMaxGrowable
    a72LatticeSurgeryLayerFusionPipelinedMaxGrowable
    a72CircuitD3LayerFusionPipelinedMaxGrowable
    a72LatticeSurgeryLayerFusionPipelinedLoop
    a72CircuitD3LayerFusionPipelinedLoop
    ;
}

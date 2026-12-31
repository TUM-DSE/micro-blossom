# Decoding graphs: fixtures, RTL, QShell cores and applications per graph.
q:
let
  inherit (q)
    lib
    microblossomGraphTools
    microblossomHost
    microblossomScala
    pkgs
    qshell
    qshellAbiSource
    qshellAbiSpec
    qshellLib
    rustToolchain
    self
    ;

  graphSpecs = import ./microblossom-graph-specs.nix;

  # Accelerator generator options beyond the graph's own timing. The
  # default is the plain accelerator; variants add offloading
  # (pre-matching) and optional extra pipeline registers.
  defaultGraphAccelerator = {
    id = null;
    supportOffloading = false;
    offloaderNum = 0;
    extraInjectRegisters = [ ];
  };

  graphVariantId =
    spec: accelerator: if accelerator.id == null then spec.id else "${spec.id}-${accelerator.id}";

  graphTiming = spec: graphTimingFor spec defaultGraphAccelerator;

  graphTimingFor =
    spec: accelerator:
    let
      # Graphs of the d9 size take its pipelined accelerator settings.
      isCircuitD9 = lib.elem spec.id [
        "circuit-level-d9"
        "stim-window-d5"
        "stim-whole-d5"
      ];
      injectedRegisters =
        accelerator.extraInjectRegisters
        ++ lib.optionals isCircuitD9 [
          "execute2"
          "update"
        ];
      distributedControlMaxFanout = 32;
      distributedControlConsumerCount = spec.vertexNum + spec.edgeNum + accelerator.offloaderNum;
      distributedControlLatency =
        let
          depth =
            consumerCount:
            if consumerCount <= distributedControlMaxFanout then
              0
            else
              1 + depth (builtins.div (consumerCount + fanout - 1) fanout);
          fanout = distributedControlMaxFanout;
        in
        depth distributedControlConsumerCount;
      broadcastDelay = 0;
      broadcastLatency = broadcastDelay + distributedControlLatency;
      maxGrowablePipelineLatency = if isCircuitD9 then 2 else 0;
      executeLatency = builtins.length injectedRegisters;
      convergecastDelay = 1;
    in
    {
      inherit
        broadcastDelay
        broadcastLatency
        convergecastDelay
        distributedControlConsumerCount
        distributedControlLatency
        distributedControlMaxFanout
        executeLatency
        injectedRegisters
        maxGrowablePipelineLatency
        ;
      readLatency = lib.foldl' builtins.add 0 [
        broadcastLatency
        executeLatency
        maxGrowablePipelineLatency
        convergecastDelay
      ];
      initiationInterval = 1;
      executionCutPayload = lib.optionals isCircuitD9 [
        "state"
        "compactCommand"
        "valid"
        "context"
        "stall"
        "propagation"
      ];
      maxGrowablePipelineFanIn = if isCircuitD9 then 16 else null;
    }
    // lib.optionalAttrs accelerator.supportOffloading {
      supportOffloading = true;
      inherit (accelerator) offloaderNum;
    };

  mkGraphFixture =
    spec:
    pkgs.runCommand "microblossom-${spec.id}-graph-v1"
      {
        nativeBuildInputs = [
          (if spec ? initializer then microblossomGraphTools else microblossomHost)
          pkgs.coreutils
          pkgs.jq
        ];
      }
      ''
        fixture="$out/share/microblossom/fixtures/${spec.id}-v1"
        mkdir -p "$fixture"
        ${
          if spec ? initializer then
            ''
              microblossom_graph_from_initializer ${spec.initializer} "$fixture/graph.json"
              cp ${spec.windowTable} "$fixture/window-table.json"
            ''
          else
            ''
              generate_nix_fixture \
                "$fixture/graph.json" \
                ${spec.generatorVariant} \
                ${toString spec.distance}
            ''
        }
        graph_sha256="$(sha256sum "$fixture/graph.json" | cut -d' ' -f1)"
        vertex_num="$(jq -er '.vertex_num' "$fixture/graph.json")"
        edge_num="$(jq -er '.weighted_edges | length' "$fixture/graph.json")"
        virtual_vertex_num="$(jq -er '.virtual_vertices | length' "$fixture/graph.json")"
        test "$graph_sha256" = ${spec.graphSha256}
        test "$vertex_num" = ${toString spec.vertexNum}
        test "$edge_num" = ${toString spec.edgeNum}
        test "$virtual_vertex_num" = ${toString spec.virtualVertexNum}

        jq -n \
          --arg fixtureId '${spec.id}-v1' \
          --arg family ${spec.generatorVariant} \
          --argjson distance ${toString spec.distance} \
          --argjson physicalErrorRate ${toString spec.physicalErrorRate} \
          --argjson maxHalfWeight ${toString spec.maxHalfWeight} \
          --argjson measurementRounds '${builtins.toJSON spec.measurementRounds}' \
          --arg graphSha256 "$graph_sha256" \
          --arg sourceRevision '${self.rev or "dirty"}' \
          --argjson vertexNum "$vertex_num" \
          --argjson edgeNum "$edge_num" \
          --argjson virtualVertexNum "$virtual_vertex_num" \
          '{
            schemaVersion: 1,
            fixture: {
              id: $fixtureId,
              family: $family,
              distance: $distance,
              physicalErrorRate: $physicalErrorRate,
              maxHalfWeight: $maxHalfWeight,
              measurementRounds: $measurementRounds
            },
            generated: {
              graphFile: "graph.json",
              graphSha256: $graphSha256,
              vertexNum: $vertexNum,
              edgeNum: $edgeNum,
              virtualVertexNum: $virtualVertexNum
            },
            provenance: {
              microblossomRevision: $sourceRevision,
              rustToolchain: "nightly-2023-11-16"
            }
          }' > "$fixture/manifest.json"
      '';

  mkGraphRtl = spec: mkGraphRtlFor spec defaultGraphAccelerator;

  mkGraphRtlFor =
    spec: accelerator: fixture:
    let
      timing = graphTimingFor spec accelerator;
      offloaderNum = toString accelerator.offloaderNum;
      generatorJar = "${microblossomScala}/share/java/microblossom.jar";
      variantExtension = lib.optionalString (accelerator.id != null) (
        " + {acceleratorVariant: \"${accelerator.id}\"}"
      );
    in
    pkgs.runCommand "microblossom-${graphVariantId spec accelerator}-rtl-v1"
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
        fixture=${fixture}/share/microblossom/fixtures/${spec.id}-v1

        java -Xmx16G \
          -cp ${microblossomScala}/share/java/microblossom.jar \
          microblossom.MicroBlossomBusGenerator \
          --graph "$fixture/graph.json" \
          --output-dir "$TMPDIR/generated" \
          --bus-type Axi4 \
          --language-hdl verilog \
          --base-address 0 \
          --broadcast-delay ${toString timing.broadcastDelay} \
          --convergecast-delay ${toString timing.convergecastDelay} \
          --max-growable-pipeline-latency ${toString timing.maxGrowablePipelineLatency} \
          --context-depth 1 \
          --conflict-channels 1 \
          --clock-divide-by 2 \
          ${lib.optionalString accelerator.supportOffloading "--support-offloading"} \
          ${lib.optionalString (
            timing.injectedRegisters != [ ]
          ) "--inject-registers ${lib.escapeShellArgs timing.injectedRegisters}"}

        test -s "$TMPDIR/generated/MicroBlossomBus.v"
        ${lib.optionalString accelerator.supportOffloading ''
          test "$(jq -er '.offloading | length' "$fixture/graph.json")" = ${offloaderNum}
        ''}
        rtl="$out/share/microblossom/rtl/${spec.id}-v1"
        mkdir -p "$rtl"
        cp -R "$TMPDIR/generated"/. "$rtl/"
        cp "$fixture/manifest.json" "$rtl/graph-manifest.json"

        jq -n \
          --arg fixtureId '${spec.id}-v1' \
          --arg graphSha256 ${spec.graphSha256} \
          --arg rtlSha256 "$(sha256sum "$rtl/MicroBlossomBus.v" | cut -d' ' -f1)" \
          --arg generatorJarSha256 "$(sha256sum ${generatorJar} | cut -d' ' -f1)" \
          --argjson timing '${builtins.toJSON timing}' \
          '{
            schemaVersion: 1,
            fixtureId: $fixtureId,
            topModule: "MicroBlossomBus",
            busType: "Axi4",
            graphSha256: $graphSha256,
            rtlSha256: $rtlSha256,
            generatorJarSha256: $generatorJarSha256,
            timing: $timing
          }${variantExtension}' > "$rtl/rtl-manifest.json"
      '';

  mkGraphQshellCore = spec: mkGraphQshellCoreFor spec defaultGraphAccelerator;

  mkGraphQshellCoreFor =
    spec: accelerator: rtl:
    let
      timing = graphTimingFor spec accelerator;
      schemaSha256 = ''"$(sha256sum "$core/microblossom_schema.svh" | cut -d' ' -f1)"'';
      variantExtension = lib.optionalString (accelerator.id != null) (
        " + {acceleratorVariant: \"${accelerator.id}\"}"
      );
    in
    pkgs.runCommand "microblossom-${graphVariantId spec accelerator}-qshell-core-v1"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.jq
        ];
      }
      ''
        src=${rtl}/share/microblossom/rtl/${spec.id}-v1
        core="$out/share/microblossom/qshell-core/${spec.id}-v1"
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

        jq -n \
          --arg fixtureId '${spec.id}-v1' \
          --arg family ${spec.generatorVariant} \
          --argjson distance ${toString spec.distance} \
          --argjson physicalErrorRate ${toString spec.physicalErrorRate} \
          --argjson maxHalfWeight ${toString spec.maxHalfWeight} \
          --argjson measurementRounds '${builtins.toJSON spec.measurementRounds}' \
          --arg graphSha256 ${spec.graphSha256} \
          --arg acceleratorRtlSha256 "$(sha256sum "$core/MicroBlossomBus.v" | cut -d' ' -f1)" \
          --arg qshellAbiSha256 "$(sha256sum "$core/qshell_abi_generated.svh" | cut -d' ' -f1)" \
          --arg microblossomSchemaSha256 ${schemaSha256} \
          --arg qshellRevision '${qshell.rev}' \
          --argjson acceleratorTiming '${builtins.toJSON timing}' \
          '{
            schemaVersion: 1,
            fixtureId: $fixtureId,
            graphFamily: $family,
            codeDistance: $distance,
            physicalErrorRate: $physicalErrorRate,
            maxHalfWeight: $maxHalfWeight,
            measurementRounds: $measurementRounds,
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
            acceleratorClockStrategy: "BUFGCE_DIV/2",
            acceleratorTiming: $acceleratorTiming,
            outerQshellEnvelope: "QShell ABI 2",
            outerQshellRequestBeats: 2,
            outerQshellResponseBeats: 2,
            qshellRevision: $qshellRevision,
            graphSha256: $graphSha256,
            acceleratorRtlSha256: $acceleratorRtlSha256,
            qshellAbiSha256: $qshellAbiSha256,
            microblossomSchemaSha256: $microblossomSchemaSha256
          }${variantExtension}' > "$core/core-manifest.json"
      '';

  mkGraphQshellAppHwSource = spec: mkGraphQshellAppHwSourceFor spec defaultGraphAccelerator;

  mkGraphQshellAppHwSourceFor =
    spec: accelerator: core:
    pkgs.runCommand "microblossom-${graphVariantId spec accelerator}-qshell-app-hw-source-v1" { } ''
      cp -R ${../src/qshell/app}/. "$out"
      chmod -R u+w "$out"
      hdl="$out/src/microblossom/hdl"
      core=${core}/share/microblossom/qshell-core/${spec.id}-v1
      ${pkgs.python3}/bin/python ${../src/qshell/render_host_wrapper.py} \
        "$out/src/microblossom/vfpga_top.svh" "$core/core-manifest.json" \
        ${spec.graphSha256} "$out/src/microblossom/vfpga_top.svh"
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

  mkGraphHostDrivenHwSource =
    spec: core:
    let
      appSource = ../src/qshell/app/src/microblossom;
      rtlSource = ../src/qshell/rtl;
      coreDir = "${core}/share/microblossom/qshell-core/${spec.id}-v1";
      abiHeader = "${qshellAbiSource}/src/abi/hdl/qshell_abi_generated.svh";
      # The QShell application's CMake project, for V80 with memory.
      cmakeEdits = lib.concatStringsSep "; " [
        "s/set(EN_MEM 0)/set(EN_MEM 1)/"
        (lib.concatStrings [
          ''s/if(NOT FDEV_NAME STREQUAL "u280" AND NOT FDEV_NAME STREQUAL "v80")''
          ''/if(NOT FDEV_NAME STREQUAL "v80")/''
        ])
        (lib.concatStrings [
          "s/MicroBlossom QShell application supports only u280 or v80"
          "/MicroBlossom host-driven source supports only v80/"
        ])
      ];
      copyApp = name: ''cp ${appSource + "/${name}"} "$out/src/microblossom/${name}"'';
      copyRtl = name: ''cp ${rtlSource + "/${name}"} "$out/src/microblossom/hdl/${name}"'';
      manifestFields = lib.concatStringsSep ", " [
        "schemaVersion"
        "fixtureId"
        "graphFamily"
        "codeDistance"
        "physicalErrorRate"
        "maxHalfWeight"
        "measurementRounds"
        "graphSha256"
        "acceleratorRtlSha256"
        "acceleratorTiming"
        "acceleratorClockDivideBy"
      ];
    in
    pkgs.runCommand "microblossom-${spec.id}-coyote-hw-source-v1"
      {
        nativeBuildInputs = [ pkgs.jq ];
      }
      ''
        mkdir -p "$out/src/microblossom/hdl"
        cp ${../src/qshell/app/CMakeLists.txt} "$out/CMakeLists.txt"
        sed -i '${cmakeEdits}' "$out/CMakeLists.txt"
        mkdir -p "$out/src/microblossom/hdl"
        ${copyApp "init_ip.tcl"}
        ${copyApp "microblossom_qshell_timing.xdc"}
        ${copyApp "vfpga_top.svh"}
        chmod -R u+w "$out/src/microblossom"
        ${pkgs.python3}/bin/python ${../src/qshell/render_host_wrapper.py} \
          "$out/src/microblossom/vfpga_top.svh" \
          ${coreDir}/core-manifest.json \
          ${spec.graphSha256} "$out/src/microblossom/vfpga_top.svh"
        cp ${coreDir}/MicroBlossomBus.v "$out/src/microblossom/hdl/"
        ${copyRtl "microblossom_qshell_frontend.sv"}
        ${copyRtl "microblossom_qshell_core.sv"}
        ${copyRtl "microblossom_qshell_clock_div2.sv"}
        ${copyRtl "microblossom_qshell_envelope.sv"}
        ${copyRtl "microblossom_qshell_application.sv"}
        ${copyRtl "microblossom_schema.svh"}
        cp ${abiHeader} "$out/src/microblossom/hdl/qshell_abi_generated.svh"
        jq '{${manifestFields}}' \
          ${coreDir}/core-manifest.json > "$out/core-manifest.json"
      '';

  mkGraphEntry =
    spec:
    let
      fixture = mkGraphFixture spec;
      rtl = mkGraphRtl spec fixture;
      core = mkGraphQshellCore spec rtl;
      hwSource = mkGraphQshellAppHwSource spec core;
      hostDrivenHwSource = mkGraphHostDrivenHwSource spec core;
      mkApp =
        board:
        qshellLib.mkQshellAppPackage (
          {
            pname = "microblossom-${spec.id}-qshell-${board}-app";
            inherit hwSource board;
            provenance = {
              application = "microblossom-host-driven";
              graphFamily = spec.generatorVariant;
              codeDistance = spec.distance;
              physicalErrorRate = spec.physicalErrorRate;
              maxHalfWeight = spec.maxHalfWeight;
              measurementRounds = spec.measurementRounds;
              graphSha256 = spec.graphSha256;
              qshellRecordAbi = qshellAbiSpec.version;
              mbqProtocol = 1;
              acceleratorClockDivideBy = 2;
              acceleratorTiming = graphTiming spec;
            };
          }
          // lib.optionalAttrs (spec.id == "circuit-level-d9" && board == "v80") {
            cmakeFlags = [ "-DEN_TIMING_CHECK:BOOL=ON" ];
            implementation.enforceTiming = true;
          }
        );
    in
    {
      inherit
        spec
        fixture
        rtl
        core
        hwSource
        hostDrivenHwSource
        ;
      apps = {
        u280 = mkApp "u280";
        v80 = mkApp "v80";
      };
    };

  graphMatrix = lib.listToAttrs (
    map (spec: lib.nameValuePair spec.id (mkGraphEntry spec)) graphSpecs
  );

  # Accelerators that match isolated defect pairs and defect-boundary
  # pairs themselves (offloading, pre-matching). Every direct edge of
  # the frozen circuit graphs carries one offloader. The registered
  # variant adds a pipeline register inside the offloading stages.
  offloadingAccelerators = {
    offloading = {
      id = "offloading";
      supportOffloading = true;
      extraInjectRegisters = [ ];
    };
    offloading-registered = {
      id = "offloading-registered";
      supportOffloading = true;
      extraInjectRegisters = [ "offload3" ];
    };
  };

  mkGraphVariantEntry =
    specId: accelerator:
    let
      base = graphMatrix.${specId};
      inherit (base) spec fixture;
      variant = accelerator // {
        offloaderNum = spec.edgeNum;
      };
      rtl = mkGraphRtlFor spec variant fixture;
      core = mkGraphQshellCoreFor spec variant rtl;
    in
    {
      inherit
        spec
        fixture
        rtl
        core
        ;
      accelerator = variant;
      id = graphVariantId spec variant;
      timing = graphTimingFor spec variant;
      hwSource = mkGraphQshellAppHwSourceFor spec variant core;
    };

  graphVariants = lib.listToAttrs (
    lib.concatMap
      (
        specId:
        map (
          accelerator:
          let
            entry = mkGraphVariantEntry specId accelerator;
          in
          lib.nameValuePair entry.id entry
        ) (lib.attrValues offloadingAccelerators)
      )
      [
        "circuit-level-d3"
        "circuit-level-d9"
      ]
  );
in
{
  inherit
    graphSpecs
    defaultGraphAccelerator
    graphVariantId
    graphTiming
    graphTimingFor
    mkGraphFixture
    mkGraphRtl
    mkGraphRtlFor
    mkGraphQshellCore
    mkGraphQshellCoreFor
    mkGraphQshellAppHwSource
    mkGraphQshellAppHwSourceFor
    mkGraphHostDrivenHwSource
    mkGraphEntry
    graphMatrix
    offloadingAccelerators
    mkGraphVariantEntry
    graphVariants
    ;
}

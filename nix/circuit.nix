# Circuit-level d9 V80 physical variants and U280 image, graph packages and
# the d15 capacity synthesis.
q:
let
  inherit (q)
    coyote
    coyoteNix
    coyoteTools
    doctor
    graphMatrix
    graphTiming
    graphVariants
    lib
    pkgs
    qshellAbiSpec
    qshellLib
    xilinxShareRoot
    ;

  circuitD9V80PhysicalProfiles = {
    congestionSpread = {
      id = "congestion-spread";
      pname = "microblossom-circuit-level-d9-qshell-v80-app-congestion-spread-strict";
      intent = "spread-placement-to-reduce-congestion";
      stageStrategies = {
        place = "SSI_SpreadLogic_high";
        physOpt = "Explore";
        route = "AggressiveExplore";
      };
    };
    timingDriven = {
      id = "timing-driven";
      pname = "microblossom-circuit-level-d9-qshell-v80-app-timing-driven-strict";
      intent = "prioritize-net-delay-and-timing-closure";
      stageStrategies = {
        place = "ExtraNetDelay_high";
        physOpt = "AggressiveFanoutOpt";
        route = "NoTimingRelaxation";
      };
    };
  };

  mkCircuitD9V80PhysicalApp =
    profile:
    let
      entry = graphMatrix."circuit-level-d9";
      inherit (entry) spec hwSource;
      profileManifest = {
        api = "microblossom.v80-physical-profile/v1";
        inherit (profile) id intent stageStrategies;
      };
      app = qshellLib.mkQshellAppPackage {
        inherit (profile) pname;
        inherit hwSource;
        board = "v80";
        cmakeFlags = [ "-DEN_TIMING_CHECK:BOOL=ON" ];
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
          physicalProfile = profileManifest;
        };
        implementation = {
          enforceTiming = true;
          directives = profile.stageStrategies;
        };
      };
    in
    app.overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        microblossomPhysicalProfile = profileManifest;
      };
    });

  circuitD9V80PhysicalApps = lib.mapAttrs (
    _name: profile: mkCircuitD9V80PhysicalApp profile
  ) circuitD9V80PhysicalProfiles;

  circuitD9GraphEntry = graphMatrix."circuit-level-d9";

  circuitD9QshellU280IntegratedPname = lib.concatStringsSep "-" [
    "microblossom-circuit-level-d9"
    "qshell-u280-integrated-strict"
  ];

  circuitD9QshellU280IntegratedAppCmakeFlags = [
    "-DQSHELL_APPLICATION_SOURCE_DIRS:STRING=src/app/microblossom"
    "-DEN_TIMING_CHECK:BOOL=ON"
    "-DIMPLEMENTATION_ENFORCE_TIMING:STRING=1"
  ];

  circuitD9QshellU280IntegratedBoard = qshellLib.boards.u280 // {
    platform = "u280";
    coyotePlatform = "ultrascale";
    staticSynthPname = "${circuitD9QshellU280IntegratedPname}-static-synth";
    staticRoutedPname = "${circuitD9QshellU280IntegratedPname}-static-routed";
    staticPname = "${circuitD9QshellU280IntegratedPname}-static";
    synthPname = "${circuitD9QshellU280IntegratedPname}-synth";
    routedPname = "${circuitD9QshellU280IntegratedPname}-routed";
    finalPname = circuitD9QshellU280IntegratedPname;
    skipIntermediateRouteCheckpoints = true;
    finalEnablePr = false;
    staticCmakeFlags = [
      "-DQSHELL_APPLICATION_SOURCE_DIRS:STRING=src/app/microblossom"
    ];
    appCmakeFlags = circuitD9QshellU280IntegratedAppCmakeFlags;
  };

  circuitD9QshellU280IntegratedHwSource =
    pkgs.runCommand "${circuitD9QshellU280IntegratedPname}-hw-source" { }
      ''
        cp -R ${qshellLib.qshellShellHwSource}/. "$out"
        chmod -R u+w "$out"
        rm -rf "$out/src/app/service"
        mkdir -p "$out/src/app/microblossom"
        cp -R ${circuitD9GraphEntry.hwSource}/src/microblossom/. \
          "$out/src/app/microblossom/"
        cp ${circuitD9GraphEntry.hwSource}/core-manifest.json "$out/"
      '';

  circuitD9QshellU280StageHelpers = import "${coyoteNix}/lib/coyoteHwStageHelpers.nix" {
    inherit pkgs xilinxShareRoot;
    tools = coyoteTools;
    coyoteRoot = coyote;
    hwSource = circuitD9QshellU280IntegratedHwSource;
    xilinxShell = doctor.xilinxShell;
    version = "0.1.0";
  };

  circuitD9QshellU280IntegratedSynth = circuitD9QshellU280StageHelpers.mkStage {
    pname = circuitD9QshellU280IntegratedBoard.synthPname;
    board = circuitD9QshellU280IntegratedBoard;
    inherit (circuitD9QshellU280IntegratedBoard) xilinxVersion;
    cmakeFlags = [
      "-DBUILD_APP:STRING=0"
      "-DBUILD_STATIC:STRING=0"
      "-DBUILD_SHELL:STRING=1"
    ]
    ++ circuitD9QshellU280IntegratedAppCmakeFlags;
    buildCommands = [
      "make project"
      "make synth"
    ];
    expectedPaths = [
      "checkpoints/shell/shell_synthed.dcp"
      "checkpoints/config_0/user_synthed_c0_0.dcp"
    ];
    extraInstallPhase = circuitD9QshellU280StageHelpers.installCheckpointReports {
      checkpointDirs = [
        "shell"
        "config_0"
      ];
      reportDirs = [
        "shell"
        "config_0"
      ];
    };
    description = "Coyote u280 shell synthesis stage";
  };

  circuitD9QshellU280IntegratedPackages = coyoteNix.lib.mkCoyoteBoardPackages {
    inherit pkgs xilinxShareRoot;
    tools = coyoteTools;
    coyoteRoot = coyote;
    xilinxShell = doctor.xilinxShell;
    hwSource = circuitD9QshellU280IntegratedHwSource;
    pnamePrefix = circuitD9QshellU280IntegratedPname;
    projectName = "qshell-fpga";
    version = "0.1.0";
    boards.u280 = circuitD9QshellU280IntegratedBoard;
  };

  circuitD9QshellU280IntegratedStatic =
    circuitD9QshellU280IntegratedPackages."${circuitD9QshellU280IntegratedPname}-static";

  circuitD9QshellU280IntegratedRaw =
    circuitD9QshellU280IntegratedPackages.${circuitD9QshellU280IntegratedPname};

  circuitD9QshellU280Integrated = circuitD9QshellU280IntegratedRaw.overrideAttrs (oldAttrs: {
    passthru = (oldAttrs.passthru or { }) // {
      microblossomValidatedStaticGraph = {
        acceleratorSourceBaseRevision = "990affc28ba7d8c1c5aa4fe38eb60f547e479e87";
        graphSha256 = circuitD9GraphEntry.spec.graphSha256;
        acceleratorTiming = graphTiming circuitD9GraphEntry.spec;
        importedStatic = null;
        stages = {
          static = circuitD9QshellU280IntegratedStatic;
          synth = circuitD9QshellU280IntegratedSynth;
        };
      };
    };
  });

  graphMatrixPackages = lib.foldl' (
    packages: entry:
    let
      prefix = "microblossom-${entry.spec.id}";
    in
    packages
    // {
      "${prefix}-graph" = entry.fixture;
      "${prefix}-rtl" = entry.rtl;
      "${prefix}-qshell-core" = entry.core;
      "${prefix}-qshell-app-hw-source" = entry.hwSource;
      "${prefix}-coyote-hw-source" = entry.hostDrivenHwSource;
      "${prefix}-qshell-u280-app" = entry.apps.u280;
      "${prefix}-qshell-u280-app-synth" = entry.apps.u280.coyoteTwoStage.stages.synth;
      "${prefix}-qshell-v80-app" = entry.apps.v80;
      "${prefix}-qshell-v80-app-synth" = entry.apps.v80.coyoteTwoStage.stages.synth;
    }
  ) { } (lib.attrValues graphMatrix);

  graphVariantPackages = lib.foldl' (
    packages: entry:
    let
      prefix = "microblossom-${entry.id}";
    in
    packages
    // {
      "${prefix}-rtl" = entry.rtl;
      "${prefix}-qshell-core" = entry.core;
      "${prefix}-qshell-app-hw-source" = entry.hwSource;
    }
  ) { } (lib.attrValues graphVariants);

  circuitD15CapacityOocSynthesis =
    let
      entry = graphMatrix."circuit-level-d15";
      appSource = "${entry.hwSource}/src/microblossom";
      part = "xcv80-lsva4737-2MHP-e-S";
      tclTemplate = ./ooc/microblossom_d15_capacity_synth.tcl;
      oocTop = ./ooc/microblossom_d15_capacity_top.sv;
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "microblossom-circuit-level-d15-v80-app-ooc-synth";
      version = "0.1.0";
      dontUnpack = true;
      nativeBuildInputs = [
        pkgs.coreutils
        pkgs.jq
        pkgs.python3
        coyoteTools.vivado
        doctor.xilinxShell
      ];
      COYOTE_NIX_XILINX_SHELL = "${doctor.xilinxShell}/bin/xilinx-shell";
      COYOTE_NIX_XILINX_VERSION = "2025.1";
      COYOTE_NIX_XILINX_SHARE_ROOT = toString xilinxShareRoot;
      __impureHostDeps = [ (toString xilinxShareRoot) ];
      buildPhase = ''
        runHook preBuild
        set -euo pipefail
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME" "$TMPDIR/run" "$out/metadata"
        src=${appSource}
        hw_source=${entry.hwSource}
        graph_id="$(jq -er '.graphSha256' "$hw_source/core-manifest.json")"
        test "$graph_id" = ${entry.spec.graphSha256}
        graph_id_le="$(python3 -c 'import sys; print(bytes.fromhex(sys.argv[1])[::-1].hex())' \
          "$graph_id")"
        cp ${tclTemplate} "$TMPDIR/capacity.tcl"
        substituteInPlace "$TMPDIR/capacity.tcl" \
          --replace-fail '@OOC_TOP@' ${oocTop}
        cd "$TMPDIR/run"
        vivado -version > "$TMPDIR/run/tool-version.txt" 2>&1
        vivado -mode batch -source "$TMPDIR/capacity.tcl" -notrace \
          -tclargs "$src" "$TMPDIR/run" ${part} "$graph_id_le"
        cp ${oocTop} "$TMPDIR/run/ooc-top.sv"
        cp "$hw_source/core-manifest.json" "$TMPDIR/run/"
        cp "$src/microblossom_qshell_timing.xdc" "$src/init_ip.tcl" "$TMPDIR/run/"
        sha256sum \
          "$src/hdl/MicroBlossomBus.v" \
          "$src/hdl/microblossom_qshell_frontend.sv" \
          "$src/hdl/microblossom_qshell_core.sv" \
          "$src/hdl/microblossom_qshell_clock_div2.sv" \
          "$src/hdl/microblossom_qshell_envelope.sv" \
          "$src/hdl/microblossom_qshell_application.sv" \
          "$src/microblossom_qshell_timing.xdc" \
          "$src/init_ip.tcl" \
          ${oocTop} ${tclTemplate} > "$TMPDIR/run/source-hashes.sha256"
        jq -n \
          --arg graphSha256 "$graph_id" \
          --arg part ${part} \
          --arg category "diagnostic-capacity-only-not-package-acceptance" \
          --arg top "microblossom_d15_capacity_ooc_top" \
          --argjson codeDistance 15 \
          --argjson physicalErrorRate ${toString entry.spec.physicalErrorRate} \
          --argjson vertexCount ${toString entry.spec.vertexNum} \
          --argjson edgeCount ${toString entry.spec.edgeNum} \
          --argjson virtualVertexCount ${toString entry.spec.virtualVertexNum} \
          '{
            schemaVersion:1,
            category:$category,
            top:$top,
            part:$part,
            graphSha256:$graphSha256,
            codeDistance:$codeDistance,
            physicalErrorRate:$physicalErrorRate,
            vertexCount:$vertexCount,
            edgeCount:$edgeCount,
            virtualVertexCount:$virtualVertexCount,
            implementationStages:["out-of-context synthesis"],
            shellGateBypassed:false,
            packageAccepted:false,
            timingQualified:false,
            bitstreamProduced:false,
            hardwareUsed:false
          }' \
          > "$TMPDIR/run/capacity-evidence.json"
        mkdir -p "$out"
        cp -R "$TMPDIR/run/." "$out/"
        runHook postBuild
      '';
      dontInstall = true;
      passthru = {
        microblossomCapacityOnly = true;
        microblossomGraphSha256 = entry.spec.graphSha256;
        microblossomPhysicalAcceptance = false;
      };
      meta = {
        description = lib.concatStrings [
          "Diagnostic out-of-context MicroBlossom d15 V80 application capacity synthesis;"
          " not accepted package evidence"
        ];
        platforms = [ "x86_64-linux" ];
      };
    };
in
{
  inherit
    circuitD9V80PhysicalProfiles
    mkCircuitD9V80PhysicalApp
    circuitD9V80PhysicalApps
    circuitD9GraphEntry
    circuitD9QshellU280IntegratedPname
    circuitD9QshellU280IntegratedAppCmakeFlags
    circuitD9QshellU280IntegratedBoard
    circuitD9QshellU280IntegratedHwSource
    circuitD9QshellU280StageHelpers
    circuitD9QshellU280IntegratedSynth
    circuitD9QshellU280IntegratedPackages
    circuitD9QshellU280IntegratedStatic
    circuitD9QshellU280IntegratedRaw
    circuitD9QshellU280Integrated
    graphMatrixPackages
    graphVariantPackages
    circuitD15CapacityOocSynthesis
    ;
}

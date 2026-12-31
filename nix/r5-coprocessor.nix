# QShell V80 R5 co-processor applications and their bundles and co-simulation.
q:
let
  inherit (q)
    acceptedCircuitD9ClockDividerSha256
    acceptedCircuitD9Revision
    acceptedCircuitD9RtlSha256
    acceptedR5Coyote
    acceptedR5CoyoteNix
    acceptedR5CoyoteNixRevision
    acceptedR5CoyoteRevision
    acceptedR5CoyoteTools
    acceptedR5Doctor
    acceptedR5DoctorRevision
    acceptedR5Shell
    acceptedR5ShellCompatibilityId
    acceptedR5ShellDrvPath
    acceptedR5ShellExportSha256
    acceptedR5ShellLockedDcpSha256
    acceptedR5ShellOutputPath
    acceptedR5StaticOutputPath
    acceptedR5XilinxShareRoot
    circuitD9GraphEntry
    coyote
    craneLib
    d3QshellAppHwSource
    defaultGraphAccelerator
    doctor
    graphTiming
    graphTimingFor
    graphVariants
    implementationRevision
    legacyR5FirmwareEntry
    lib
    microblossomQshellCoyoteBridge
    microblossomQshellProtocol
    microblossomScala
    pkgs
    qshellAbiSpec
    qshellContractSource
    qshellHostPackage
    qshellV80CoprocessorResidualForwardingShell
    qshellV80CoprocessorShell
    r5CorrectionTableBlob
    r5CoyoteNix
    r5CoyoteTools
    r5FirmwareEntries
    r5RustSource
    r5ServiceDefinitions
    r5ServiceFirmware
    systems
    v80R5CoyoteNixRevision
    v80R5CoyoteRevision
    v80R5QshellRevision
    verilator_5_014
    xilinxShareRoot
    ;

  coprocessorContractTemplate = ../src/qshell/contracts/microblossom-d3-coprocessor.template.json;

  microblossomV80Floorplan = pkgs.runCommand "microblossom-v80-application-floorplan.xdc" { } ''
    cp ${../src/qshell/app/src/microblossom-coprocessor/microblossom_v80_floorplan_extension.xdc} \
      "$out"
  '';

  d3QshellCoprocessorAppHwSource =
    pkgs.runCommand "microblossom-d3-qshell-coprocessor-app-hw-source" { }
      ''
        cp -R ${d3QshellAppHwSource}/. "$out"
        chmod -R u+w "$out"
        mkdir -p "$out/src/microblossom-coprocessor"
        cp ${../src/qshell/app/src/microblossom-coprocessor/vfpga_top.svh} \
          "$out/src/microblossom-coprocessor/vfpga_top.svh"
        cp ${../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_mmio.sv"
        cp ${../src/qshell/rtl/microblossom_coprocessor_application.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_application.sv"
        mkdir -p "$out/metadata"
        cp ${legacyR5FirmwareEntry.contractRoot}/graph-service-contract.json \
          "$out/metadata/graph-service-contract.json"
        substituteInPlace "$out/CMakeLists.txt" \
          --replace-fail \
            'load_apps(VFPGA_C0_0 "src/microblossom")' \
            'load_apps(VFPGA_C0_0 "src/microblossom-coprocessor src/microblossom")'
        # validation_checks_hw imports the shell contract, including its
        # base floorplan. Override it afterwards with the composed
        # application floorplan before create_hw renders Tcl.
        sed -i \
          '/load_apps(/i set(FPLAN_PATH "${microblossomV80Floorplan}")' \
          "$out/CMakeLists.txt"
        ${pkgs.jq}/bin/jq \
          '. + {
            coprocessor: {
              logicalPort: 0,
              streamAbi: 1,
              mmioAbi: 1,
              applicationMmioAbi: "microblossom-code-capacity-repetition-d3-accelerator-v1",
              integrationState: "connected",
              graphServiceContract: "metadata/graph-service-contract.json",
              requestPacketBytes: 96,
              responsePacketBytes: 96,
              requestBeats: 2,
              responseBeats: 2
            }
          }' \
          "$out/core-manifest.json" > "$out/core-manifest.json.tmp"
        mv "$out/core-manifest.json.tmp" "$out/core-manifest.json"
      '';

  d3QshellCoprocessorApp = r5CoyoteNix.lib.mkCoyoteAppPackage {
    inherit pkgs xilinxShareRoot;
    tools = r5CoyoteTools;
    coyoteRoot = coyote;
    xilinxShell = doctor.xilinxShell;
    hwSource = d3QshellCoprocessorAppHwSource;
    pname = "microblossom-d3-qshell-v80-coprocessor-app";
    board = "v80";
    shellPackage = qshellV80CoprocessorShell;
    cmakeFlags = [
      "-DCYT_DIR:PATH=${coyote}"
      "-DSCLK_F:STRING=333"
      "-DN_COPROCESSOR_PORTS:STRING=1"
      "-DEN_V80_R5_PLATFORM:STRING=0"
      "-DPCIE_GEN:STRING=5"
    ];
    # Match the accepted V80 shell's serialized physical flow; Vivado
    # 2025.1 repeatedly crashed while constructing a parallel router.
    implementation.resources.cores = 1;
    provenance = {
      application = "microblossom-d3-coprocessor-integration";
      graphSha256 = "4b078d3b6c6db24ea9726414569a97b3899be4e532be1c0ebd84b5fa875316c5";
      qshellRecordAbi = qshellAbiSpec.version;
      mbqProtocol = 1;
      coprocessorLogicalPort = 0;
      coprocessorStreamAbi = 1;
      coprocessorMmioAbi = 1;
      provider = "v80-r5-0";
      integrationState = "logical-port-connected";
    };
  };

  circuitD9R5PhysicalContract = {
    api = "microblossom.circuit-d9-r5-physical-application/v1";
    scope = "application-hardware-only";
    acceptedAcceleratorRevision = acceptedCircuitD9Revision;
    acceleratorRtlSha256 = acceptedCircuitD9RtlSha256;
    clockDividerSha256 = acceptedCircuitD9ClockDividerSha256;
    graph = {
      id = circuitD9GraphEntry.spec.id;
      sha256 = circuitD9GraphEntry.spec.graphSha256;
      vertexNum = circuitD9GraphEntry.spec.vertexNum;
      edgeNum = circuitD9GraphEntry.spec.edgeNum;
      virtualVertexNum = circuitD9GraphEntry.spec.virtualVertexNum;
    };
    acceleratorTiming = graphTiming circuitD9GraphEntry.spec;
    applicationClock = {
      periodNs = 4.000;
      frequencyMHz = 250;
      acceleratorDivideBy = 2;
    };
    shell = {
      coyoteRevision = acceptedR5CoyoteRevision;
      coyoteNixRevision = acceptedR5CoyoteNixRevision;
      doctorRevision = acceptedR5DoctorRevision;
      profile = "non-strict-4ns";
      derivationPath = acceptedR5ShellDrvPath;
      outputPath = acceptedR5ShellOutputPath;
      staticPackage = acceptedR5StaticOutputPath;
      compatibilityId = acceptedR5ShellCompatibilityId;
      exportCmakeSha256 = acceptedR5ShellExportSha256;
      lockedDcpSha256 = acceptedR5ShellLockedDcpSha256;
      capacityStatus = "expanded-r5-application-region";
      resourceEnvelope = {
        slice = "SLICE_X204Y192:SLICE_X323Y767";
        bufgceDiv = "BUFGCE_DIV_X6Y0:BUFGCE_DIV_X6Y3";
        nocHighIdMin = 6;
        nocHighIdMax = 63;
      };
      routedTiming = null;
      routeStatus = "requires-build";
      dfxDrcStatus = "requires-build";
    };
    implementation = {
      kind = "application-only";
      enforceTiming = false;
      timingViolationsRemainVisible = true;
      routeStatusRequired = "clean";
      bitstreamDrcRequired = "clean";
      dfxCompatibilityRequired = true;
    };
    buildInterpretation = "physical-application-integration";
    routeCompatibility = "required-by-package";
    physicalAcceptance = "requires-successful-package-build";
    firmwareIncluded = false;
    serviceCorrectness = "not-claimed";
    r5DecoderRuntimeAcceptance = "not-claimed";
  };

  # Manifest paths are identifiers, not files read during source generation.
  # The application package retains the real shell dependency below.
  circuitD9QshellCoprocessorAppHwSource =
    pkgs.runCommand "microblossom-circuit-level-d9-qshell-coprocessor-app-hw-source" { }
      ''
        cp -R ${circuitD9GraphEntry.hwSource}/. "$out"
        chmod -R u+w "$out"
        mkdir -p "$out/src/microblossom-coprocessor"
        cp ${../src/qshell/app/src/microblossom-coprocessor/vfpga_top.svh} \
          "$out/src/microblossom-coprocessor/vfpga_top.svh"
        cp ${../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_mmio.sv"
        cp ${../src/qshell/rtl/microblossom_coprocessor_application.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_application.sv"
        substituteInPlace "$out/CMakeLists.txt" \
          --replace-fail \
            'load_apps(VFPGA_C0_0 "src/microblossom")' \
            'load_apps(VFPGA_C0_0 "src/microblossom-coprocessor src/microblossom")'
        sed -i \
          '/load_apps(/i set(EN_TIMING_CHECK 0)' \
          "$out/CMakeLists.txt"
        ${pkgs.jq}/bin/jq \
          --argjson physicalApplication \
            '${builtins.unsafeDiscardStringContext (builtins.toJSON circuitD9R5PhysicalContract)}' \
          '. + {
            coprocessor: {
              logicalPort: 0,
              streamAbi: 1,
              mmioAbi: 1,
              integrationState: "hardware-only"
            },
            physicalApplication: $physicalApplication
          }' \
          "$out/core-manifest.json" > "$out/core-manifest.json.tmp"
        mv "$out/core-manifest.json.tmp" "$out/core-manifest.json"
      '';

  circuitD9QshellCoprocessorAppRaw = acceptedR5CoyoteNix.lib.mkCoyoteAppPackage {
    inherit pkgs;
    xilinxShareRoot = acceptedR5XilinxShareRoot;
    tools = acceptedR5CoyoteTools;
    coyoteRoot = acceptedR5Coyote;
    xilinxShell = acceptedR5Doctor.xilinxShell;
    hwSource = circuitD9QshellCoprocessorAppHwSource;
    pname = "microblossom-circuit-level-d9-qshell-v80-coprocessor-app-nonstrict";
    requiresVitisHls = false;
    board = "v80";
    shellPackage = acceptedR5Shell;
    cmakeFlags = [
      "-DCYT_DIR:PATH=${acceptedR5Coyote}"
      "-DSCLK_F:STRING=333"
      "-DN_COPROCESSOR_PORTS:STRING=1"
      "-DEN_V80_R5_PLATFORM:STRING=0"
      "-DPCIE_GEN:STRING=5"
      "-DEN_TIMING_CHECK:BOOL=OFF"
    ];
    implementation = {
      resources.cores = 1;
      enforceTiming = false;
    };
    provenance = {
      application = "microblossom-circuit-d9-coprocessor-physical";
      graphFamily = circuitD9GraphEntry.spec.generatorVariant;
      codeDistance = circuitD9GraphEntry.spec.distance;
      graphSha256 = circuitD9GraphEntry.spec.graphSha256;
      acceleratorRtlSha256 = acceptedCircuitD9RtlSha256;
      acceptedAcceleratorRevision = acceptedCircuitD9Revision;
      qshellRecordAbi = qshellAbiSpec.version;
      coprocessorLogicalPort = 0;
      coprocessorStreamAbi = 1;
      coprocessorMmioAbi = 1;
      applicationClockPeriodNs = 4.000;
      acceleratorClockDivideBy = 2;
      scope = "application-hardware-only";
      buildInterpretation = "physical-application-integration";
      shellCapacityStatus = "expanded-r5-application-region";
      implementationTimingPolicy = "non-strict-visible-4ns";
      routeCompatibility = "required-by-package";
      physicalAcceptance = "requires-successful-package-build";
      firmwareIncluded = false;
      serviceCorrectness = "not-claimed";
      r5DecoderRuntimeAcceptance = "not-claimed";
    };
  };

  circuitD9QshellCoprocessorApp = circuitD9QshellCoprocessorAppRaw.overrideAttrs (old: {
    passthru = (old.passthru or { }) // {
      microblossomCircuitD9R5PhysicalApplication = circuitD9R5PhysicalContract;
    };
  });

  circuitD9QshellCoprocessorProject = acceptedR5CoyoteNix.lib.mkCoyoteHwStagePackage {
    inherit pkgs;
    xilinxShareRoot = acceptedR5XilinxShareRoot;
    tools = acceptedR5CoyoteTools;
    coyoteRoot = acceptedR5Coyote;
    xilinxShell = acceptedR5Doctor.xilinxShell;
    hwSource = circuitD9QshellCoprocessorAppHwSource;
    pname = "microblossom-circuit-level-d9-qshell-v80-coprocessor-app-project";
    platform = "v80";
    coyotePlatform = "versal";
    xilinxVersion = acceptedR5Doctor.boards.v80.xilinxVersion;
    cmakeFlags = circuitD9QshellCoprocessorApp.coyoteTwoStage.appCmakeFlags;
    preBuildSetup = ''
      shell=${acceptedR5Shell}
      test -f "$shell/export.cmake"
      test -f "$shell/checkpoints/shell_routed_locked.dcp"
      test -f "$shell/metadata/shell.json"
      test -f "$shell/metadata/compatibility-id"
      test "$(sha256sum "$shell/export.cmake" | cut -d' ' -f1)" = \
        "$(jq -er '.compatibility.exportCmakeSha256' "$shell/metadata/shell.json")"
      test "$(sha256sum "$shell/checkpoints/shell_routed_locked.dcp" | cut -d' ' -f1)" = \
        "$(jq -er '.compatibility.shellRoutedLockedDcpSha256' "$shell/metadata/shell.json")"
      test "$(tr -d '\n' < "$shell/metadata/compatibility-id")" = \
        "$(jq -er '.compatibility.id' "$shell/metadata/shell.json")"
    '';
    buildCommands = [
      "make project"
      ''
        vivado -mode tcl -source ${./check-application-elaboration.tcl} -notrace \
                        -log "$build_dir/application-elaboration.log" \
                        -journal "$build_dir/application-elaboration.jou" -tclargs \
                        "$build_dir/base.tcl" "$build_dir/reports/app-elaboration" \
                        v80 xcv80-lsva4737-2MHP-e-S 1 0''
    ];
    expectedPaths = [
      "reports/app-elaboration/units.tsv"
      "reports/app-elaboration/complete"
    ];
    cores = 1;
    extraInstallPhase = ''
      mkdir -p "$out/reports" "$out/metadata"
      cp -R "$build_dir/reports/app-elaboration" "$out/reports/"
      cp "$build_dir/application-elaboration.log" "$out/logs/"
      cp "$build_dir/application-elaboration.jou" "$out/logs/"
      cp ${acceptedR5Shell}/export.cmake "$out/metadata/shell-export.cmake"
      cp ${acceptedR5Shell}/metadata/shell.json "$out/metadata/shell.json"
      cp ${circuitD9QshellCoprocessorAppHwSource}/core-manifest.json \
        "$out/metadata/core-manifest.json"
    '';
    extraAttrs.passthru.microblossomCircuitD9R5PhysicalApplication = circuitD9R5PhysicalContract;
  };

  d3CoprocessorCompatibilityBundle =
    pkgs.runCommand "microblossom-d3-v80-coprocessor-compatibility-bundle"
      {
        nativeBuildInputs = [ pkgs.python3Packages.jsonschema ];
      }
      ''
        mkdir -p "$out/metadata" "$out/packages"
        PYTHONPATH=${../src/qshell/host}:$PYTHONPATH \
          python3 ${../src/qshell/tools/build_coprocessor_bundle.py} \
          --template ${coprocessorContractTemplate} \
          --graph-contract ${legacyR5FirmwareEntry.contractRoot}/graph-service-contract.json \
          --schema ${qshellContractSource}/contracts/decoder-contract.schema.json \
          --abi-spec ${qshellContractSource}/abi/qshell-abi.json \
          --application-metadata ${d3QshellCoprocessorApp}/metadata/app.json \
          --firmware-metadata ${r5ServiceFirmware}/metadata/firmware.json \
          --output "$out" \
          --qshell-revision ${v80R5QshellRevision} \
          --coyote-revision ${v80R5CoyoteRevision} \
          --coyote-nix-revision ${v80R5CoyoteNixRevision} \
          --implementation-revision ${implementationRevision}
        ln -s ${d3QshellCoprocessorApp} "$out/packages/application"
        ln -s ${qshellV80CoprocessorShell} "$out/packages/shell"
        ln -s ${r5ServiceFirmware} "$out/packages/firmware"
        ln -s ${microblossomQshellProtocol} "$out/packages/host-protocol"
        ln -s ${microblossomQshellCoyoteBridge} "$out/packages/coyote-bridge"
        cp ${d3QshellCoprocessorApp}/metadata/app.json "$out/metadata/"
        cp ${r5ServiceFirmware}/metadata/firmware.json "$out/metadata/"
        (cd "$out" && sha256sum decoder-contract.json manifest.json \
          metadata/app.json metadata/firmware.json) \
          > "$out/metadata/artifacts.sha256"
      '';

  d3V80R5App =
    pkgs.runCommand "microblossom-d3-v80-r5-app"
      {
        nativeBuildInputs = [ pkgs.jq ];
        passthru = {
          coyoteTwoStage = d3QshellCoprocessorApp.coyoteTwoStage;
          qshellPackage = qshellV80CoprocessorShell;
          applicationPackage = d3QshellCoprocessorApp;
          firmwarePackage = r5ServiceFirmware;
        };
      }
      ''
        mkdir -p "$out/bitstreams" "$out/firmware" "$out/bin" \
          "$out/metadata" "$out/packages"
        ln -s ${d3QshellCoprocessorApp}/bitstreams/config_0/vfpga_c0_0.pdi \
          "$out/bitstreams/microblossom-d3-v80-r5.pdi"
        ln -s ${r5ServiceFirmware}/firmware/r5.elf "$out/firmware/r5.elf"
        ln -s ${microblossomQshellProtocol}/bin/microblossom_d3_coprocessor \
          "$out/bin/microblossom_d3_coprocessor"
        ln -s ${microblossomQshellCoyoteBridge}/bin/microblossom-qshell-coyote-bridge \
          "$out/bin/microblossom-qshell-coyote-bridge"
        ln -s ${qshellHostPackage}/bin/qshell "$out/bin/qshell"
        ln -s ${d3QshellCoprocessorApp} "$out/packages/vfpga"
        ln -s ${r5ServiceFirmware} "$out/packages/firmware"
        cp ${d3CoprocessorCompatibilityBundle}/decoder-contract.json "$out/metadata/"
        cp ${d3CoprocessorCompatibilityBundle}/manifest.json "$out/metadata/"
        cp ${d3QshellCoprocessorApp}/metadata/app.json "$out/metadata/"
        cp ${d3QshellCoprocessorApp}/metadata/shell.json "$out/metadata/"
        cp ${r5ServiceFirmware}/metadata/firmware.json "$out/metadata/"
        cat > "$out/README.txt" <<'EOF'
        MicroBlossom d3 V80 R5 application for QShell

        1. Build and deploy QShell output qshell-v80-r5-shell once.
        2. Load bitstreams/microblossom-d3-v80-r5.pdi as the vFPGA application.
        3. Start firmware/r5.elf on the shell's R5 provider.
        4. Use bin/qshell to bind/configure the service and
           bin/microblossom_d3_coprocessor to run the workload.

        This package contains no QShell implementation output. app.json and shell.json
        identify the exact separately built QShell shell used to route this application.
        EOF
        (cd "$out" && find bitstreams firmware bin metadata \
          \( -type f -o -type l \) ! -name artifacts.sha256 \
          | sort | xargs sha256sum) > "$out/metadata/artifacts.sha256"
      '';

  mkCircuitR5ApplicationEntry =
    {
      serviceKey,
      graphEntry ? r5FirmwareEntries.${serviceKey}.graphEntry,
      outputPrefix ? r5FirmwareEntries.${serviceKey}.outputPrefix,
    }:
    let
      service = r5FirmwareEntries.${serviceKey};
      inherit (service) spec runnerBinary abiId;
      appId = graphEntry.id or spec.id;
      shellPackage =
        if service.windowService then
          qshellV80CoprocessorResidualForwardingShell
        else
          qshellV80CoprocessorShell;
      windowRequestPayloadBytes =
        let
          table = builtins.fromJSON (builtins.readFile spec.windowTable);
        in
        8 + 8 * table.bitmap_words;
      windowPayloadArgs = lib.optionalString service.windowService (
        lib.concatStringsSep " " [
          "--window-request-payload-bytes"
          (toString windowRequestPayloadBytes)
        ]
      );
      baseHwSource = graphEntry.hwSource;
      hwSource = pkgs.runCommand "${outputPrefix}-qshell-coprocessor-app-hw-source" { } ''
        cp -R ${baseHwSource}/. "$out"
        chmod -R u+w "$out"
        mkdir -p "$out/src/microblossom-coprocessor" "$out/metadata"
        cp ${../src/qshell/app/src/microblossom-coprocessor/vfpga_top.svh} \
          "$out/src/microblossom-coprocessor/vfpga_top.svh"
        cp ${../src/qshell/rtl/microblossom_coprocessor_mmio.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_mmio.sv"
        cp ${../src/qshell/rtl/microblossom_coprocessor_application.sv} \
          "$out/src/microblossom/hdl/microblossom_coprocessor_application.sv"
        cp ${service.contractRoot}/graph-service-contract.json \
          "$out/metadata/graph-service-contract.json"
        substituteInPlace "$out/CMakeLists.txt" \
          --replace-fail \
            'load_apps(VFPGA_C0_0 "src/microblossom")' \
            'load_apps(VFPGA_C0_0 "src/microblossom-coprocessor src/microblossom")'
        sed -i \
          '/load_apps(/i set(FPLAN_PATH "${microblossomV80Floorplan}")' \
          "$out/CMakeLists.txt"
        ${pkgs.jq}/bin/jq \
          --arg applicationMmioAbi "microblossom-${abiId}-accelerator-v1" \
          --arg graphServiceContract "metadata/graph-service-contract.json" \
          --argjson requestPacketBytes ${toString service.requestPacketBytes} \
          --argjson responsePacketBytes ${toString service.responsePacketBytes} \
          --argjson requestBeats ${toString service.requestBeats} \
          --argjson responseBeats ${toString service.responseBeats} \
          '. + {
            coprocessor: {
              logicalPort: 0,
              streamAbi: 1,
              mmioAbi: 1,
              applicationMmioAbi: $applicationMmioAbi,
              integrationState: "connected",
              graphServiceContract: $graphServiceContract,
              requestPacketBytes: $requestPacketBytes,
              responsePacketBytes: $responsePacketBytes,
              requestBeats: $requestBeats,
              responseBeats: $responseBeats
            }
          }' \
          "$out/core-manifest.json" > "$out/core-manifest.json.tmp"
        mv "$out/core-manifest.json.tmp" "$out/core-manifest.json"
      '';
      application = r5CoyoteNix.lib.mkCoyoteAppPackage {
        inherit pkgs xilinxShareRoot;
        tools = r5CoyoteTools;
        coyoteRoot = coyote;
        xilinxShell = doctor.xilinxShell;
        inherit hwSource;
        pname = "${outputPrefix}-qshell-v80-coprocessor-app";
        board = "v80";
        inherit shellPackage;
        cmakeFlags = [
          "-DCYT_DIR:PATH=${coyote}"
          "-DSCLK_F:STRING=333"
          "-DN_COPROCESSOR_PORTS:STRING=1"
          "-DEN_V80_R5_PLATFORM:STRING=0"
          "-DPCIE_GEN:STRING=5"
        ];
        implementation.resources.cores = 1;
        provenance = {
          application = "microblossom-${appId}-coprocessor-integration";
          graphSha256 = spec.graphSha256;
          qshellRecordAbi = qshellAbiSpec.version;
          mbqProtocol = 1;
          coprocessorLogicalPort = 0;
          coprocessorStreamAbi = 1;
          coprocessorMmioAbi = 1;
          provider = "v80-r5-0";
          integrationState = "logical-port-connected";
          requestBeats = service.requestBeats;
          responseBeats = service.responseBeats;
        };
      };
      compatibilityBundle =
        pkgs.runCommand "${outputPrefix}-v80-coprocessor-compatibility-bundle"
          {
            nativeBuildInputs = [ pkgs.python3Packages.jsonschema ];
          }
          ''
            mkdir -p "$out/metadata" "$out/packages"
            PYTHONPATH=${../src/qshell/host}:$PYTHONPATH \
              python3 ${../src/qshell/tools/build_coprocessor_bundle.py} \
              --template ${coprocessorContractTemplate} \
              --graph-contract ${service.contractRoot}/graph-service-contract.json \
              --schema ${qshellContractSource}/contracts/decoder-contract.schema.json \
              --abi-spec ${qshellContractSource}/abi/qshell-abi.json \
              --application-metadata ${application}/metadata/app.json \
              --firmware-metadata ${service.firmware}/metadata/firmware.json \
              --output "$out" \
              --abi-id ${abiId} \
              --qshell-revision ${v80R5QshellRevision} \
              --coyote-revision ${v80R5CoyoteRevision} \
              --coyote-nix-revision ${v80R5CoyoteNixRevision} \
              --implementation-revision ${implementationRevision} ${windowPayloadArgs}
            ln -s ${application} "$out/packages/application"
            ln -s ${shellPackage} "$out/packages/shell"
            ln -s ${service.firmware} "$out/packages/firmware"
            ln -s ${service.graphContract} "$out/packages/graph-contract"
            ln -s ${microblossomQshellProtocol} "$out/packages/host-protocol"
            ln -s ${microblossomQshellCoyoteBridge} "$out/packages/coyote-bridge"
            cp ${application}/metadata/app.json "$out/metadata/"
            cp ${service.firmware}/metadata/firmware.json "$out/metadata/"
            cp ${service.contractRoot}/graph-service-contract.json "$out/metadata/"
            (cd "$out" && sha256sum decoder-contract.json manifest.json \
              metadata/app.json metadata/firmware.json \
              metadata/graph-service-contract.json) \
              > "$out/metadata/artifacts.sha256"
          '';
      v80R5App =
        pkgs.runCommand "${outputPrefix}-v80-r5-app"
          {
            nativeBuildInputs = [ pkgs.jq ];
            passthru = {
              coyoteTwoStage = application.coyoteTwoStage;
              qshellPackage = shellPackage;
              applicationPackage = application;
              firmwarePackage = service.firmware;
              graphContractPackage = service.graphContract;
            };
          }
          ''
            mkdir -p "$out/bitstreams" "$out/firmware" "$out/bin" \
              "$out/metadata" "$out/packages"
            ln -s ${application}/bitstreams/config_0/vfpga_c0_0.pdi \
              "$out/bitstreams/${appId}-v80-r5.pdi"
            ln -s ${service.firmware}/firmware/r5.elf "$out/firmware/r5.elf"
            ln -s ${service.runnerPackage}/bin/${runnerBinary} \
              "$out/bin/${runnerBinary}"
            ln -s ${microblossomQshellProtocol}/bin/microblossom_coprocessor \
              "$out/bin/microblossom_coprocessor"
            ln -s ${microblossomQshellCoyoteBridge}/bin/microblossom-qshell-coyote-bridge \
              "$out/bin/microblossom-qshell-coyote-bridge"
            ln -s ${qshellHostPackage}/bin/qshell "$out/bin/qshell"
            ln -s ${application} "$out/packages/vfpga"
            ln -s ${service.firmware} "$out/packages/firmware"
            ln -s ${service.graphContract} "$out/packages/graph-contract"
            cp ${compatibilityBundle}/decoder-contract.json "$out/metadata/"
            cp ${compatibilityBundle}/manifest.json "$out/metadata/"
            cp ${application}/metadata/app.json "$out/metadata/"
            cp ${application}/metadata/shell.json "$out/metadata/"
            cp ${service.firmware}/metadata/firmware.json "$out/metadata/"
            cp ${service.contractRoot}/graph-service-contract.json "$out/metadata/"
            cat > "$out/README.txt" <<EOF
            MicroBlossom ${appId} V80 R5 application for QShell

            This graph-specific package contains ${toString service.requestBeats}-beat
            requests, ${toString service.responseBeats}-beat responses, the independently
            packaged R5 firmware and vFPGA application, and their immutable contracts.
            Deploy the matching qshell-v80-r5-shell separately, load
            bitstreams/${appId}-v80-r5.pdi, start firmware/r5.elf, bind the exact
            provider generation, and run bin/${runnerBinary} through the packaged bridge.
            EOF
            (cd "$out" && find bitstreams firmware bin metadata \
              \( -type f -o -type l \) ! -name artifacts.sha256 \
              | sort | xargs sha256sum) > "$out/metadata/artifacts.sha256"
          '';
    in
    service
    // {
      rtlCosim = mkR5RtlCosim {
        inherit service graphEntry outputPrefix;
      };
      # The corpus cases only, no random syndromes.
      rtlCosimCorpus = mkR5RtlCosim {
        inherit service graphEntry outputPrefix;
        corpusOnly = true;
      };
      inherit
        outputPrefix
        graphEntry
        hwSource
        application
        compatibilityBundle
        v80R5App
        ;
    };

  # The production decoder (host build) against the generated
  # accelerator RTL in Verilator: corpus plus seeded random syndromes,
  # SolverSerial weights, and with offloading the recovered pairs equal
  # the accelerator's own pre-matchings. `corpusOnly`: no random syndromes.
  mkR5RtlCosim =
    {
      service,
      graphEntry,
      outputPrefix,
      corpusOnly ? false,
    }:
    let
      inherit (service) spec;
      graphContractRoot = "${service.graphContract}/share/microblossom/r5-service/${spec.id}-v1";
      accelerator = graphEntry.accelerator or defaultGraphAccelerator;
      timing = graphTimingFor spec accelerator;
      isD3 = spec.id == "circuit-level-d3";
      cosimGraph = "${graphEntry.fixture}/share/microblossom/fixtures/${spec.id}-v1/graph.json";
      cosimRtl = "${graphEntry.rtl}/share/microblossom/rtl/${spec.id}-v1/MicroBlossomBus.v";
      cosimConfig = {
        inherit (timing) broadcastDelay convergecastDelay maxGrowablePipelineLatency;
        injectRegisters = timing.injectedRegisters;
        inherit (accelerator) supportOffloading;
      };
      featureArgs = lib.optionalString (
        service.cargoFeatures != [ ]
      ) " --features ${lib.concatStringsSep "," service.cargoFeatures}";
    in
    assert accelerator.supportOffloading == service.offloading;
    craneLib.mkCargoDerivation {
      pname = "${outputPrefix}-r5-rtl-cosim${lib.optionalString corpusOnly "-corpus"}";
      version = "0.1.0";
      src = r5RustSource;
      cargoLock = ../src/cpu/r5-service-rust/Cargo.lock;
      cargoArtifacts = null;
      strictDeps = true;
      nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnumake
        pkgs.jdk11
        pkgs.stdenv.cc
        verilator_5_014
      ];
      postUnpack = ''
        sourceRoot="$sourceRoot/src/cpu/r5-service-rust"
      '';
      MICROBLOSSOM_R5_GRAPH_MODULE = "${graphContractRoot}/microblossom_graph.rs";
      MICROBLOSSOM_R5_CORRECTION_TABLE =
        r5CorrectionTableBlob service.key
          r5ServiceDefinitions.${service.key};
      MICROBLOSSOM_SKIP_CBINDGEN = "1";
      RUSTFLAGS = "--remap-path-prefix=${r5RustSource}=.";
      buildPhaseCargoCommand = "cargo test --profile release --locked --lib${featureArgs} --no-run";
      doCheck = true;
      checkPhaseCargoCommand = ''
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
        export MICROBLOSSOM_SIM_WORKDIR="$TMPDIR/sim"
        export MICROBLOSSOM_JAVA_HEAP=16G
        export NO_WAVEFORM=1 NO_DEBUGGER_FILES=1
        export MICROBLOSSOM_R5_COSIM_GRAPH=${cosimGraph}
        export MICROBLOSSOM_R5_COSIM_RTL=${cosimRtl}
        export MICROBLOSSOM_R5_COSIM_CONFIG='${builtins.toJSON cosimConfig}'
        export MICROBLOSSOM_R5_COSIM_CASES=${
          if corpusOnly then
            "0"
          else if isD3 then
            "1000"
          else
            "300"
        }
        export MICROBLOSSOM_R5_COSIM_RATE=${if isD3 then "0.03" else "0.003"}
        export MICROBLOSSOM_R5_COSIM_SEED=${if isD3 then "3" else "9"}
        export MICROBLOSSOM_R5_COSIM_OUT="$TMPDIR/cosim-out"
        mkdir -p "$MICROBLOSSOM_SIM_WORKDIR"
        cargo test --profile release --locked --lib${featureArgs} rtl_cosim -- \
          --ignored --nocapture 2>&1 | tee cosim.log
        grep -E '^MICROBLOSSOM_R5_COSIM_RTL_PARITY identical ' cosim.log >/dev/null
        grep -E '^MICROBLOSSOM_R5_COSIM .* mismatches=0 ' cosim.log >/dev/null
      '';
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out"
        cp cosim.log "$out/"
        cp -R "$TMPDIR/cosim-out"/. "$out/"
        printf '%s\n' '${builtins.toJSON cosimConfig}' > "$out/accelerator-config.json"
        sha256sum ${graphEntry.rtl}/share/microblossom/rtl/${spec.id}-v1/MicroBlossomBus.v \
          > "$out/rtl.sha256"
        verilator --version > "$out/verilator-version.txt"
      '';
      meta = {
        description = "R5 decoder against the ${outputPrefix} accelerator RTL in simulation";
        license = lib.licenses.mit;
        platforms = systems;
      };
    };

  circuitR5Applications = {
    circuit-level-d3 = mkCircuitR5ApplicationEntry { serviceKey = "circuit-level-d3"; };
    circuit-level-d9 = mkCircuitR5ApplicationEntry { serviceKey = "circuit-level-d9"; };
    circuit-level-d3-offloading = mkCircuitR5ApplicationEntry {
      serviceKey = "circuit-level-d3-offloading";
    };
    circuit-level-d9-offloading = mkCircuitR5ApplicationEntry {
      serviceKey = "circuit-level-d9-offloading";
    };
    # The same firmware and ABI; one more pipeline register in the
    # accelerator's offloading stages.
    circuit-level-d3-offloading-registered = mkCircuitR5ApplicationEntry {
      serviceKey = "circuit-level-d3-offloading";
      graphEntry = graphVariants."circuit-level-d3-offloading-registered";
      outputPrefix = "microblossom-circuit-level-d3-offloading-registered";
    };
    circuit-level-d9-offloading-registered = mkCircuitR5ApplicationEntry {
      serviceKey = "circuit-level-d9-offloading";
      graphEntry = graphVariants."circuit-level-d9-offloading-registered";
      outputPrefix = "microblossom-circuit-level-d9-offloading-registered";
    };
    stim-window-d5 = mkCircuitR5ApplicationEntry { serviceKey = "stim-window-d5"; };
    stim-whole-d5 = mkCircuitR5ApplicationEntry { serviceKey = "stim-whole-d5"; };
  };
in
{
  inherit
    coprocessorContractTemplate
    microblossomV80Floorplan
    d3QshellCoprocessorAppHwSource
    d3QshellCoprocessorApp
    circuitD9R5PhysicalContract
    circuitD9QshellCoprocessorAppHwSource
    circuitD9QshellCoprocessorAppRaw
    circuitD9QshellCoprocessorApp
    circuitD9QshellCoprocessorProject
    d3CoprocessorCompatibilityBundle
    d3V80R5App
    mkCircuitR5ApplicationEntry
    mkR5RtlCosim
    circuitR5Applications
    ;
}

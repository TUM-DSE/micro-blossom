# Flake checks.
q:
let
  inherit (q)
    bundleTestRevision
    coyote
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
  coyoteBridge = self.packages.${system}.microblossom-qshell-coyote-bridge;
  scala = self.packages.${system}.microblossom-scala;
  simRunner = self.packages.${system}.microblossom-d3-sim-runner;
  rtl = self.packages.${system}.microblossom-d3-rtl;
  qshellCore = self.packages.${system}.microblossom-d3-qshell-core;
  qshellAppHwSource = self.packages.${system}.microblossom-d3-qshell-app-hw-source;
  qshellXdbBridge = self.packages.${system}.microblossom-qshell-u280-xdb-bridge;
  qshellU280Simulation = self.packages.${system}.microblossom-d3-qshell-u280-sim;
  qshellAbiSource = qshell.lib.${system}.qshellAbiSource;
  qshellContractSource = qshell.lib.${system}.qshellContractSource;
  graphSpecs = import ../../nix/microblossom-graph-specs.nix;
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
    name:
    let
      missing = throw "missing R5 service case ${name}";
    in
    lib.findFirst (service: service.name == name) missing r5Services;
  mkR5ServiceModelCheck =
    service:
    let
      contractRoot = contractRootOf service;
      rustModelLibrary = service.rustModelLibrary;
      decoderFlags =
        if service.rustService then
          lib.concatStringsSep " " (
            [
              "-DMICROBLOSSOM_RUST_DECODER_LINKED=1"
              "-DMICROBLOSSOM_RUST_SOFTWARE_ACCELERATOR_LINKED=1"
              "-DMICROBLOSSOM_SERVICE_MODEL=1"
              "-I${service.rustArchive}/include"
            ]
            ++ lib.optional service.offloading "-DMICROBLOSSOM_OFFLOADING=1"
          )
        else
          "-DMICROBLOSSOM_TEST_SMOKE_DECODER=1";
      singletonTrace =
        {
          "true" = "operations=5 reads=4 writes=5";
          "false" = "operations=10 reads=6 writes=8";
        }
        .${lib.boolToString service.offloading};
      graph = "graph=${service.graphId}-v1";
      servicePass = lib.concatStringsSep " " [
        "MICROBLOSSOM_R5_SERVICE_PASS ${graph}"
        "request_beats=${toString service.requestBeats}"
        "response_beats=${toString service.responseBeats}"
        "storage_bytes=4096"
      ];
      storage = "request_storage_bytes=${
        toString (service.requestBeats * 64)
      } response_storage_bytes=4096";
      trace = "MICROBLOSSOM_R5_PRODUCTION_TRACE ${graph}";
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
          -I${coyote}/sw/firmware/coprocessor \
          -I${service.source} \
          -I${contractRoot} \
          ${service.source}/service.c ${service.source}/service_test.c \
          ${decoderLibrary} -o service-test
        ./service-test | tee service-test.log
        grep -F \
          '${servicePass}' \
          service-test.log >/dev/null
        grep -F \
          '${storage}' \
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
            '${trace} case=empty operations=0 reads=0 writes=0 correction_edges=0 weight=0' \
            service-test.log >/dev/null
          grep -F \
            '${trace} case=singleton-smoke ${singletonTrace} correction_edges=1 weight=12' \
            service-test.log >/dev/null
        ''}
        mkdir -p "$out"
        cp service-test.log "$out/"
        ${lib.optionalString service.rustService ''
          cp linked-symbols.txt "$out/"
        ''}
      '';
  generatorJar = "${scala}/share/java/microblossom.jar";
  contractRootOf =
    service:
    let
      graph = "${service.graphId}-v1";
    in
    "${service.contract}/share/microblossom/r5-service/${graph}";
  packages = self.packages.${system};
  graph = fixture: id: "${fixture}/share/microblossom/fixtures/${id}-v1/graph.json";
  # A ScalaTest suite of the generator on the circuit-level d3 and d9 graphs.
  scalaTest =
    name: suite:
    pkgs.runCommand "microblossom-${name}-check" {
      nativeBuildInputs = [
        pkgs.gnumake
        pkgs.jdk11
        pkgs.stdenv.cc
        verilator_5_014
      ];
      MICROBLOSSOM_CIRCUIT_D3_GRAPH = graph circuitD3Fixture "circuit-level-d3";
      MICROBLOSSOM_CIRCUIT_D9_GRAPH = graph circuitD9Fixture "circuit-level-d9";
    } "bash ${./scalatest.sh} ${generatorJar} microblossom.modules.${suite} $out";
in
{
  formatting = (treefmtEval system).config.build.check self;
  max-growable-reduction = scalaTest "max-growable-reduction" "MaxGrowableReductionTest";
  conflict-reduction = scalaTest "conflict-reduction" "ConflictReductionTest";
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
        export MICROBLOSSOM_CIRCUIT_D3_GRAPH=${graph circuitD3Fixture "circuit-level-d3"}
        export MICROBLOSSOM_CIRCUIT_D9_GRAPH=${graph circuitD9Fixture "circuit-level-d9"}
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
        bash ${./u280-xdb-d3.sh} ${qshellU280Simulation} \
          ${qshellXdbBridge}/bin/microblossom-qshell-u280-xdb-bridge
      '';

  qshell-coyote-bridge = pkgs.runCommand "microblossom-qshell-coyote-bridge-check" { } ''
    ${coyoteBridge}/bin/microblossom-qshell-coyote-bridge --self-test \
      | tee bridge.log
    grep -F 'MICROBLOSSOM_QSHELL_COYOTE_BRIDGE_PASS' bridge.log >/dev/null
    touch "$out"
  '';

  qshell-route-config = pkgs.runCommand "microblossom-qshell-route-config-check" { } ''
    cd "$TMPDIR"
    ${packages.microblossom-qshell-route-config}/bin/microblossom-qshell-route-config \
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
        checker=${../../src/qshell/tools/check_qshell_wire_fixture.py}
        PYTHONPATH=${../../src/qshell/host}:$PYTHONPATH python3 "$checker" \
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
    let
      check =
        service:
        let
          firmware = service.firmware.coyoteR5Firmware;
          environment = {
            NAME = service.name;
            TEMPLATE = "${../../src/qshell/contracts/microblossom-d3-coprocessor.template.json}";
            CONTRACT_ROOT = contractRootOf service;
            SCHEMA = "${qshellContractSource}/contracts/decoder-contract.schema.json";
            ABI_SPEC = "${qshellContractSource}/abi/qshell-abi.json";
            HOST_DIR = "${../../src/qshell/host}";
            BUNDLE_BUILDER = "${../../src/qshell/tools/build_coprocessor_bundle.py}";
            FIRMWARE_ABI = firmware.firmwareAbi;
            RUNTIME_IDENTITY = firmware.runtimeIdentity;
            GRAPH_SHA256 = service.graphSha256;
            ABI_ID = service.abiId;
            WRONG_ABI_ID = service.graphId + lib.optionalString (!service.offloading) "-offloading";
            REQUEST_PAYLOAD_BYTES = service.requestPayloadBytes;
            RESPONSE_PAYLOAD_BYTES = service.responsePayloadBytes;
            REQUEST_BEATS = service.requestBeats;
            RESPONSE_BEATS = service.responseBeats;
            MAX_PACKET_BEATS = lib.max service.requestBeats service.responseBeats;
            QSHELL_REVISION = v80R5QshellRevision;
            COYOTE_REVISION = v80R5CoyoteRevision;
            COYOTE_NIX_REVISION = v80R5CoyoteNixRevision;
            IMPLEMENTATION_REVISION = bundleTestRevision;
          };
          assignments = lib.mapAttrsToList (
            name: value: "${name}=${lib.escapeShellArg (toString value)}"
          ) environment;
        in
        "env ${lib.concatStringsSep " " assignments} bash ${./coprocessor-bundle.sh} $out\n";
    in
    pkgs.runCommand "microblossom-qshell-coprocessor-contract-check" {
      nativeBuildInputs = [
        pkgs.jq
        pkgs.python3Packages.jsonschema
      ];
    } ("mkdir -p $out\n" + lib.concatMapStrings check r5Services);

  r5-graph-package-contract =
    pkgs.runCommand "microblossom-r5-graph-package-contract" { nativeBuildInputs = [ pkgs.jq ]; }
      ''
        ${lib.concatMapStringsSep "\n" (
          service:
          let
            appSource = packages."${service.packagePrefix}-qshell-coprocessor-app-hw-source";
            contractRoot = contractRootOf service;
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
  # The R5 d9 hardware test's expected records: the RTL co-simulation's decodes
  # through the firmware's response builder, each a minimum-weight decode.
  r5-d9-hardware-test-expected = self.legacyPackages.${system}.hardwareTests.r5-d9.expected;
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
              inertAccelerator = ../../src/qshell/tests/inert_accelerator.py;
              packed =
                sha:
                let
                  bytes = builtins.genList (i: builtins.substring (2 * i) 2 sha) 32;
                in
                lib.concatStrings (lib.reverseList bytes);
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
              python ${inertAccelerator} "$hdl/MicroBlossomBus.v" > inert.sv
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
        microblossom-a72-circuit-level-d3-layer-fusion-sim-e2e --workdir "$TMPDIR/a72" \
          --skip-contract \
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

  # Every example and its images evaluate to derivations; nothing is built.
  examples-evaluate =
    let
      drvPath = package: builtins.unsafeDiscardOutputDependency package.drvPath;
      line =
        name: example:
        lib.concatStringsSep " " (
          [
            name
            (drvPath example)
          ]
          ++ map drvPath (lib.attrValues example.images)
        );
    in
    pkgs.writeText "microblossom-examples-evaluate" (
      lib.concatStringsSep "\n" (
        lib.mapAttrsToList line self.legacyPackages.${system}.examples
        ++ lib.mapAttrsToList (name: test: "${name} ${drvPath test}") (
          self.legacyPackages.${system}.hardwareTests
        )
      )
    );
}

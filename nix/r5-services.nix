# The R5 services: definitions, correction tables, Rust services, firmware
# entries and the window-service peers.
q:
let
  inherit (q)
    coyote
    crane
    craneDummySource
    craneLib
    doctor
    fenix
    graphMatrix
    graphSpecs
    graphTiming
    graphVariants
    inputs
    lib
    microblossomQshellProtocol
    microblossomScala
    pkgs
    r5CoyoteNix
    r5CoyoteTools
    r5CraneDummySource
    r5CraneLib
    r5PolicyPython
    r5RustSource
    r5RustTarget
    rustManifestSha256
    systems
    verilator_5_014
    ;

  missingGraphSpec = id: throw "missing MicroBlossom graph spec: ${id}";
  graphSpecById = id: lib.findFirst (spec: spec.id == id) (missingGraphSpec id) graphSpecs;

  packetBeats = bytes: builtins.div (bytes + 63) 64;
  rustServiceFileSha256 =
    name:
    let
      file = ../src/cpu/r5-service-rust + "/${name}";
    in
    builtins.hashFile "sha256" file;

  mkR5ServiceDefinition =
    {
      key,
      specId,
      outputPrefix,
      runnerBinary,
      maxDefects ? null,
      maxCorrectionEdges ? null,
      rustService ? false,
      rustArchiveSha256 ? null,
      linkMapOnly ? false,
      acceleratorVariant ? null,
      rpuDirect ? false,
    }:
    let
      spec = graphSpecById specId;
      graphEntry =
        if acceleratorVariant == null then
          graphMatrix.${specId}
        else
          graphVariants."${specId}-${acceleratorVariant}";
      offloading = acceleratorVariant != null && graphEntry.accelerator.supportOffloading;
      windowService = spec ? windowTable;
      effectiveMaxDefects =
        if maxDefects == null then spec.vertexNum - spec.virtualVertexNum else maxDefects;
      effectiveMaxCorrectionEdges =
        if maxCorrectionEdges == null then spec.edgeNum else maxCorrectionEdges;
      requestPayloadBytes = 40 + 2 * effectiveMaxDefects;
      responsePayloadBytes = 44 + 2 * effectiveMaxCorrectionEdges;
      requestPacketBytes = 48 + requestPayloadBytes;
      responsePacketBytes = 48 + responsePayloadBytes;
    in
    {
      inherit
        key
        spec
        outputPrefix
        runnerBinary
        effectiveMaxDefects
        effectiveMaxCorrectionEdges
        requestPayloadBytes
        responsePayloadBytes
        requestPacketBytes
        responsePacketBytes
        rustService
        rustArchiveSha256
        linkMapOnly
        graphEntry
        offloading
        rpuDirect
        windowService
        ;
      # Firmware and application MMIO ABI identity: the graph, plus the
      # accelerator variant whose hardware flags the firmware accepts.
      abiId = if acceleratorVariant == null then spec.id else "${spec.id}-${acceleratorVariant}";
      cargoFeatures = lib.optional offloading "offloading";
      requestBeats = packetBeats requestPacketBytes;
      responseBeats = packetBeats responsePacketBytes;
      legacyCompatible = maxDefects != null || maxCorrectionEdges != null;
    };

  r5ServiceDefinitions = lib.listToAttrs (
    map (definition: lib.nameValuePair definition.key definition) [
      (mkR5ServiceDefinition {
        key = "legacy-d3";
        specId = "code-capacity-repetition-d3";
        outputPrefix = "microblossom-d3";
        runnerBinary = "microblossom_d3_coprocessor";
        maxDefects = 4;
        maxCorrectionEdges = 2;
      })
      (mkR5ServiceDefinition {
        key = "circuit-level-d3";
        specId = "circuit-level-d3";
        outputPrefix = "microblossom-circuit-level-d3";
        runnerBinary = "microblossom_circuit_d3_coprocessor";
        rustService = true;
        rpuDirect = true;
        rustArchiveSha256 = "824107c461da17e7a1be3105f0a2ec0d23379eea1deac0a03f10376920f2ccd2";
      })
      (mkR5ServiceDefinition {
        key = "circuit-level-d9";
        specId = "circuit-level-d9";
        outputPrefix = "microblossom-circuit-level-d9";
        runnerBinary = "microblossom_circuit_d9_coprocessor";
        rustService = true;
        rpuDirect = true;
        rustArchiveSha256 = "9918a7368acc6c4b2ee96b0ae1750affff37c61159416aa15317c847f607b382";
      })
      (mkR5ServiceDefinition {
        key = "circuit-level-d3-offloading";
        specId = "circuit-level-d3";
        acceleratorVariant = "offloading";
        outputPrefix = "microblossom-circuit-level-d3-offloading";
        runnerBinary = "microblossom_circuit_d3_offloading_coprocessor";
        rustService = true;
        rustArchiveSha256 = "d3fd341cbbf8bba6363d2109d0077f7ee5a5435bca2ef48a33c6f5da97a03af9";
      })
      (mkR5ServiceDefinition {
        key = "circuit-level-d9-offloading";
        specId = "circuit-level-d9";
        acceleratorVariant = "offloading";
        outputPrefix = "microblossom-circuit-level-d9-offloading";
        runnerBinary = "microblossom_circuit_d9_offloading_coprocessor";
        rustService = true;
        rustArchiveSha256 = "a34001d77791fafff9502cc99e01c0d2384978052df26fd5a7d4207bdcf66251";
      })
      (mkR5ServiceDefinition {
        key = "stim-window-d5";
        specId = "stim-window-d5";
        outputPrefix = "microblossom-stim-window-d5";
        runnerBinary = "microblossom_stim_window_d5_coprocessor";
        rustService = true;
        rpuDirect = true;
      })
      (mkR5ServiceDefinition {
        key = "stim-whole-d5";
        specId = "stim-whole-d5";
        outputPrefix = "microblossom-stim-whole-d5";
        runnerBinary = "microblossom_stim_whole_d5_coprocessor";
        rustService = true;
        rpuDirect = true;
      })
      (mkR5ServiceDefinition {
        key = "circuit-level-d15-map-probe";
        specId = "circuit-level-d15";
        outputPrefix = "microblossom-circuit-level-d15-map-probe";
        runnerBinary = "microblossom_circuit_d15_map_probe";
        maxDefects = 1680;
        maxCorrectionEdges = 8835;
        rustService = true;
        linkMapOnly = true;
      })
    ]
  );

  mkR5CorrectionTable =
    name: definition:
    let
      graphContractRoot = lib.concatStrings [
        "${graphServiceContracts.${name}}/share/microblossom/r5-service"
        "/${definition.spec.id}-v1"
      ];
    in
    pkgs.runCommand "${definition.outputPrefix}-r5-correction-table-0.1.0"
      { nativeBuildInputs = [ pkgs.python3 ]; }
      ''
        mkdir -p "$out"
        python3 -I ${../src/cpu/r5-service-rust/tools/generate_correction_table.py} \
          ${graphContractRoot}/microblossom_graph.rs \
          "$out/microblossom_correction_table.bin" \
          --summary "$out/correction-table.json"
      '';

  mkR5RustService =
    name: definition:
    let
      graphContract = graphServiceContracts.${name};
      graphContractRoot = "${graphContract}/share/microblossom/r5-service/${definition.spec.id}-v1";
      graphModule = "${graphContractRoot}/microblossom_graph.rs";
      expectedArchiveSha256 =
        if definition.rustArchiveSha256 == null then "" else definition.rustArchiveSha256;
      archiveBuildIdentity = builtins.hashString "sha256" (
        lib.concatStringsSep "\n" (
          [
            "microblossom-r5-rust-service-archive-v3"
            "features=default-disabled,service-model-forbidden"
            "undefined-allowlist=fmaxl,logbl,scalbnl"
            r5RustTarget
            "nightly-2023-11-16"
            rustManifestSha256
            fenix.rev
            crane.rev
            definition.spec.id
            definition.spec.graphSha256
            (toString definition.spec.vertexNum)
            (toString definition.spec.edgeNum)
            (toString definition.effectiveMaxDefects)
            (toString definition.effectiveMaxCorrectionEdges)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/Cargo.toml)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/Cargo.lock)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/rust-toolchain.toml)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/src/lib.rs)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/src/materializer.rs)
            (builtins.hashFile "sha256" ../src/cpu/r5-service-rust/src/correction_table.rs)
            (rustServiceFileSha256 "tools/generate_correction_table.py")
            (builtins.hashString "sha256" (toString r5RustSource))
            (rustServiceFileSha256 "include/microblossom_rust_service.h")
            (builtins.hashFile "sha256" ../src/cpu/r5-service/check_r5_binary.py)
            (builtins.hashFile "sha256" ../src/qshell/tools/build_graph_service_contract.py)
          ]
          ++ map (feature: "cargo-feature=${feature}") definition.cargoFeatures
        )
      );
      featureArgs = lib.optionalString (
        definition.cargoFeatures != [ ]
      ) " --features ${lib.concatStringsSep "," definition.cargoFeatures}";
    in
    assert definition.rustService;
    r5CraneLib.buildPackage {
      pname = "${definition.outputPrefix}-r5-rust-service";
      version = "0.1.0";
      src = r5RustSource;
      cargoLock = ../src/cpu/r5-service-rust/Cargo.lock;
      strictDeps = true;
      postUnpack = ''
        sourceRoot="$sourceRoot/src/cpu/r5-service-rust"
      '';
      nativeBuildInputs = [
        r5CoyoteTools.armr5
        pkgs.jq
        r5PolicyPython
      ];
      COYOTE_NIX_XILINX_VERSION = r5PlatformContract.xilinxVersion;
      # The Arm R5 toolchain wrappers run inside the site's Xilinx shell.
      FPGA_NIX_XILINX_SHELL = "${doctor.xilinxShell}/bin/xilinx-shell";
      CARGO_BUILD_TARGET = r5RustTarget;
      CARGO_TARGET_ARMV7R_NONE_EABI_LINKER = "armr5-none-eabi-gcc";
      CARGO_INCREMENTAL = "0";
      SOURCE_DATE_EPOCH = "1";
      MICROBLOSSOM_R5_GRAPH_MODULE = graphModule;
      MICROBLOSSOM_R5_CORRECTION_TABLE = r5CorrectionTableBlob name definition;
      RUSTFLAGS = lib.concatStringsSep " " [
        "-C target-cpu=cortex-r5"
        "-C target-feature=+thumb-mode"
        "-C force-unwind-tables=no"
        "-C relocation-model=static"
        "-C code-model=small"
        "-C debuginfo=0"
        "-Z emit-stack-sizes"
        "--remap-path-prefix=${r5RustSource}=."
      ];
      cargoExtraArgs = "--locked --lib --no-default-features${featureArgs}";
      dummyrs = r5CraneDummySource;
      dummyBuildrs = craneDummySource;
      doCheck = false;
      doInstallCargoArtifacts = false;
      dontStrip = true;
      installPhaseCommand = ''
        raw_archive=target/${r5RustTarget}/release/libmicroblossom_r5_service.a
        archive=libmicroblossom_r5_service.a
        test -s "$raw_archive"

        rustc --version --verbose > rustc-version.txt
        rustc -Z unstable-options --print target-spec-json \
          --target ${r5RustTarget} > target-spec.json
        rustc --print cfg --target ${r5RustTarget} | LC_ALL=C sort > target-cfg.txt
        jq -e '
          .["is-builtin"] == true and
          .["llvm-target"] == "armv7r-none-eabi" and
          .abi == "eabi" and
          .arch == "arm" and
          .["target-pointer-width"] == "32" and
          .["panic-strategy"] == "abort" and
          .["relocation-model"] == "static"
        ' target-spec.json >/dev/null
        grep -Fx 'target_abi="eabi"' target-cfg.txt >/dev/null
        grep -Fx 'target_arch="arm"' target-cfg.txt >/dev/null
        grep -Fx 'target_endian="little"' target-cfg.txt >/dev/null
        grep -Fx 'target_feature="rclass"' target-cfg.txt >/dev/null
        grep -Fx 'target_os="none"' target-cfg.txt >/dev/null
        grep -Fx 'target_pointer_width="32"' target-cfg.txt >/dev/null
        if grep -E 'target_feature="(neon|vfp[^" ]*)"' target-cfg.txt; then
          echo 'armv7r-none-eabi unexpectedly enables a hardware-float feature' >&2
          exit 1
        fi

        ${r5PolicyPython}/bin/python ${../src/cpu/r5-service/check_r5_binary.py} \
          --kind archive --input "$raw_archive" --allow-cantunwind \
          --allow-undefined fmaxl --allow-undefined logbl \
          --allow-undefined scalbnl \
          --require-function microblossom_rust_service_decode \
          --require-object microblossom_rust_service_contract \
          --output raw-archive-policy.json
        armr5-none-eabi-readelf -h -S -A "$raw_archive" > raw-readelf.txt
        armr5-none-eabi-objcopy \
          '--remove-section=.ARM.exidx*' '--remove-section=.ARM.extab*' \
          "$raw_archive" "$archive"
        ${r5PolicyPython}/bin/python ${../src/cpu/r5-service/check_r5_binary.py} \
          --kind archive --input "$archive" \
          --allow-undefined fmaxl --allow-undefined logbl \
          --allow-undefined scalbnl \
          --require-function microblossom_rust_service_decode \
          --require-object microblossom_rust_service_contract \
          --output archive-policy.json
        armr5-none-eabi-ar t "$archive" > archive-members.txt
        armr5-none-eabi-readelf -h -S -A "$archive" > readelf.txt
        armr5-none-eabi-nm -A -g "$archive" > symbols.txt
        armr5-none-eabi-nm -A -u "$archive" > undefined-symbols.txt
        armr5-none-eabi-size -A "$archive" > size.txt
        armr5-none-eabi-objdump -d "$archive" > disassembly.txt
        ${pkgs.llvmPackages.llvm}/bin/llvm-readobj --stack-sizes "$archive" \
          > rust-stack-sizes.txt
        grep -F 'microblossom_rust_service_decode' symbols.txt >/dev/null
        if grep -E \
          'microblossom_rust_software_accelerator_|fusion_blossom|dual_module_comb' \
          symbols.txt; then
          echo 'target archive contains a test-only service-model symbol' >&2
          exit 1
        fi
        grep -E 'Tag_CPU_arch_profile:[[:space:]]+Realtime' readelf.txt >/dev/null
        grep -E 'Tag_CPU_arch:[[:space:]]+v7' readelf.txt >/dev/null
        if grep -E 'Tag_ABI_VFP_args:.*VFP registers' readelf.txt; then
          echo 'Rust archive uses the hard-float parameter ABI' >&2
          exit 1
        fi

        archive_sha256="$(sha256sum "$archive" | cut -d' ' -f1)"
        expected_archive_sha256='${expectedArchiveSha256}'
        if [ -n "$expected_archive_sha256" ]; then
          if [ "$archive_sha256" != "$expected_archive_sha256" ]; then
            echo "R5 archive integrity mismatch: expected $expected_archive_sha256," \
              "built $archive_sha256" >&2
            exit 1
          fi
        fi

        mkdir -p "$out/lib" "$out/include" "$out/analysis" "$out/metadata" \
          "$out/share/microblossom/r5-service"
        cp "$archive" "$out/lib/"
        cp ${../src/cpu/r5-service-rust/include/microblossom_rust_service.h} \
          "$out/include/microblossom_rust_service.h"
        cp ${graphModule} \
          "$out/share/microblossom/r5-service/microblossom_graph.rs"
        cp archive-members.txt archive-policy.json disassembly.txt raw-archive-policy.json \
          raw-readelf.txt readelf.txt rustc-version.txt rust-stack-sizes.txt \
          size.txt symbols.txt target-cfg.txt target-spec.json \
          undefined-symbols.txt "$out/analysis/"
        printf '%s\n' "$archive_sha256" > "$out/metadata/archive-sha256"
        printf '%s\n' '${archiveBuildIdentity}' > "$out/metadata/build-identity"
        jq -n \
          --arg api 'microblossom.r5-rust-service/v1' \
          --arg graphId '${definition.spec.id}' \
          --arg graphSha256 '${definition.spec.graphSha256}' \
          --arg target '${r5RustTarget}' \
          --arg toolchain 'nightly-2023-11-16' \
          --arg archive 'lib/libmicroblossom_r5_service.a' \
          --arg archiveSha256 "$archive_sha256" \
          --arg buildIdentity '${archiveBuildIdentity}' \
          --argjson vertexCount ${toString definition.spec.vertexNum} \
          --argjson edgeCount ${toString definition.spec.edgeNum} \
          --argjson maxDefects ${toString definition.effectiveMaxDefects} \
          --argjson maxCorrectionEdges ${toString definition.effectiveMaxCorrectionEdges} \
          --argjson vertexBits "$(jq -er '.graph.vertexBits' \
            ${graphContractRoot}/graph-service-contract.json)" \
          --argjson nodeCapacity "$(jq -er '.graph.nodeCapacity' \
            ${graphContractRoot}/graph-service-contract.json)" \
          --argjson graphRodataBytes "$(jq -er '.graph.materializer.rodataBytes' \
            ${graphContractRoot}/graph-service-contract.json)" \
          --argjson materializerWorkspaceBytes "$(jq -er \
            '.graph.materializer.projectedWorkspaceBytes' \
            ${graphContractRoot}/graph-service-contract.json)" \
          --argjson features '${builtins.toJSON definition.cargoFeatures}' \
          '{api:$api, graphId:$graphId, graphSha256:$graphSha256,
            target:$target, toolchain:$toolchain, archive:$archive,
            archiveSha256:$archiveSha256, buildIdentity:$buildIdentity,
            vertexCount:$vertexCount, edgeCount:$edgeCount,
            vertexBits:$vertexBits, nodeCapacity:$nodeCapacity,
            maxDefects:$maxDefects, maxCorrectionEdges:$maxCorrectionEdges,
            materializer:{algorithm:"bounded-csr-dijkstra-xor-edge-bitmap",
              graphRodataBytes:$graphRodataBytes,
              projectedWorkspaceBytes:$materializerWorkspaceBytes},
            features:$features, defaultFeatures:false, serviceModel:false,
            stackFrames:{path:"analysis/rust-stack-sizes.txt",
              scope:"compiler-emitted-fixed-frames-only"},
            allocator:false, unwind:false, panic:"abort"}' \
          > "$out/metadata/rust-service.json"
        (cd "$out" && find analysis include lib metadata share -type f \
          ! -name artifacts.sha256 -print0 | sort -z | xargs -0 sha256sum) \
          > "$out/metadata/artifacts.sha256"
      '';
      passthru.microblossomR5RustService = {
        api = "microblossom.r5-rust-service/v1";
        target = r5RustTarget;
        toolchain = "nightly-2023-11-16";
        inherit archiveBuildIdentity;
        archiveSha256 = definition.rustArchiveSha256;
        archive = "lib/libmicroblossom_r5_service.a";
        header = "include/microblossom_rust_service.h";
        graphModule = "share/microblossom/r5-service/microblossom_graph.rs";
      };
      meta = {
        description = "Graph-bound no-std soft-float R5 service archive";
        license = lib.licenses.mit;
        platforms = systems;
      };
    };

  r5CorrectionTableBlob =
    name: definition: "${mkR5CorrectionTable name definition}/microblossom_correction_table.bin";

  r5RustServices = lib.mapAttrs mkR5RustService (
    lib.filterAttrs (_name: definition: definition.rustService) r5ServiceDefinitions
  );

  mkR5RustMaterializerTest =
    name: definition:
    let
      graphContract = graphServiceContracts.${name};
      graphContractRoot = "${graphContract}/share/microblossom/r5-service/${definition.spec.id}-v1";
      graphModule = "${graphContractRoot}/microblossom_graph.rs";
      rtlRoot = "${definition.graphEntry.rtl}/share/microblossom/rtl/${definition.spec.id}-v1";
      expectedCases = if definition.spec.id == "circuit-level-d3" then 7 else 6;
      featureArgs = lib.optionalString (
        definition.cargoFeatures != [ ]
      ) " --features ${lib.concatStringsSep "," definition.cargoFeatures}";
    in
    craneLib.mkCargoDerivation {
      pname = "${definition.outputPrefix}-r5-rust-materializer-test";
      version = "0.1.0";
      src = r5RustSource;
      cargoLock = ../src/cpu/r5-service-rust/Cargo.lock;
      cargoArtifacts = null;
      strictDeps = true;
      nativeBuildInputs = [ pkgs.python3 ];
      postUnpack = ''
        sourceRoot="$sourceRoot/src/cpu/r5-service-rust"
      '';
      MICROBLOSSOM_R5_GRAPH_MODULE = graphModule;
      MICROBLOSSOM_R5_CORRECTION_TABLE = r5CorrectionTableBlob name definition;
      MICROBLOSSOM_SKIP_CBINDGEN = "1";
      RUSTFLAGS = "--remap-path-prefix=${r5RustSource}=.";
      buildPhaseCargoCommand = ''
        export MICROBLOSSOM_R5_ACTUAL_HARDWARE_INFO_WORD_1="$(${pkgs.python3}/bin/python3 - \
          ${rtlRoot}/MicroBlossomBus.v <<'PY'
        import re
        import sys
        from pathlib import Path

        rtl = Path(sys.argv[1]).read_text()
        fields = re.search(
            r"assign _zz_rawFactory_readRsp_data_2 = "
            r"\{\{\{\{\{8'h([0-9a-fA-F]{2}),configurationBits\},"
            r"8'h([0-9a-fA-F]{2})\},8'h([0-9a-fA-F]{2})\},"
            r"8'h([0-9a-fA-F]{2})\},8'h([0-9a-fA-F]{2})\};",
            rtl,
        )
        assert fields is not None, "generated hardware-info word 1 was not found"
        layer_count, instruction_depth, weight_bits, vertex_bits, conflicts = (
            int(value, 16) for value in fields.groups()
        )
        flag_assignments = re.findall(
            r"zz_configurationBits\[([0-9]+)\] = 1'b([01]);", rtl
        )
        assert len(flag_assignments) == 7
        flags = sum(int(value) << int(index) for index, value in flag_assignments)
        word = (
            conflicts
            | (vertex_bits << 8)
            | (weight_bits << 16)
            | (instruction_depth << 24)
            | (flags << 32)
            | (layer_count << 48)
        )
        print(f"{word:016x}")
        PY
        )"
        printf '%s\n' "$MICROBLOSSOM_R5_ACTUAL_HARDWARE_INFO_WORD_1" \
          > actual-hardware-info-word-1.txt
        cargo test --profile release --locked --lib${featureArgs} --no-run
      '';
      doCheck = true;
      checkPhaseCargoCommand = ''
        cargo test --profile release --locked --lib${featureArgs} -- --nocapture 2>&1 \
          | tee materializer-test.log
        materializer_pass='MICROBLOSSOM_R5_MATERIALIZER_PASS graph=${definition.spec.id}-v1'
        grep -F "$materializer_pass cases=${toString expectedCases}" \
          materializer-test.log >/dev/null
        identity_pass="MICROBLOSSOM_R5_HARDWARE_IDENTITY_PASS graph=${definition.spec.id}-v1"
        identity_pass+=" word_1=0x$MICROBLOSSOM_R5_ACTUAL_HARDWARE_INFO_WORD_1 layers="
        grep -F "$identity_pass" \
          materializer-test.log >/dev/null
        ${lib.optionalString definition.offloading ''
          prematch_pass='^MICROBLOSSOM_R5_PREMATCH_MODEL_PASS graph=${definition.spec.id}-v1'
          grep -E "$prematch_pass"' .* equal_weight=0$' \
            materializer-test.log >/dev/null
        ''}
      '';
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out"
        cp actual-hardware-info-word-1.txt materializer-test.log "$out/"
        cp ${graphModule} "$out/microblossom_graph.rs"
      '';
      meta = {
        description = lib.concatStrings [
          "Native fixed-capacity correction materializer test"
          " for ${definition.spec.id}"
        ];
        license = lib.licenses.mit;
        platforms = systems;
      };
    };

  r5RustMaterializerTests = lib.mapAttrs mkR5RustMaterializerTest (
    lib.filterAttrs (_name: definition: definition.rustService) r5ServiceDefinitions
  );

  mkR5RustServiceModelLibrary =
    name: definition:
    let
      graphContract = graphServiceContracts.${name};
      graphContractRoot = "${graphContract}/share/microblossom/r5-service/${definition.spec.id}-v1";
      graphModule = "${graphContractRoot}/microblossom_graph.rs";
    in
    craneLib.mkCargoDerivation {
      pname = "${definition.outputPrefix}-r5-rust-service-model-library";
      version = "0.1.0";
      src = r5RustSource;
      cargoLock = ../src/cpu/r5-service-rust/Cargo.lock;
      cargoArtifacts = null;
      strictDeps = true;
      postUnpack = ''
        sourceRoot="$sourceRoot/src/cpu/r5-service-rust"
      '';
      MICROBLOSSOM_R5_GRAPH_MODULE = graphModule;
      MICROBLOSSOM_R5_CORRECTION_TABLE = r5CorrectionTableBlob name definition;
      MICROBLOSSOM_SKIP_CBINDGEN = "1";
      RUSTFLAGS = "--remap-path-prefix=${r5RustSource}=.";
      buildPhaseCargoCommand = "cargo build --profile release --locked --lib --features ${
        lib.concatStringsSep "," ([ "service-model" ] ++ definition.cargoFeatures)
      }";
      doCheck = false;
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        mkdir -p "$out/lib"
        cp target/release/libmicroblossom_r5_service.a "$out/lib/"
      '';
      meta = {
        description = lib.concatStrings [
          "Native production service plus software accelerator model"
          " for ${definition.spec.id}"
        ];
        license = lib.licenses.mit;
        platforms = systems;
      };
    };

  r5RustServiceModelLibraries = lib.mapAttrs mkR5RustServiceModelLibrary (
    lib.filterAttrs (_name: definition: definition.rustService) r5ServiceDefinitions
  );

  mkGraphServiceContract =
    definition:
    let
      fixture = graphMatrix.${definition.spec.id}.fixture;
      fixtureRoot = "${fixture}/share/microblossom/fixtures/${definition.spec.id}-v1";
      capacityArguments =
        lib.optionals definition.legacyCompatible [
          "--max-defects ${toString definition.effectiveMaxDefects}"
          "--max-correction-edges ${toString definition.effectiveMaxCorrectionEdges}"
        ]
        ++ lib.optional definition.linkMapOnly "--link-map-only"
        ++ lib.optional definition.windowService "--components";
    in
    pkgs.runCommand "${definition.outputPrefix}-r5-service-contract"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.python3
        ];
        passthru = {
          inherit (definition)
            requestPayloadBytes
            responsePayloadBytes
            requestPacketBytes
            responsePacketBytes
            requestBeats
            responseBeats
            ;
          graphSha256 = definition.spec.graphSha256;
          graphId = definition.spec.id;
          maxPacketBeats = lib.max definition.requestBeats definition.responseBeats;
        };
      }
      ''
        root="$out/share/microblossom/r5-service/${definition.spec.id}-v1"
        python3 ${../src/qshell/tools/build_graph_service_contract.py} \
          --graph ${fixtureRoot}/graph.json \
          --manifest ${fixtureRoot}/manifest.json \
          --output "$root" \
          ${lib.concatStringsSep " \\\n                  " capacityArguments}
        contract="$root/graph-service-contract.json"
        header="$root/microblossom_graph_contract.h"
        rust_module="$root/microblossom_graph.rs"
        test -s "$contract"
        test -s "$header"
        test -s "$rust_module"
        test "$(jq -er '.graph.sha256' "$contract")" = ${definition.spec.graphSha256}
        test "$(jq -er '.graph.vertexCount' "$contract")" = ${toString definition.spec.vertexNum}
        test "$(jq -er '.graph.edgeCount' "$contract")" = ${toString definition.spec.edgeNum}
        test "$(jq -er '.graph.virtualVertexCount' "$contract")" = \
          ${toString definition.spec.virtualVertexNum}
        test "$(jq -er '.protocol.request.packetBytes' "$contract")" = \
          ${toString definition.requestPacketBytes}
        test "$(jq -er '.protocol.response.packetBytes' "$contract")" = \
          ${toString definition.responsePacketBytes}
        test "$(jq -er '.protocol.request.beats' "$contract")" = ${toString definition.requestBeats}
        test "$(jq -er '.protocol.response.beats' "$contract")" = \
          ${toString definition.responseBeats}
        ${lib.optionalString definition.windowService ''
          python3 ${../src/qshell/tools/build_window_service_table.py} \
            --graph ${fixtureRoot}/graph.json \
            --window-table ${fixtureRoot}/window-table.json \
            --output "$root/microblossom_window_table.h"
        ''}
        ${lib.optionalString definition.linkMapOnly ''
          test "$(jq -er '.buildQualification' "$contract")" = map-only-nondeployable
        ''}
        python3 - ${fixtureRoot}/graph.json "$contract" "$header" "$rust_module" <<'PY'
        import json
        import re
        import sys

        graph = json.load(open(sys.argv[1], encoding="utf-8"))
        contract = json.load(open(sys.argv[2], encoding="utf-8"))
        header = open(sys.argv[3], encoding="utf-8").read()
        rust_module = open(sys.argv[4], encoding="utf-8").read()
        if contract.get("buildQualification") == "map-only-nondeployable":
            assert contract["runtimePacketCompatible"] is False
            assert contract["protocol"]["storageBytes"] == 4096
            assert contract["protocol"]["request"]["maxItems"] == 1680
            assert contract["protocol"]["response"]["maxItems"] == 8835
            assert '#[link_section = ".microblossom_graph_rodata"]' in rust_module
            assert "assert!(RESPONSE_PACKET_BYTES <= PACKET_STORAGE_BYTES)" not in rust_module
        else:
            assert contract.get("runtimePacketCompatible", True) is True
        bitmap = bytearray((graph["vertex_num"] + 7) // 8)
        for vertex in graph["virtual_vertices"]:
            bitmap[vertex // 8] |= 1 << (vertex % 8)
        assert contract["graph"]["virtualVertices"] == graph["virtual_vertices"]
        assert contract["graph"]["virtualVertexBitmapHex"] == bitmap.hex()
        layer_fusion = graph.get("layer_fusion")
        num_layers = 0 if layer_fusion is None else layer_fusion["num_layers"]
        assert contract["graph"]["numLayers"] == num_layers
        assert f"#define MICROBLOSSOM_GRAPH_NUM_LAYERS UINT8_C({num_layers})" in header
        assert f"pub const NUM_LAYERS: u8 = {num_layers};" in rust_module
        initializer = re.search(
            r"microblossom_virtual_vertex_bitmap\[[0-9]+\] = \{([^}]*)\}",
            header,
        )
        assert initializer is not None
        header_bitmap = bytes(
            int(value, 16)
            for value in re.findall(r"UINT8_C\(0x([0-9a-f]{2})\)", initializer.group(1))
        )
        assert header_bitmap == bitmap
        vertex_bits = max(5, (2 * graph["vertex_num"] - 1).bit_length())
        assert contract["graph"]["vertexBits"] == vertex_bits
        assert contract["graph"]["nodeCapacity"] == 1 << vertex_bits
        assert contract["graph"]["defectNodeCapacity"] == 1 << (vertex_bits - 1)
        assert contract["graph"]["materializer"]["arcCount"] == 2 * len(graph["weighted_edges"])
        assert f'pub const GRAPH_SHA256: &str = "{contract["graph"]["sha256"]}";' in rust_module
        assert f"pub const VERTEX_BITS: usize = {vertex_bits};" in rust_module
        assert "pub static WEIGHTED_EDGES" in rust_module
        assert "pub static CSR_ROW_OFFSETS" in rust_module
        assert "pub static CSR_EDGE_INDICES" in rust_module
        PY
      '';

  graphServiceContracts = lib.mapAttrs (
    _name: definition: mkGraphServiceContract definition
  ) r5ServiceDefinitions;

  r5PlatformContract = {
    api = "coyote.v80-r5-platform/v1";
    xilinxVersion = doctor.boards.v80.xilinxVersion;
    processor = "psv_cortexr5_0";
    core = "r5-0";
    hardwareContractSha256 = builtins.hashFile "sha256" (
      coyote + "/scripts/v80-r5-platform-export.cmake.in"
    );
    entry = "0x00000000";
    atcm = {
      base = "0x00000000";
      bytes = "0x00010000";
    };
    btcm = {
      base = "0x00020000";
      bytes = "0x00010000";
    };
    readOnlyData = {
      section = ".correction_table";
      base = "0xfffc0000";
      bytes = "0x00040000";
    };
    scratch = {
      base = "0x80000000";
      bytes = "0x00001000";
    };
    bootState = {
      coldResetRequired = true;
      armExceptions = true;
      littleEndian = true;
      cachesDisabled = true;
      delayedHandoff = true;
      warmRehandoffSupported = false;
      tcmEcc = "platform-managed-unverified";
    };
    vectorsBytes = 32;
    statusAddress = "0x00020000";
    statusBytes = 64;
    requiredSymbols = [
      "_start"
      "r5_main"
      "r5_exception_trap"
      "r5_internal_trap"
    ];
    absoluteSymbols = {
      __stack_floor = "0x0002c800";
      __svc_stack_top = "0x0002f800";
      __abt_stack_top = "0x0002fa00";
      __und_stack_top = "0x0002fc00";
      __irq_stack_top = "0x0002fe00";
      __fiq_stack_top = "0x00030000";
    };
  };

  r5ServiceIdentityFiles = [
    ../src/cpu/r5-service/Makefile
    ../src/cpu/r5-service/check_r5_binary.py
    ../src/cpu/r5-service/linker.ld
    ../src/cpu/r5-service/service.c
    ../src/cpu/r5-service/service.h
    ../src/cpu/r5-service/qshell_abi_generated.h
    ../src/cpu/r5-service/microblossom_schema.h
    ../src/cpu/r5-service/startup.S
    ../src/qshell/tools/build_graph_service_contract.py
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider.c"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider.h"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_internal.h"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_platform.h"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_protocol.h"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_transport_r5.c"
  ]
  ++ lib.optionals r5ProviderHasResume [
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_transport_r5_resume.S"
    "${r5ProviderRoot}/sw/firmware/coprocessor/provider_transport_r5_resume.h"
  ];

  # Provider firmware source for the R5 service firmware.
  r5ProviderRoot = coyote;

  # The provider's recovery of reads failed closed across a transport-epoch step (a host
  # bind), where the provider source has it: the firmware is built with
  # PROVIDER_RESUME_EPOCH_SLVERR=1 (src/cpu/r5-service/Makefile).
  r5ProviderHasResume = builtins.pathExists (
    r5ProviderRoot + "/sw/firmware/coprocessor/provider_transport_r5_resume.S"
  );

  # Packets move by the provider's PL mover; no transport flags.
  r5ProviderFlags = "";

  mkR5FirmwareEntry =
    name: definition:
    let
      graphContract = graphServiceContracts.${name};
      contractRoot = "${graphContract}/share/microblossom/r5-service/${definition.spec.id}-v1";
      rustService = if definition.rustService then r5RustServices.${name} else null;
      runtimeIdentity = builtins.hashString "sha256" (
        lib.concatStringsSep "\n" (
          [
            "microblossom-graph-r5-service-runtime-v1"
            definition.spec.graphSha256
            (builtins.toJSON {
              inherit (definition)
                effectiveMaxDefects
                effectiveMaxCorrectionEdges
                requestPacketBytes
                responsePacketBytes
                requestBeats
                responseBeats
                linkMapOnly
                ;
            })
            (builtins.toJSON r5PlatformContract)
          ]
          ++ lib.optional definition.rpuDirect "microblossom-rpu-direct-v1"
          ++ lib.optionals definition.windowService [
            "microblossom-window-service-v1"
            (builtins.hashFile "sha256" definition.spec.windowTable)
            (builtins.hashFile "sha256" ../src/qshell/tools/build_window_service_table.py)
          ]
          ++ [ "provider-flags ${r5ProviderFlags}" ]
          ++ lib.optionals definition.linkMapOnly [
            (builtins.hashFile "sha256" ../src/cpu/r5-service/linker.d15-map-only.ld)
          ]
          ++ lib.optionals (rustService != null) [
            "microblossom-r5-rust-service-staticlib"
            rustService.microblossomR5RustService.archiveBuildIdentity
            (
              if definition.rustArchiveSha256 == null then
                "archive-sha256-pending"
              else
                definition.rustArchiveSha256
            )
          ]
          ++ map (path: builtins.hashFile "sha256" path) r5ServiceIdentityFiles
        )
      );
      identityFlags = lib.concatStringsSep " " (
        lib.genList (
          index:
          "-DCYT_PROVIDER_IDENTITY_WORD_${toString index}=0x${
            builtins.substring (index * 8) 8 runtimeIdentity
          }"
        ) 8
      );
      source = pkgs.runCommand "${definition.outputPrefix}-r5-service-source" { } ''
        mkdir -p "$out/coyote/sw/firmware" "$out/metadata"
        cp -r ${../src/cpu/r5-service}/. "$out/"
        cp ${contractRoot}/microblossom_graph_contract.h "$out/"
        ${lib.optionalString definition.windowService ''
          cp ${contractRoot}/microblossom_window_table.h "$out/"
        ''}
        cp ${contractRoot}/microblossom_graph.rs "$out/metadata/"
        cp ${contractRoot}/graph-service-contract.json "$out/metadata/"
        cp -r ${r5ProviderRoot}/sw/firmware/coprocessor "$out/coyote/sw/firmware/"
        ${lib.optionalString (rustService != null) ''
          mkdir -p "$out/rust-service"
          cp ${rustService}/lib/libmicroblossom_r5_service.a \
            "$out/rust-service/"
          cp ${rustService}/include/microblossom_rust_service.h "$out/"
          cp ${rustService}/metadata/rust-service.json \
            "$out/metadata/rust-service.json"
        ''}
      '';
      firmwareAbi = "microblossom-${definition.abiId}-coprocessor-v1";
      decodeFunction =
        "microblossom_rust_service_decode" + lib.optionalString definition.windowService "_zeroed";
      firmwareBase = r5CoyoteNix.lib.mkCoyoteR5FirmwarePackage {
        inherit pkgs;
        tools = r5CoyoteTools;
        pname = "${definition.outputPrefix}-r5-service-firmware";
        src = source;
        platformContract = r5PlatformContract;
        inherit firmwareAbi runtimeIdentity;
        extraMakeFlags = [
          "COYOTE_ROOT=./coyote"
          (lib.concatStrings [
            "EXTRA_CFLAGS=${identityFlags}"
            (lib.optionalString (rustService != null) " -DMICROBLOSSOM_PRODUCTION_FIRMWARE=1")
            (lib.optionalString definition.windowService " -DMICROBLOSSOM_WINDOW_SERVICE=1")
            " ${r5ProviderFlags}"
          ])
        ]
        ++ lib.optionals (rustService != null) [
          "RUST_SERVICE_ARCHIVE=rust-service/libmicroblossom_r5_service.a"
        ]
        ++ lib.optional definition.rpuDirect "RPU_DIRECT=1"
        ++ lib.optional r5ProviderHasResume "PROVIDER_RESUME_EPOCH_SLVERR=1"
        # The offloading images need the smaller C code to fit ATCM.
        ++ lib.optional (!definition.offloading) "SERVICE_SPEED=1";
        # The Arm R5 toolchain wrappers run inside the site's Xilinx shell.
        extraAttrs = {
          FPGA_NIX_XILINX_SHELL = "${doctor.xilinxShell}/bin/xilinx-shell";
        }
        // lib.optionalAttrs (rustService != null) {
          postCheck = ''
            python3 check_r5_binary.py \
              --kind elf --input build/r5.elf \
              --require-function ${decodeFunction} \
              --require-object microblossom_rust_service_contract \
              --output r5-binary-policy.json
            grep -F 'rust-service/libmicroblossom_r5_service.a' build/r5.map >/dev/null
            armr5-none-eabi-nm -a build/r5.elf > final-symbols.txt
            if grep -E \
              'microblossom_rust_software_accelerator_|fusion_blossom|dual_module_comb' \
              final-symbols.txt; then
              echo 'target ELF contains a test-only service-model symbol' >&2
              exit 1
            fi
          '';
          postInstall = ''
            cp r5-binary-policy.json "$out/metadata/binary-policy.json"
            cp final-symbols.txt "$out/analysis/final-symbols.txt"
            mkdir -p "$out/analysis/c-stack-usage"
            cp build/*.su "$out/analysis/c-stack-usage/"
            cp metadata/rust-service.json "$out/metadata/rust-service.json"
            archive_sha256="$(sha256sum \
              rust-service/libmicroblossom_r5_service.a | cut -d' ' -f1)"
            recorded_archive_sha256="$(jq -er '.archiveSha256' \
              metadata/rust-service.json)"
            test "$archive_sha256" = "$recorded_archive_sha256"
            jq --arg archiveSha256 "$archive_sha256" \
              --arg archiveBuildIdentity \
                '${rustService.microblossomR5RustService.archiveBuildIdentity}' \
              --arg target '${r5RustTarget}' \
              '. + {rustService: {
                api: "microblossom.r5-rust-service/v1",
                target: $target,
                archiveSha256: $archiveSha256,
                archiveBuildIdentity: $archiveBuildIdentity,
                decodeEnabled: true
              }}' \
              "$out/metadata/firmware.json" > "$out/metadata/firmware.json.tmp"
            mv "$out/metadata/firmware.json.tmp" "$out/metadata/firmware.json"
            (cd "$out" && find firmware analysis metadata -type f \
              ! -name artifacts.sha256 -print0 | sort -z | xargs -0 sha256sum) \
              > "$out/metadata/artifacts.sha256"
          '';
        };
      };
      firmware = firmwareBase.overrideAttrs (old: {
        passthru = (old.passthru or { }) // {
          microblossomGraphService = {
            inherit
              graphContract
              runtimeIdentity
              firmwareAbi
              rustService
              ;
            graphSha256 = definition.spec.graphSha256;
            graphId = definition.spec.id;
            inherit (definition)
              requestPacketBytes
              responsePacketBytes
              requestBeats
              responseBeats
              ;
          };
        };
      });
      runnerPackage =
        if definition.legacyCompatible then
          microblossomQshellProtocol
        else
          pkgs.writeShellApplication {
            name = definition.runnerBinary;
            runtimeInputs = [ pkgs.jq ];
            text = ''
              contract=${contractRoot}/graph-service-contract.json
              exec ${microblossomQshellProtocol}/bin/microblossom_coprocessor \
                --graph-id "$(jq -er '.graph.sha256' "$contract")" \
                --vertices "$(jq -er '.graph.vertexCount' "$contract")" \
                --edges "$(jq -er '.graph.edgeCount' "$contract")" \
                --virtual-vertices \
                  "$(jq -er '.graph.virtualVertices | map(tostring) | join(",")' "$contract")" \
                "$@"
            '';
            meta = {
              description = "Frozen ${definition.spec.id} MicroBlossom co-processor runner";
              license = lib.licenses.mit;
              platforms = systems;
              mainProgram = definition.runnerBinary;
            };
          };
    in
    definition
    // {
      inherit
        graphContract
        contractRoot
        runtimeIdentity
        identityFlags
        source
        firmwareAbi
        firmware
        rustService
        runnerPackage
        ;
    };

  r5FirmwareEntries = lib.mapAttrs mkR5FirmwareEntry r5ServiceDefinitions;

  # Hosted window services: the R5 window service with the Rust decoder and the
  # software accelerator behind a byte pipe (window_peer.c), the decoder of QShell's
  # windowed-decoding experiment.
  windowServicePeers = lib.mapAttrs (
    name: definition:
    let
      entry = r5FirmwareEntries.${name};
    in
    pkgs.runCommand "${definition.outputPrefix}-window-peer-0.1.0"
      {
        nativeBuildInputs = [ pkgs.stdenv.cc ];
      }
      ''
        identity_flags=""
        for index in $(seq 0 7); do
          identity_flags="$identity_flags -DCYT_PROVIDER_IDENTITY_WORD_$index=0"
        done
        mkdir -p "$out/bin"
        cc -std=gnu11 -O2 -Wall -Wextra -Werror $identity_flags \
          -DMICROBLOSSOM_RUST_DECODER_LINKED=1 \
          -DMICROBLOSSOM_RUST_SOFTWARE_ACCELERATOR_LINKED=1 \
          -DMICROBLOSSOM_SERVICE_MODEL=1 -DMICROBLOSSOM_WINDOW_SERVICE=1 \
          -I${r5RustServices.${name}}/include \
          -I${coyote}/sw/firmware/coprocessor \
          -I${entry.source} \
          ${entry.source}/service.c ${entry.source}/window_peer.c \
          ${r5RustServiceModelLibraries.${name}}/lib/libmicroblossom_r5_service.a \
          -lpthread -ldl -lm -o "$out/bin/microblossom-window-peer"
      ''
  ) (lib.filterAttrs (_name: definition: definition.windowService) r5ServiceDefinitions);

  # The same hosted window service with the generated accelerator RTL in Verilator
  # (window_peer.c, MICROBLOSSOM_WINDOW_PEER_RTL). MICROBLOSSOM_SIM_WORKDIR must name a
  # writable directory.
  windowServiceRtlPeers = lib.mapAttrs (
    name: definition:
    let
      spec = definition.spec;
      timing = graphTiming spec;
      entry = graphMatrix.${spec.id};
      rtlGraph = "${entry.fixture}/share/microblossom/fixtures/${spec.id}-v1/graph.json";
      rtlGenerated = "${entry.rtl}/share/microblossom/rtl/${spec.id}-v1/MicroBlossomBus.v";
      config = pkgs.writeText "${definition.outputPrefix}-rtl-simulation-config" ''
        with_waveform = false
        dump_debugger_files = false
        bus_type = "Axi4"
        use_64_bus = true
        context_depth = 1
        broadcast_delay = ${toString timing.broadcastDelay}
        convergecast_delay = ${toString timing.convergecastDelay}
        conflict_channels = 1
        hard_code_weights = true
        support_add_defect_vertex = true
        support_offloading = false
        support_layer_fusion = false
        support_load_stall_emulator = false
        inject_registers = ${builtins.toJSON timing.injectedRegisters}
        clock_divide_by = 2.0
        max_growable_pipeline_latency = ${toString timing.maxGrowablePipelineLatency}
      '';
    in
    pkgs.writeShellApplication {
      name = "microblossom-window-rtl-peer";
      runtimeInputs = [
        pkgs.jdk11
        pkgs.gnumake
        pkgs.stdenv.cc
        pkgs.coreutils
        verilator_5_014
      ];
      text = ''
        : "''${MICROBLOSSOM_SIM_WORKDIR:?a writable simulator work directory}"
        export JAVA=${pkgs.jdk11}/bin/java
        export MICROBLOSSOM_SCALA_JAR=${microblossomScala}/share/java/microblossom.jar
        export MICROBLOSSOM_JAVA_HEAP="''${MICROBLOSSOM_JAVA_HEAP:-16G}"
        export NO_WAVEFORM=1 NO_DEBUGGER_FILES=1
        export MICROBLOSSOM_RTL_GRAPH=${rtlGraph}
        export MICROBLOSSOM_RTL_CONFIG=${config}
        export MICROBLOSSOM_RTL_GENERATED=${rtlGenerated}
        export MICROBLOSSOM_WINDOW_PEER_RTL=1
        exec ${windowServicePeers.${name}}/bin/microblossom-window-peer "$@"
      '';
    }
  ) (lib.filterAttrs (_name: definition: definition.windowService) r5ServiceDefinitions);

  d15MapProbe = r5FirmwareEntries."circuit-level-d15-map-probe";

  d15R5LinkMapExperiment =
    let
      mapOnlyCflags = lib.concatStringsSep " " [
        d15MapProbe.identityFlags
        "-DMICROBLOSSOM_PRODUCTION_FIRMWARE=1"
        "-DMICROBLOSSOM_R5_LINK_MAP_ONLY=1"
      ];
    in
    pkgs.runCommand "microblossom-circuit-level-d15-r5-link-map-experiment"
      {
        nativeBuildInputs = [
          r5CoyoteTools.armr5
          pkgs.gnumake
        ];
        COYOTE_NIX_XILINX_VERSION = r5PlatformContract.xilinxVersion;
      }
      ''
        set -euo pipefail
        mkdir -p "$TMPDIR/service" "$out/analysis"
        cp -R ${d15MapProbe.source}/. "$TMPDIR/service/"
        chmod -R u+w "$TMPDIR/service"
        cp ${../src/cpu/r5-service/linker.d15-map-only.ld} \
          "$TMPDIR/service/linker.d15-map-only.ld"
        cd "$TMPDIR/service"
        set +e
        make all CC=armr5-none-eabi-gcc \
          COYOTE_ROOT=./coyote \
          RUST_SERVICE_ARCHIVE=rust-service/libmicroblossom_r5_service.a \
          LINKER_SCRIPT=linker.d15-map-only.ld \
          EXTRA_CFLAGS="${mapOnlyCflags}" \
          EXTRA_LDFLAGS=-Wl,--noinhibit-exec \
          > "$out/analysis/link.log" 2>&1
        link_status=$?
        set -e
        if [ ! -s build/r5.map ]; then
          echo "map-only linker produced no map (make exit $link_status)" >&2
          exit 1
        fi
        cp build/r5.map "$out/analysis/r5.map"
        if [ -s build/r5.elf ]; then
          cp build/r5.elf "$out/analysis/r5.elf.map-only-not-deployable"
          armr5-none-eabi-size -A build/r5.elf > "$out/analysis/size.txt"
          armr5-none-eabi-nm -n build/r5.elf > "$out/analysis/symbols.txt"
        fi
        if grep -Eiq "overflowed by|will not fit in region|outside region|not within region" \
          "$out/analysis/link.log"; then
          outcome=expected-linker-memory-overflow-map-only-invalid-elf
        elif [ "$link_status" -ne 0 ]; then
          echo "link failed for a reason other than a memory-region overflow" >&2
          exit "$link_status"
        else
          outcome=link-produced-map-review-sections-and-stack-before-any-use
        fi
        printf '%s\n' "$outcome" > "$out/analysis/outcome.txt"
        cp ${d15MapProbe.contractRoot}/graph-service-contract.json \
          "$out/analysis/graph-service-contract.json"
        cat > "$out/analysis/qualification.txt" <<'EOF'
        OFFLINE LINK-MAP EXPERIMENT ONLY; NOT DEPLOYABLE OR PACKET-COMPATIBLE.
        Uses full circuit-level-d15 graph, 1680 defect slots and 8835 correction-edge slots.
        The result uses a 4096-byte provider buffer while the vector response is 17762 bytes.
        Packet static guards are bypassed only for this compile/link experiment; never execute.
        Graph read-only tables are placed in BTCM to expose the full BTCM/workspace budget.
        EOF
        atcm_end_hex=$(awk '$3 == "__atcm_end" { print $1 }' "$out/analysis/symbols.txt")
        graph_ro_bytes=$(awk '$1 == ".graph_rodata" { print $2 }' "$out/analysis/size.txt")
        bss_bytes=$(awk '$1 == ".bss" { print $2 }' "$out/analysis/size.txt")
        graph_start_hex=$(awk '$3 == "__graph_rodata_start" { print $1 }' \
          "$out/analysis/symbols.txt")
        graph_end_hex=$(awk '$3 == "__graph_rodata_end" { print $1 }' "$out/analysis/symbols.txt")
        bss_start_hex=$(awk '$3 == "__bss_start" { print $1 }' "$out/analysis/symbols.txt")
        bss_end_hex=$(awk '$3 == "__bss_end" { print $1 }' "$out/analysis/symbols.txt")
        btcm_overflow=$(grep -Eo "overflowed by [0-9]+ bytes" "$out/analysis/link.log" \
          | tail -n1 | awk '{print $3}')
        atcm_used=$((16#$atcm_end_hex))
        graph_start=$((16#$graph_start_hex))
        graph_end=$((16#$graph_end_hex))
        bss_start=$((16#$bss_start_hex))
        bss_end=$((16#$bss_end_hex))
        total_btcm=$((64 + graph_ro_bytes + bss_bytes))
        cat > "$out/analysis/section-budget.txt" <<EOF
        ATCM end 0x$atcm_end_hex: $atcm_used B of 65536 B used; $((65536 - atcm_used)) B free.
        BTCM usable below reserved stack floor: 0x20000..0x2c800 = 51200 B.
        .fixture_status: 64 B at 0x20000.
        .graph_rodata: $graph_ro_bytes B at 0x$graph_start_hex..0x$graph_end_hex; \
        crosses stack floor by $((graph_end - 0x2c800)) B \
        and BTCM region end 0x30000 by $((graph_end - 0x30000)) B.
        .bss: $bss_bytes B; __bss_start=0x$bss_start_hex, __bss_end=0x$bss_end_hex \
        ($((bss_end - 0x2c800)) B past stack floor).
        Total BTCM sections status+graph_rodata+bss = $total_btcm B, \
        exceeding stack-floor budget 51200 B by $((total_btcm - 51200)) B.
        Linker reported BTCM overflow by $btcm_overflow B against full 64 KiB region \
        and .graph_rodata outside BTCM. --noinhibit-exec preserves an invalid ELF/map \
        solely for section inspection; never run/deploy it.
        EOF
        (cd "$out" && find analysis -type f ! -name SHA256SUMS -print0 \
          | sort -z | xargs -0 sha256sum > analysis/SHA256SUMS)
      '';

  legacyR5FirmwareEntry = r5FirmwareEntries."legacy-d3";

  r5ServiceRuntimeIdentity = legacyR5FirmwareEntry.runtimeIdentity;

  r5ServiceSource = legacyR5FirmwareEntry.source;

  r5ServiceFirmware = legacyR5FirmwareEntry.firmware;
in
{
  inherit
    graphSpecById
    packetBeats
    mkR5ServiceDefinition
    r5ServiceDefinitions
    mkR5CorrectionTable
    mkR5RustService
    r5CorrectionTableBlob
    r5RustServices
    mkR5RustMaterializerTest
    r5RustMaterializerTests
    mkR5RustServiceModelLibrary
    r5RustServiceModelLibraries
    mkGraphServiceContract
    graphServiceContracts
    r5PlatformContract
    r5ServiceIdentityFiles
    r5ProviderRoot
    r5ProviderFlags
    mkR5FirmwareEntry
    r5FirmwareEntries
    windowServicePeers
    windowServiceRtlPeers
    d15MapProbe
    d15R5LinkMapExperiment
    legacyR5FirmwareEntry
    r5ServiceRuntimeIdentity
    r5ServiceSource
    r5ServiceFirmware
    ;
}

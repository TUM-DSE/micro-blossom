# The QShell Coyote bridge and route configuration, xdb runners and the R5
# package outputs.
q:
let
  inherit (q)
    circuitR5Applications
    lib
    microblossomHost
    mkR5CorrectionTable
    pkgs
    qshell
    qshellContractSource
    qshellHostPackage
    r5RustMaterializerTests
    r5RustServiceModelLibraries
    r5ServiceDefinitions
    system
    systems
    ;

  microblossomQshellCoyoteBridge = pkgs.stdenv.mkDerivation {
    pname = "microblossom-qshell-coyote-bridge";
    version = "0.1.0";
    src = ../src/qshell/host/microblossom_qshell_coyote_bridge.cpp;
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.patchelf ];
    buildInputs = [ pkgs.boost ];
    buildPhase = ''
      runHook preBuild
      $CXX -std=c++20 -O2 -Wall -Wextra -Werror \
        -isystem ${qshellHostPackage}/include \
        "$src" \
        -L${qshellHostPackage}/lib -lcoyote -pthread \
        -o microblossom-qshell-coyote-bridge
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 microblossom-qshell-coyote-bridge \
        "$out/bin/microblossom-qshell-coyote-bridge"
      patchelf --set-rpath \
        ${qshellHostPackage}/lib:${lib.makeLibraryPath [ pkgs.stdenv.cc.cc ]} \
        "$out/bin/microblossom-qshell-coyote-bridge"
      runHook postInstall
    '';
    meta = {
      description = "One-sided Coyote beat bridge for MicroBlossom current QSH2 records";
      license = lib.licenses.mit;
      platforms = systems;
      mainProgram = "microblossom-qshell-coyote-bridge";
    };
  };

  microblossomQshellRouteConfig = pkgs.stdenv.mkDerivation {
    pname = "microblossom-qshell-route-config";
    version = "0.1.0";
    src = ../src/qshell/host/microblossom_qshell_route_config.cpp;
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.patchelf ];
    buildInputs = [ pkgs.boost ];
    buildPhase = ''
      runHook preBuild
      $CXX -std=c++20 -O2 -Wall -Wextra -Werror \
        -isystem ${qshellHostPackage}/include \
        "$src" \
        -L${qshellHostPackage}/lib -lqshell_host -lcoyote -pthread \
        -o microblossom-qshell-route-config
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 microblossom-qshell-route-config \
        "$out/bin/microblossom-qshell-route-config"
      patchelf --set-rpath \
        ${qshellHostPackage}/lib:${lib.makeLibraryPath [ pkgs.stdenv.cc.cc ]} \
        "$out/bin/microblossom-qshell-route-config"
      runHook postInstall
    '';
    meta = {
      description = lib.concatStrings [
        "QShell service and route configuration"
        " for a MicroBlossom co-processor decoder"
      ];
      license = lib.licenses.mit;
      platforms = systems;
      mainProgram = "microblossom-qshell-route-config";
    };
  };

  microblossomD3QshellCoyoteRun = pkgs.writeShellApplication {
    name = "microblossom-d3-qshell-coyote-run";
    runtimeInputs = [
      microblossomHost
      microblossomQshellCoyoteBridge
    ];
    text = ''
      exec microblossom_d3_qshell_coyote \
        --bridge ${microblossomQshellCoyoteBridge}/bin/microblossom-qshell-coyote-bridge \
        "$@"
    '';
    meta = {
      description = "Canonical d3 MicroBlossom workload through the physical Coyote driver";
      license = lib.licenses.mit;
      platforms = systems;
      mainProgram = "microblossom-d3-qshell-coyote-run";
    };
  };

  mkMicroblossomXdb =
    board:
    let
      qshellXdb = qshell.packages.${system}."qshell-xdb-${board}";
    in
    pkgs.writeShellApplication {
      name = "microblossom-xdb-${board}";
      runtimeInputs = [
        pkgs.git
        qshellXdb
      ];
      text = ''
        repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
        export XDB_ROOT="''${XDB_ROOT:-$repo_root/.xdb}"
        : "''${XDB_SIM_WORKSPACE:=$repo_root/.build/xdb-microblossom-${board}}"
        export XDB_SIM_WORKSPACE
        export XDB_SIM_SESSION="''${XDB_SIM_SESSION:-microblossom-${board}}"
        exec ${qshellXdb}/bin/qshell-xdb-${board} "$@"
      '';
      meta = {
        description = "Pinned xdb wrapper for MicroBlossom ${board} simulation";
        license = lib.licenses.mit;
        platforms = systems;
        mainProgram = "microblossom-xdb-${board}";
      };
    };

  microblossomXdb = {
    u280 = mkMicroblossomXdb "u280";
    v80 = mkMicroblossomXdb "v80";
  };

  mkQshellXdbBridge =
    board:
    let
      qshellXdb = microblossomXdb.${board};
    in
    pkgs.writeShellApplication {
      name = "microblossom-qshell-${board}-xdb-bridge";
      runtimeInputs = [ pkgs.python3 ];
      text = ''
        export PYTHONPATH=${../src/qshell/host}
        exec python3 ${../src/qshell/host/microblossom_qshell_xdb_bridge.py} \
          --xdb ${qshellXdb}/bin/microblossom-xdb-${board} "$@"
      '';
      meta = {
        description = "xdb simulation beat bridge for MicroBlossom QShell on ${board}";
        license = lib.licenses.mit;
        platforms = systems;
        mainProgram = "microblossom-qshell-${board}-xdb-bridge";
      };
    };

  qshellXdbBridges = {
    u280 = mkQshellXdbBridge "u280";
    v80 = mkQshellXdbBridge "v80";
  };

  mkD3QshellXdbRunner =
    board:
    pkgs.writeShellApplication {
      name = "microblossom-d3-qshell-${board}-xdb-run";
      runtimeInputs = [ microblossomHost ];
      text = ''
        exec microblossom_d3_qshell_coyote \
          --bridge ${qshellXdbBridges.${board}}/bin/microblossom-qshell-${board}-xdb-bridge \
          "$@"
      '';
      meta = {
        description = "Canonical d3 MicroBlossom workload for an active ${board} xdb session";
        license = lib.licenses.mit;
        platforms = systems;
        mainProgram = "microblossom-d3-qshell-${board}-xdb-run";
      };
    };

  qshellXdbRunners = {
    u280 = mkD3QshellXdbRunner "u280";
    v80 = mkD3QshellXdbRunner "v80";
  };

  circuitR5Packages = lib.foldl' (
    packages: service:
    let
      prefix = service.outputPrefix;
    in
    packages
    // {
      "${prefix}-r5-service-contract" = service.graphContract;
      "${prefix}-r5-service-source" = service.source;
      "${prefix}-r5-rust-service" = service.rustService;
      "${prefix}-r5-rust-materializer-test" = r5RustMaterializerTests.${service.key};
      "${prefix}-r5-correction-table" =
        mkR5CorrectionTable service.key
          r5ServiceDefinitions.${service.key};
      "${prefix}-r5-rust-service-model-library" = r5RustServiceModelLibraries.${service.key};
      "${prefix}-r5-service-firmware" = service.firmware;
      "${prefix}-coprocessor-run" = service.runnerPackage;
      "${prefix}-qshell-coprocessor-app-hw-source" = service.hwSource;
      "${prefix}-qshell-v80-coprocessor-app" = service.application;
      "${prefix}-v80-coprocessor-compatibility-bundle" = service.compatibilityBundle;
      "${prefix}-v80-r5-app" = service.v80R5App;
      "${prefix}-v80-r5-app-synth" = service.application.coyoteTwoStage.stages.synth;
      "${prefix}-v80-r5-app-routed" = service.application.coyoteTwoStage.stages.routed;
      "${prefix}-v80-r5-firmware" = service.firmware;
      "${prefix}-r5-rtl-cosim" = service.rtlCosim;
    }
  ) { } (lib.attrValues circuitR5Applications);

  updateQshellAbi = pkgs.writeShellApplication {
    name = "update-qshell-abi";
    runtimeInputs = [
      pkgs.git
      pkgs.python3
    ];
    text = ''
      root="$(git rev-parse --show-toplevel)"
      python3 "$root/src/qshell/tools/generate_qshell_abi.py" \
        --spec ${qshellContractSource}/abi/qshell-abi.json \
        --rust-out "$root/src/qshell/protocol/src/qshell_abi_generated.rs" \
        --c-out "$root/src/cpu/r5-service/qshell_abi_generated.h" \
        --python-out "$root/src/qshell/host/qshell_abi_generated.py"
    '';
  };
in
{
  inherit
    microblossomQshellCoyoteBridge
    microblossomQshellRouteConfig
    microblossomD3QshellCoyoteRun
    mkMicroblossomXdb
    microblossomXdb
    mkQshellXdbBridge
    qshellXdbBridges
    mkD3QshellXdbRunner
    qshellXdbRunners
    circuitR5Packages
    updateQshellAbi
    ;
}

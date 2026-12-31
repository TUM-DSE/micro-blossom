# The Rust host programs, the Scala RTL generator and the QShell protocol crate.
q:
let
  inherit (q)
    craneDummySource
    craneLib
    lib
    microblossomSbt
    nixpkgs
    pkgs
    r5CraneLib
    systems
    ;

  rustSource = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../src/cpu/blossom
      ../src/cpu/blossom-nostd
      ../src/cpu/embedded
      ../src/qshell/protocol
    ];
  };

  protocolSource = lib.fileset.toSource {
    root = ../src/qshell/protocol;
    fileset = craneLib.fileset.commonCargoSources ../src/qshell/protocol;
  };

  r5RustSource = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      (r5CraneLib.fileset.commonCargoSources ../src/cpu/r5-service-rust)
      ../src/cpu/r5-service-rust/include/microblossom_rust_service.h
      ../src/cpu/r5-service-rust/rust-toolchain.toml
      ../src/cpu/blossom
      ../src/cpu/blossom-nostd
      ../src/cpu/embedded
      ../src/qshell/protocol
    ];
  };

  scalaSource = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../build.sbt
      ../project
      ../src/fpga
    ];
  };

  sbtDeps = pkgs.stdenvNoCC.mkDerivation {
    pname = "microblossom-sbt-dependencies";
    version = "1.0";
    src = scalaSource;

    nativeBuildInputs = [
      pkgs.cacert
      pkgs.jdk11
      pkgs.strip-nondeterminism
      microblossomSbt
    ];

    dontConfigure = true;
    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      export COURSIER_CACHE="$out/coursier"
      export SBT_OPTS="-Dsbt.global.base=$out/global -Dsbt.boot.directory=$out/boot"
      SBT_OPTS+=" -Dsbt.ivy.home=$out/ivy -Dsbt.coursier.home=$out/coursier"
      mkdir -p "$HOME" "$out/coursier" "$out/global" "$out/boot" "$out/ivy"

      # Compiling once in the fixed-output dependency fetch is required
      # because sbt resolves the Scala compiler bridge sources lazily.
      sbt -batch update Test/update assembly

      find "$out" -type f \( -name '*.lock' -o -name '*.checked' \) -delete
      # sbt generates a Java runtime JAR whose ZIP timestamps otherwise vary.
      find "$out" -type f -name '*.jar' -exec strip-nondeterminism '{}' +
      runHook postBuild
    '';
    installPhase = "true";

    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    outputHash = "sha256-34duI1MezoN3VCZfnRGm9M9K18qJ5VgwZjkgwuFvzKw=";
  };

  # Versions come from the build files, not the commit: the generated RTL and
  # every image keep their derivations across commits that do not change
  # their sources.
  scalaVersion =
    let
      versionLine = "(.*\n)?ThisBuild / version := \"([^\"]+)\"\n.*";
    in
    builtins.elemAt (builtins.match versionLine (builtins.readFile ../build.sbt)) 1;

  hostVersion = (lib.importTOML ../src/cpu/blossom/Cargo.toml).package.version;

  microblossomScala = pkgs.stdenvNoCC.mkDerivation {
    pname = "microblossom-scala";
    version = scalaVersion;
    src = scalaSource;

    nativeBuildInputs = [
      pkgs.jdk11
      pkgs.strip-nondeterminism
      microblossomSbt
    ];

    dontConfigure = true;
    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      cache="$TMPDIR/sbt-cache"
      cp -R ${sbtDeps}/. "$cache"
      chmod -R u+w "$cache"
      export COURSIER_CACHE="$cache/coursier"
      export COURSIER_MODE=offline
      export SBT_OPTS="-Dsbt.offline=true -Dsbt.global.base=$cache/global"
      SBT_OPTS+=" -Dsbt.boot.directory=$cache/boot -Dsbt.ivy.home=$cache/ivy"
      SBT_OPTS+=" -Dsbt.coursier.home=$cache/coursier"
      mkdir -p "$HOME"

      sbt -batch assembly
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 target/scala-2.12/microblossom.jar \
        "$out/share/java/microblossom.jar"
      runHook postInstall
    '';

    postFixup = ''
      strip-nondeterminism "$out/share/java/microblossom.jar"
    '';

    meta = {
      description = "MicroBlossom SpinalHDL generator and simulation JAR";
      license = lib.licenses.mit;
      platforms = systems;
    };
  };

  protocolCommonArgs = {
    pname = "microblossom-qshell-protocol";
    version = "0.1.0";
    src = protocolSource;
    cargoLock = ../src/qshell/protocol/Cargo.lock;
    strictDeps = true;
  };

  protocolCargoArtifacts = craneLib.buildDepsOnly (
    protocolCommonArgs
    // {
      doCheck = true;
      dummyrs = craneDummySource;
      dummyBuildrs = craneDummySource;
    }
  );

  microblossomQshellProtocol = craneLib.mkCargoDerivation (
    protocolCommonArgs
    // {
      cargoArtifacts = protocolCargoArtifacts;
      buildPhaseCargoCommand = lib.concatStringsSep " " [
        "cargo build --profile release --locked"
        "--bin microblossom_d3_coprocessor --bin microblossom_coprocessor"
        "&& cargo test --profile release --locked --no-run"
      ];
      doCheck = true;
      checkPhaseCargoCommand = "cargo test --profile release --locked";
      doInstallCargoArtifacts = false;
      installPhaseCommand = ''
        contract="$out/share/microblossom/qshell-protocol"
        mkdir -p "$out/bin" "$contract/src/bin"
        install -m755 target/release/microblossom_d3_coprocessor "$out/bin/"
        install -m755 target/release/microblossom_coprocessor "$out/bin/"
        cp Cargo.toml Cargo.lock "$contract/"
        cp src/lib.rs src/qshell_abi_generated.rs src/microblossom_schema.rs "$contract/src/"
        cp src/bin/microblossom_d3_coprocessor.rs "$contract/src/bin/"
        cp ${../src/qshell/protocol/wire-fixture.json} "$contract/"
        cp src/bin/microblossom_coprocessor.rs "$contract/src/bin/"
        cp ${../src/qshell/README.md} "$contract/README.md"
      '';

      meta = {
        description = "64-byte record codec for the host-driven MicroBlossom QShell baseline";
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  hostCommonArgs = {
    pname = "microblossom-host";
    version = hostVersion;
    src = rustSource;
    cargoLock = ../src/cpu/blossom/Cargo.lock;
    strictDeps = true;
    postUnpack = ''
      sourceRoot="$sourceRoot/src/cpu/blossom"
    '';
    MICROBLOSSOM_SKIP_CBINDGEN = "1";
  };

  hostCargoArtifacts = craneLib.buildDepsOnly (
    hostCommonArgs
    // {
      version = "0.0.0";
      cargoExtraArgs = "--locked";
      doCheck = true;
      dummyrs = craneDummySource;
      dummyBuildrs = craneDummySource;
    }
  );

  baseHostCargoExtraArgs = lib.concatStringsSep " " [
    "--locked"
    "--bin micro_blossom"
    "--bin generate_nix_d3_fixture"
    "--bin generate_nix_fixture"
  ];

  hostCargoExtraArgs = "${baseHostCargoExtraArgs} --bin microblossom_d3_qshell_coyote";

  simulatorCargoExtraArgs = "${baseHostCargoExtraArgs} --bin embedded_simulator";

  microblossomHost = craneLib.buildPackage (
    hostCommonArgs
    // {
      cargoArtifacts = hostCargoArtifacts;
      cargoExtraArgs = hostCargoExtraArgs;
      doCheck = false;
      installPhaseCommand = ''
        install -Dm755 target/release/micro_blossom "$out/bin/micro_blossom"
        install -Dm755 target/release/generate_nix_d3_fixture \
          "$out/bin/generate_nix_d3_fixture"
        install -Dm755 target/release/generate_nix_fixture \
          "$out/bin/generate_nix_fixture"
        install -Dm755 target/release/microblossom_d3_qshell_coyote \
          "$out/bin/microblossom_d3_qshell_coyote"
      '';

      meta = {
        description = "Native MicroBlossom primal decoder and deterministic graph tools";
        license = lib.licenses.mit;
        platforms = systems;
        mainProgram = "micro_blossom";
      };
    }
  );

  # Converts an explicit solver initializer (the Stim window graphs) into the
  # graph format of the RTL generator and the R5 service.
  microblossomGraphTools = craneLib.buildPackage (
    hostCommonArgs
    // {
      pname = "microblossom-graph-tools";
      cargoArtifacts = hostCargoArtifacts;
      cargoExtraArgs = "--locked --bin microblossom_graph_from_initializer";
      doCheck = false;
      meta = {
        description = "MicroBlossom graph conversion tools";
        license = lib.licenses.mit;
        platforms = systems;
      };
    }
  );

  microblossomD3SimRunner = craneLib.buildPackage (
    hostCommonArgs
    // {
      pname = "microblossom-d3-sim-runner";
      cargoArtifacts = hostCargoArtifacts;
      cargoExtraArgs = simulatorCargoExtraArgs;
      doCheck = false;
      EMBEDDED_BLOSSOM_MAIN = "test_micro_blossom";
      EDGE_0_LEFT = "1";
      EDGE_0_VIRTUAL = "2";
      EDGE_0_WEIGHT = "2";
      installPhaseCommand = ''
        install -Dm755 target/release/micro_blossom "$out/bin/micro_blossom"
        install -Dm755 target/release/generate_nix_d3_fixture \
          "$out/bin/generate_nix_d3_fixture"
        install -Dm755 target/release/embedded_simulator \
          "$out/bin/embedded_simulator"
      '';

      meta = {
        description = "Native runner for the canonical d3 MicroBlossom RTL smoke";
        license = lib.licenses.mit;
        platforms = systems;
        mainProgram = "embedded_simulator";
      };
    }
  );

  # Linux userspace primal decoder for the Versal Cortex-A72. The
  # pinned nightly is combined with the AArch64 standard library and
  # linked statically against glibc with the nixpkgs cross compiler.
  a72Target = "aarch64-unknown-linux-gnu";
in
{
  inherit
    rustSource
    protocolSource
    r5RustSource
    scalaSource
    sbtDeps
    microblossomScala
    protocolCommonArgs
    protocolCargoArtifacts
    microblossomQshellProtocol
    hostCommonArgs
    hostCargoArtifacts
    baseHostCargoExtraArgs
    hostCargoExtraArgs
    simulatorCargoExtraArgs
    microblossomHost
    microblossomGraphTools
    microblossomD3SimRunner
    a72Target
    ;
}

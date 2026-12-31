# Shared values of every package: nixpkgs, the pinned QShell and Coyote, the
# accepted R5 shell, the coyote-nix tools and the Rust tool chains.
q:
let
  inherit (q)
    coyote
    crane
    fenix
    inputs
    mkVerilator_5_014
    nixpkgs
    qshell
    rustManifestSha256
    system
    systems
    ;

  pkgs = import nixpkgs { inherit system; };

  lib = pkgs.lib;

  microblossomSbt = pkgs.sbt.override { jre = pkgs.jdk11; };

  verilator_5_014 = mkVerilator_5_014 pkgs;

  qshellLib = qshell.lib.${system};

  qshellAbiSource = qshellLib.qshellAbiSource;

  qshellContractSource = qshellLib.qshellContractSource;

  qshellAbiSpec = builtins.fromJSON (builtins.readFile "${qshellContractSource}/abi/qshell-abi.json");

  qshellHostPackage = qshell.packages.${system}.qshell-host.overrideAttrs {
    COYOTE_ROOT = inputs.host-coyote;
  };

  qshellU280Shell = qshell.packages.${system}.qshell-u280-shell;

  qshellV80CoprocessorShell = qshell.packages.${system}.qshell-v80-r5-shell;

  # The same R5 shell with residual-syndrome forwarding, for the window services.
  qshellV80CoprocessorResidualForwardingShell =
    qshell.packages.${system}.qshell-v80-coprocessor-residual-forwarding-shell;

  acceptedR5Qshell = inputs."qshell-r5-accepted";

  acceptedR5Coyote = acceptedR5Qshell.inputs.coyote;

  acceptedR5CoyoteNix = acceptedR5Qshell.inputs."coyote-nix";

  acceptedR5Doctor = acceptedR5Qshell.inputs."doctor-cluster-xilinx".lib.mkXilinxContext {
    inherit pkgs system;
  };

  acceptedR5XilinxShareRoot = acceptedR5Doctor.xilinxShareRoot;

  acceptedR5CoyoteTools = acceptedR5CoyoteNix.lib.mkTools {
    inherit pkgs;
    xilinxShareRoot = acceptedR5XilinxShareRoot;
    coyoteRoot = acceptedR5Coyote;
    platforms = systems;
    extraRuntimeInputs = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
      acceptedR5Doctor.xilinxShell
    ];
  };

  acceptedR5Shell = acceptedR5Qshell.packages.${system}.qshell-v80-r5-shell;

  acceptedR5ShellDrvPath = acceptedR5Shell.drvPath;

  acceptedR5ShellOutputPath = toString acceptedR5Shell;

  acceptedR5StaticOutputPath = toString acceptedR5Qshell.packages.${system}.qshell-v80-r5-static;

  coyoteNix = inputs."coyote-nix";

  doctor = inputs."doctor-cluster-xilinx".lib.mkXilinxContext { inherit pkgs system; };

  xilinxShareRoot = doctor.xilinxShareRoot;

  coyoteTools = coyoteNix.lib.mkTools {
    inherit pkgs xilinxShareRoot;
    coyoteRoot = coyote;
    platforms = systems;
    extraRuntimeInputs = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
      doctor.xilinxShell
    ];
  };

  # The R5 path uses the coyote-nix that QShell's V80 R5 shell was built
  # with, so the application, firmware and shell share one flow.
  r5CoyoteNix = qshell.inputs."coyote-nix";

  r5CoyoteTools = r5CoyoteNix.lib.mkTools {
    inherit pkgs xilinxShareRoot;
    coyoteRoot = coyote;
    platforms = systems;
    extraRuntimeInputs = lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
      doctor.xilinxShell
    ];
  };

  # The isolated per-platform drivers (coyote_driver_versal,
  # coyote_driver_ultrascale_plus); "legacy" builds coyote_driver.
  coyoteDriverPackages = coyoteNix.lib.mkCoyoteDriverPackages {
    inherit pkgs;
    coyoteRoot = coyote;
    inherit (doctor) driverKernels targetPlatforms;
    driverVariant = combo: combo.targetPlatform;
  };

  rustToolchain = fenix.packages.${system}.fromToolchainFile {
    file = ../src/cpu/blossom/rust-toolchain.toml;
    sha256 = rustManifestSha256;
  };

  craneLib = (crane.mkLib pkgs).overrideToolchain rustToolchain;

  r5RustTarget = "armv7r-none-eabi";

  r5RustTargetToolchain = fenix.packages.${system}.targets.${r5RustTarget}.toolchainOf {
    channel = "nightly";
    date = "2023-11-16";
    sha256 = rustManifestSha256;
  };

  r5RustToolchain = fenix.packages.${system}.combine [
    rustToolchain
    r5RustTargetToolchain.rust-std
  ];

  r5CraneLib = (crane.mkLib pkgs).overrideToolchain r5RustToolchain;

  r5PolicyPython = pkgs.python3.withPackages (packages: [ packages.pyelftools ]);

  # Crane's default dummy uses syntax newer than the pinned 2023 nightly.
  craneDummySource = pkgs.writeText "microblossom-crane-dummy.rs" ''
    fn main() { }
  '';

  r5CraneDummySource = pkgs.writeText "microblossom-r5-crane-dummy.rs" ''
    #![no_std]
    use core::panic::PanicInfo;
    #[panic_handler]
    fn panic(_information: &PanicInfo<'_>) -> ! { loop { } }
  '';
in
{
  inherit
    pkgs
    lib
    microblossomSbt
    verilator_5_014
    qshellLib
    qshellAbiSource
    qshellContractSource
    qshellAbiSpec
    qshellHostPackage
    qshellU280Shell
    qshellV80CoprocessorShell
    qshellV80CoprocessorResidualForwardingShell
    acceptedR5Qshell
    acceptedR5Coyote
    acceptedR5CoyoteNix
    acceptedR5Doctor
    acceptedR5XilinxShareRoot
    acceptedR5CoyoteTools
    acceptedR5Shell
    acceptedR5ShellDrvPath
    acceptedR5ShellOutputPath
    acceptedR5StaticOutputPath
    coyoteNix
    doctor
    xilinxShareRoot
    coyoteTools
    r5CoyoteNix
    r5CoyoteTools
    coyoteDriverPackages
    rustToolchain
    craneLib
    r5RustTarget
    r5RustTargetToolchain
    r5RustToolchain
    r5CraneLib
    r5PolicyPython
    craneDummySource
    r5CraneDummySource
    ;
}

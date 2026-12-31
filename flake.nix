{
  description = "Reproducible MicroBlossom software, generated RTL, and QShell integration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    crane.url = "github:ipetkov/crane/v0.23.4";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The R5 residual-forwarding shell on the length-derived C2H MTY
    # (fix/r5-rf-shell-c2h-length-mty).
    qshell.url = "github:TUM-DSE/QShell/3f63bd1895e5a2ac441f0a9debc63e1a37a93552";
    # Examples (lib.mkExample with the 333 MHz timing verdict). Separate from
    # `qshell`, so the images keep their derivations when it changes.
    qshell-tests.url = "github:TUM-DSE/QShell/9c8fdb22c0a7b7ac7ffc7c8d47b0ac263c00d288";
    qshell-r5-accepted.follows = "qshell";
    coyote.follows = "qshell/coyote";
    # Host software only: QShell's host library and CLI (qshell-host) are
    # compiled against this Coyote, whose host library selects the device
    # namespace from the existing nodes, so the bridge and the qshell CLI open
    # the legacy (coyote_fpga_*) or the isolated (coyote_<family>_fpga_*)
    # driver's nodes without COYOTE_DEVICE_PREFIX. The ioctl/mmap ABI is
    # unchanged; the shells and applications keep `coyote`.
    host-coyote = {
      url = "github:TUM-DSE/coyote/bb2f2cd305df3a519b5cb77ddffcdc3a02cf609b";
      flake = false;
    };
    # Firmware only: the R5 provider firmware with the PL packet mover (branch
    # feat/r5-provider-pl-mover; the shell's Coyote plus firmware-only commits). Only the
    # R5 service firmware reads it; the shell and applications keep `coyote`.
    coyote-r5-service-provider = {
      url = "github:TUM-DSE/coyote/9ae59e8ad692000afb58e144fdd717c96e158bf5";
      flake = false;
    };
    # coyote-nix keeps its own nixpkgs pin: the V80 A72 application
    # (v80Apu.mkApplication) needs Coyote with A72 support, which the QShell
    # Coyote does not have. Other uses pass coyoteRoot and pkgs explicitly.
    # Its Coyote is coyote-a72: Coyote's A72 support with the direct A72
    # control window (EN_APU_DIRECT_CTRL) and the A72 Linux's posted vFPGA
    # windows (/dev/vfpga-user).
    coyote-a72 = {
      url = "github:TUM-DSE/coyote/feat/a72-direct-posted";
      flake = false;
    };
    # coyote-nix develop: includes feat/v80-apu-application-settings, plus the
    # board tools with fpgahog 0.5.0 (state v5, as the hosts run). Its site
    # (doctor-cluster-xilinx develop) supplies the tools' --board facts.
    coyote-nix = {
      url = "github:TUM-DSE/coyote-nix/d86ee5ef2adbb91310448b278f14890d402fa825";
      inputs.flake-utils.follows = "qshell/flake-utils";
      inputs.coyote.follows = "coyote-a72";
      inputs.site.url = "github:TUM-DSE/doctor-cluster-xilinx/develop";
    };
    doctor-cluster-xilinx.follows = "qshell/doctor-cluster-xilinx";
  };

  outputs =
    inputs:
    let
      outer = import ./nix/outer.nix inputs;
      inherit (outer) forAllSystems treefmtEval;
      # Every building block of the outputs of `system`, by name.
      scope =
        system:
        inputs.nixpkgs.lib.fix (
          q:
          inputs
          // outer
          // {
            inherit inputs system;
          }
          // import ./nix/context.nix q
          // import ./nix/host.nix q
          // import ./nix/a72.nix q
          // import ./nix/d3.nix q
          // import ./nix/graphs.nix q
          // import ./nix/circuit.nix q
          // import ./nix/r5-services.nix q
          // import ./nix/r5-coprocessor.nix q
          // import ./nix/coyote-bridge.nix q
        );
    in
    {
      packages = forAllSystems (system: import ./nix/packages.nix (scope system));
      # The A72 vFPGAs built with the static layer and shell of Coyote's V80
      # A72 example (coyote-nix v80Apu.mkApplication): { hw, bootImage,
      # software }. They use the coyote-nix input's own Coyote, which has A72
      # support. `microblossom-a72-accelerator` and
      # `microblossom-a72-lattice-surgery` are the accelerators themselves
      # ({ config, decoder, rtl, vfpgaSource, simE2e, coyoteApplication,
      # coyoteApplicationDirectControl, mkCoyoteApplication }),
      # overridable as in `.override { supportOffloading = false; }`.
      legacyPackages = forAllSystems (system: import ./nix/legacy-packages.nix (scope system));
      checks = forAllSystems (system: import ./nix/tests (scope system));
      devShells = forAllSystems (system: import ./nix/dev-shells.nix (scope system));
      formatter = forAllSystems (system: (treefmtEval system).config.build.wrapper);
    };

  nixConfig = {
    extra-sandbox-paths = [
      "/share/xilinx"
      "/bin/touch=/run/current-system/sw/bin/touch"
      "/bin/lscpu=/run/current-system/sw/bin/lscpu"
      "/usr/bin/lscpu=/run/current-system/sw/bin/lscpu"
    ];
  };
}

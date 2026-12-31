{
  description = "Reproducible MicroBlossom software, generated RTL, and QShell integration";

  inputs = {
    # QShell (shells, host library, examples). The inputs it shares with this
    # flake follow it, so the shells and tools are the same derivations as
    # QShell's own.
    qshell.url = "github:TUM-DSE/QShell/develop";
    nixpkgs.follows = "qshell/nixpkgs";
    treefmt-nix.follows = "qshell/treefmt-nix";
    # Coyote develop: the shells, the A72 application (A72 support with the
    # direct control window and posted vFPGA windows), the host library and
    # the R5 provider firmware.
    coyote.follows = "qshell/coyote";
    # coyote-nix develop: the tools, drivers and v80Apu.mkApplication.
    coyote-nix.follows = "qshell/coyote-nix";
    doctor-cluster-xilinx.follows = "qshell/doctor-cluster-xilinx";
    crane.url = "github:ipetkov/crane/v0.23.4";
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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
      # software }. `microblossom-a72-accelerator` and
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

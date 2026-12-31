# Development shells.
q:
let
  inherit (q)
    coyote
    fenix
    inputs
    mkVerilator_5_014
    nixpkgs
    qshell
    rustManifestSha256
    self
    system
    systems
    xilinxShareRoot
    ;

  pkgs = import nixpkgs { inherit system; };
  microblossomSbt = pkgs.sbt.override { jre = pkgs.jdk11; };
  verilator_5_014 = mkVerilator_5_014 pkgs;
  rustToolchain = fenix.packages.${system}.fromToolchainFile {
    file = ../src/cpu/blossom/rust-toolchain.toml;
    sha256 = rustManifestSha256;
  };
  coyoteNix = inputs."coyote-nix";
  doctor = inputs."doctor-cluster-xilinx".lib.mkXilinxContext { inherit pkgs system; };
  coyoteTools = coyoteNix.lib.mkTools {
    inherit pkgs;
    coyoteRoot = coyote;
    xilinxShareRoot = doctor.xilinxShareRoot;
    platforms = systems;
  };
  mkXdbDevShell =
    board:
    coyoteNix.lib.mkCoyoteDevShell {
      inherit pkgs;
      tools = coyoteTools;
      coyoteRoot = coyote;
      shellHook = doctor.hostFpgaEnvShellFragment;
      withXilinx = true;
      board = doctor.boards.${board} // {
        xilinxVersion = doctor.boards.${board}.simXilinxVersion;
      };
      packages = [
        qshell.packages.${system}."qshell-xdb-${board}"
        self.packages.${system}.microblossom-d3-qshell-coyote-run
        self.packages.${system}."microblossom-xdb-${board}"
        self.packages.${system}."microblossom-d3-qshell-${board}-xdb-run"
      ];
      sim = {
        workspaceSuffix = "microblossom-${board}";
        projectName = "qshell-fpga.xpr";
        simset = "sim_1";
        top = "tb_user";
        mode = "behavioral";
        session = "microblossom-${board}";
      };
    };
in
{
  default = pkgs.mkShell {
    packages = [
      rustToolchain
      pkgs.cargo-nextest
      pkgs.jdk11
      pkgs.jq
      microblossomSbt
      verilator_5_014
    ];
  };
  ultrascale = mkXdbDevShell "u280";
  versal = mkXdbDevShell "v80";
}

# `nix fmt` and checks.formatting. Only the listed Rust files are formatted:
# the other sources (Scala generator, RTL, firmware) feed the images, and
# reformatting them would change every image derivation.
{ lib, pkgs, ... }:
{
  projectRootFile = "flake.nix";
  programs.nixfmt.enable = true;
  programs.rustfmt = {
    enable = true;
    edition = "2021";
  };
  settings.formatter.nixfmt.includes = [ "*.nix" ];
  settings.formatter.rustfmt.includes = lib.mkForce [
    "src/cpu/blossom/src/bin/generate_nix_d3_fixture.rs"
    "src/cpu/blossom/src/bin/generate_nix_fixture.rs"
    "src/cpu/blossom/src/bin/microblossom_a72_mmio_bridge.rs"
    "src/cpu/blossom/src/bin/microblossom_a72_reference.rs"
    "src/cpu/blossom/src/bin/microblossom_graph_from_initializer.rs"
    "src/cpu/blossom/src/bin/microblossom_qshell_bench_decode.rs"
    "src/cpu/blossom/src/bin/microblossom_d3_qshell_coyote.rs"
    "src/cpu/blossom/src/dual_module_qshell.rs"
    "src/cpu/blossom/src/util.rs"
    "src/cpu/blossom/tests/nix_d3_golden.rs"
    "src/cpu/blossom/tests/nix_d3_qshell_golden.rs"
    "src/cpu/blossom/tests/sim_max_growable_pipeline_latency.rs"
    "src/cpu/a72/src/*.rs"
    "src/cpu/embedded/build.rs"
    "src/cpu/r5-service-rust/**/*.rs"
    "src/qshell/**/*.rs"
  ];
  programs.shfmt.enable = true;
  # The check scripts; the package scripts belong to their package derivations.
  settings.formatter.shfmt.includes = lib.mkForce [ "nix/tests/*.sh" ];
  # Nix lines stay within 100 characters in flake.nix and the checks. The
  # package files keep longer lines inside their build scripts, where
  # rewrapping would change the image derivations.
  settings.formatter.nix-line-length = {
    command = pkgs.writeShellScriptBin "nix-line-length" ''
      exec ${pkgs.gawk}/bin/awk \
        'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' "$@"
    '';
    includes = [
      "flake.nix"
      "nix/tests/**/*.nix"
    ];
    priority = 1;
  };
}

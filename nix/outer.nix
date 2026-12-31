# Values shared by every output and system: revisions of the inputs, accepted
# artifact identities and the tool overrides.
inputs:
let
  inherit (inputs)
    self
    nixpkgs
    treefmt-nix
    qshell
    coyote
    ;

  systems = [ "x86_64-linux" ];

  forAllSystems = nixpkgs.lib.genAttrs systems;

  rustManifestSha256 = "sha256-R2zRGLfpNU1h0eHjWkzsSSOQ5brgxA++DAe5i891Lyg=";

  # Deployment manifests require an immutable, clean implementation revision.
  implementationRevision =
    let
      unclean = throw (
        builtins.concatStringsSep " " [
          "R5 deployment bundles require a clean committed"
          "MicroBlossom source revision"
        ]
      );
    in
    self.rev or unclean;

  # Synthetic bundle tests use the template's fixture revision, never deployment provenance.
  bundleTestRevision =
    (builtins.fromJSON (
      builtins.readFile ../src/qshell/contracts/microblossom-d3-coprocessor.template.json
    )).provenance.source_revision;

  v80R5QshellRevision = qshell.rev;

  v80R5CoyoteRevision = coyote.rev;

  v80R5CoyoteNixRevision = qshell.inputs.coyote-nix.rev;

  acceptedR5QshellRevision = inputs.qshell-r5-accepted.rev;

  acceptedR5CoyoteRevision = inputs.qshell-r5-accepted.inputs.coyote.rev;

  acceptedR5CoyoteNixRevision = inputs.qshell-r5-accepted.inputs.coyote-nix.rev;

  acceptedR5DoctorRevision = inputs.qshell-r5-accepted.inputs.doctor-cluster-xilinx.rev;

  acceptedR5ShellCompatibilityId = null;

  acceptedR5ShellExportSha256 = null;

  acceptedR5ShellLockedDcpSha256 = null;

  acceptedCircuitD9Revision = "aba2ba6cc07ce136548c72a9cffae8f981bdfdab";

  acceptedCircuitD9RtlSha256 = "88a5528729eda1f6eae3f27fb89671d39672fcfbe9d697bae1bffb00e95fff4b";

  acceptedCircuitD9ClockDividerSha256 =
    # microblossom_qshell_clock_div2.sv
    "efffb5165a68b4d3fb10b7c62629e86921faf45122ccc33321d60c638db548c3";

  mkVerilator_5_014 =
    pkgs:
    pkgs.verilator.overrideAttrs (_old: rec {
      version = "5.014";
      VERILATOR_SRC_VERSION = "v${version}";
      src = pkgs.fetchFromGitHub {
        owner = "verilator";
        repo = "verilator";
        tag = "v${version}";
        hash = "sha256-cNNVE4JBQGTVNwd6uAjaP0QhsNSbBnZYjD2EAGwxnDw=";
      };
      patches = [ ];
      doCheck = false;
    });

  treefmtEval =
    system:
    let
      pkgs = import nixpkgs { inherit system; };
    in
    treefmt-nix.lib.evalModule pkgs ./treefmt.nix;
in
{
  inherit
    systems
    forAllSystems
    rustManifestSha256
    implementationRevision
    bundleTestRevision
    v80R5QshellRevision
    v80R5CoyoteRevision
    v80R5CoyoteNixRevision
    acceptedR5QshellRevision
    acceptedR5CoyoteRevision
    acceptedR5CoyoteNixRevision
    acceptedR5DoctorRevision
    acceptedR5ShellCompatibilityId
    acceptedR5ShellExportSha256
    acceptedR5ShellLockedDcpSha256
    acceptedCircuitD9Revision
    acceptedCircuitD9RtlSha256
    acceptedCircuitD9ClockDividerSha256
    mkVerilator_5_014
    treefmtEval
    ;
}

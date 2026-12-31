# Examples and the A72 accelerators and Coyote applications.
q:
let
  inherit (q)
    lib
    pkgs
    qshell
    self
    system
    ;

  packages = self.packages.${system};
  # The accelerator of the package microblossom-a72-<name>-vfpga-source.
  a72Accelerator = name: packages."microblossom-a72-${name}-vfpga-source".accelerator;
  layerFusion = variant: a72Accelerator "lattice-surgery-layer-fusion${variant}";
  defaultAccelerator = self.packages.${system}.microblossom-a72-vfpga-source.accelerator;
  latticeSurgery = a72Accelerator "lattice-surgery";
  latticeSurgeryLayerFusion = layerFusion "";
  latticeSurgeryLayerFusionRegisteredBroadcast = layerFusion "-registered-broadcast";
  latticeSurgeryLayerFusionPipelinedMaxGrowable = layerFusion "-pipelined-max-growable";
  latticeSurgeryLayerFusionPipelinedLoop = layerFusion "-pipelined-loop";
  mkExample = qshell.lib.${system}.mkExample;
  a72LayerFusion = latticeSurgeryLayerFusion.coyoteApplicationDirectControl;
  circuitD9LayerFusion = a72Accelerator "circuit-level-d9-layer-fusion";
  a72D9 = circuitD9LayerFusion.coyoteApplicationDirectControl;
  r5D9 = self.packages.${system}.microblossom-circuit-level-d9-v80-r5-app;
in
{
  # Golden image configurations: nix build .#examples.<name>.
  examples = {
    a72-layer-fusion = mkExample {
      name = "a72-layer-fusion";
      description = lib.concatStrings [
        "Lattice-surgery MicroBlossom with layer fusion,"
        " controlled by the V80 A72 through the direct window"
      ];
      images.image = a72LayerFusion.hw;
      extras.boot-image = a72LayerFusion.bootImage;
    };
    a72-d9 = mkExample {
      name = "a72-d9";
      description = lib.concatStrings [
        "Circuit-level d9 MicroBlossom with offloading and layer fusion,"
        " controlled by the V80 A72 through the direct window"
      ];
      images.image = a72D9.hw;
      extras.boot-image = a72D9.bootImage;
    };
    r5-coprocessor = mkExample {
      name = "r5-coprocessor";
      description = "Circuit-level d9 MicroBlossom on the QShell V80 R5 co-processor shell";
      images = {
        shell = r5D9.qshellPackage;
        application = r5D9.applicationPackage;
      };
      extras.package = r5D9;
    };
  };
  # Hardware tests on exactly the example images:
  # nix run .#hardwareTests.<name> -- --board v80 --host rose
  hardwareTests.a72-lattice-surgery = import ./a72-lattice-surgery-hardware-test.nix {
    inherit pkgs lib;
    inherit (qshell.lib.${system}) mkHardwareTest;
    example = self.legacyPackages.${system}.examples.a72-layer-fusion;
    accelerator = latticeSurgeryLayerFusion;
    application = a72LayerFusion;
    simTools = packages.microblossom-a72-sim-tools;
  };
  hardwareTests.a72-d9 = import ./a72-d9-hardware-test.nix {
    inherit pkgs lib;
    inherit (qshell.lib.${system}) mkHardwareTest;
    example = self.legacyPackages.${system}.examples.a72-d9;
    accelerator = circuitD9LayerFusion;
    application = a72D9;
    simTools = packages.microblossom-a72-sim-tools;
  };
  microblossom-a72-accelerator = defaultAccelerator;
  microblossom-a72-lattice-surgery = latticeSurgery;
  microblossom-a72-coyote-application = defaultAccelerator.coyoteApplication;
  microblossom-a72-lattice-surgery-coyote-application = latticeSurgery.coyoteApplication;
  microblossom-a72-lattice-surgery-direct-control-coyote-application =
    latticeSurgery.coyoteApplicationDirectControl;
  microblossom-a72-lattice-surgery-layer-fusion = latticeSurgeryLayerFusion;
  microblossom-a72-lattice-surgery-layer-fusion-coyote-application =
    latticeSurgeryLayerFusion.coyoteApplication;
  microblossom-a72-lattice-surgery-layer-fusion-direct-control-coyote-application =
    latticeSurgeryLayerFusion.coyoteApplicationDirectControl;
  microblossom-a72-lattice-surgery-layer-fusion-registered-broadcast-coyote-application =
    latticeSurgeryLayerFusionRegisteredBroadcast.coyoteApplication;
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-max-growable-coyote-application =
    latticeSurgeryLayerFusionPipelinedMaxGrowable.coyoteApplication;
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-loop-coyote-application =
    latticeSurgeryLayerFusionPipelinedLoop.coyoteApplication;
}

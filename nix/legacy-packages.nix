# Examples and the A72 accelerators and Coyote applications.
q:
let
  inherit (q)
    inputs
    lib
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
  mkExample = inputs.qshell-tests.lib.${system}.mkExample;
  a72LayerFusion = latticeSurgeryLayerFusion.coyoteApplicationDirectControl;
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

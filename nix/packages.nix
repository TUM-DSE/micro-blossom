# Package outputs.
q:
let
  inherit (q)
    a72CircuitD3LayerFusion
    a72CircuitD9LayerFusion
    a72CircuitD3LayerFusionPipelinedLoop
    a72CircuitD3LayerFusionPipelinedMaxGrowable
    a72CircuitD3LayerFusionRegisteredBroadcast
    a72Default
    a72LatticeSurgery
    a72LatticeSurgeryLayerFusion
    a72LatticeSurgeryLayerFusionPipelinedLoop
    a72LatticeSurgeryLayerFusionPipelinedMaxGrowable
    a72LatticeSurgeryLayerFusionRegisteredBroadcast
    circuitD15CapacityOocSynthesis
    circuitD9QshellCoprocessorApp
    circuitD9QshellCoprocessorAppHwSource
    circuitD9QshellCoprocessorProject
    circuitD9QshellU280Integrated
    circuitD9QshellU280IntegratedSynth
    circuitD9V80PhysicalApps
    circuitR5Packages
    coyoteDriverPackages
    d15R5LinkMapExperiment
    d3CoprocessorCompatibilityBundle
    d3Fixture
    d3GoldenDecode
    d3QshellAppHwSource
    d3QshellApps
    d3QshellCoprocessorApp
    d3QshellCoprocessorAppHwSource
    d3QshellCore
    d3QshellGoldenDecode
    d3QshellSimulationHwSource
    d3QshellSimulationPackages
    d3Rtl
    d3V80R5App
    graphMatrix
    graphMatrixPackages
    graphVariantPackages
    legacyR5FirmwareEntry
    microblossomA72
    microblossomA72AcceleratorRtl
    microblossomA72SimE2e
    microblossomA72SimTools
    microblossomA72VfpgaSource
    microblossomD3QshellCoyoteRun
    microblossomD3SimRunner
    microblossomGraphTools
    microblossomHost
    microblossomQshellCoyoteBridge
    microblossomQshellProtocol
    microblossomQshellRouteConfig
    microblossomScala
    microblossomXdb
    qshellU280Shell
    qshellXdbBridges
    qshellXdbRunners
    r5FirmwareEntries
    r5ServiceFirmware
    r5ServiceSource
    simMaxGrowablePipelineLatency
    updateQshellAbi
    verilator_5_014
    windowServicePeers
    windowServiceRtlPeers
    ;
  d9CoprocessorApp = circuitD9QshellCoprocessorApp;
in
{
  default = microblossomHost;
  microblossom-host = microblossomHost;
  microblossom-graph-tools = microblossomGraphTools;
  microblossom-stim-window-d5-window-peer = windowServicePeers."stim-window-d5";
  microblossom-stim-whole-d5-window-peer = windowServicePeers."stim-whole-d5";
  microblossom-stim-window-d5-window-rtl-peer = windowServiceRtlPeers."stim-window-d5";
  microblossom-stim-whole-d5-window-rtl-peer = windowServiceRtlPeers."stim-whole-d5";
  microblossom-stim-window-d5-rtl = graphMatrix."stim-window-d5".rtl;
  microblossom-stim-whole-d5-rtl = graphMatrix."stim-whole-d5".rtl;
  microblossom-stim-window-d5-r5-service-firmware = r5FirmwareEntries."stim-window-d5".firmware;
  microblossom-stim-whole-d5-r5-service-firmware = r5FirmwareEntries."stim-whole-d5".firmware;
  microblossom-scala = microblossomScala;
  microblossom-qshell-protocol = microblossomQshellProtocol;
  microblossom-qshell-coyote-bridge = microblossomQshellCoyoteBridge;
  microblossom-qshell-route-config = microblossomQshellRouteConfig;
  microblossom-d3-qshell-coyote-run = microblossomD3QshellCoyoteRun;
  microblossom-xdb-u280 = microblossomXdb.u280;
  microblossom-xdb-v80 = microblossomXdb.v80;
  microblossom-qshell-u280-xdb-bridge = qshellXdbBridges.u280;
  microblossom-qshell-v80-xdb-bridge = qshellXdbBridges.v80;
  microblossom-d3-qshell-u280-xdb-run = qshellXdbRunners.u280;
  microblossom-d3-qshell-v80-xdb-run = qshellXdbRunners.v80;
  microblossom-d3-sim-runner = microblossomD3SimRunner;
  microblossom-d3-golden-decode = d3GoldenDecode;
  microblossom-a72 = microblossomA72;
  microblossom-a72-sim-tools = microblossomA72SimTools;
  microblossom-a72-sim-e2e = microblossomA72SimE2e;
  microblossom-a72-accelerator-rtl = microblossomA72AcceleratorRtl;
  microblossom-a72-vfpga-source = microblossomA72VfpgaSource // {
    accelerator = a72Default;
  };
  microblossom-a72-lattice-surgery-accelerator-rtl = a72LatticeSurgery.rtl;
  # `.accelerator` is the overridable accelerator these packages come from
  microblossom-a72-lattice-surgery-vfpga-source = a72LatticeSurgery.vfpgaSource // {
    accelerator = a72LatticeSurgery;
  };
  microblossom-a72-lattice-surgery-sim-e2e = a72LatticeSurgery.simE2e;
  microblossom-a72-lattice-surgery-layer-fusion-accelerator-rtl = a72LatticeSurgeryLayerFusion.rtl;
  microblossom-a72-lattice-surgery-layer-fusion-vfpga-source =
    a72LatticeSurgeryLayerFusion.vfpgaSource
    // {
      accelerator = a72LatticeSurgeryLayerFusion;
    };
  microblossom-a72-lattice-surgery-layer-fusion-sim-e2e = a72LatticeSurgeryLayerFusion.simE2e;
  microblossom-a72-circuit-level-d3-layer-fusion-accelerator-rtl = a72CircuitD3LayerFusion.rtl;
  microblossom-a72-circuit-level-d3-layer-fusion-sim-e2e = a72CircuitD3LayerFusion.simE2e;
  microblossom-a72-circuit-level-d9-layer-fusion-accelerator-rtl = a72CircuitD9LayerFusion.rtl;
  microblossom-a72-circuit-level-d9-layer-fusion-vfpga-source =
    a72CircuitD9LayerFusion.vfpgaSource
    // {
      accelerator = a72CircuitD9LayerFusion;
    };
  microblossom-a72-circuit-level-d9-layer-fusion-sim-e2e = a72CircuitD9LayerFusion.simE2e;
  microblossom-a72-lattice-surgery-layer-fusion-registered-broadcast-accelerator-rtl =
    a72LatticeSurgeryLayerFusionRegisteredBroadcast.rtl;
  microblossom-a72-lattice-surgery-layer-fusion-registered-broadcast-vfpga-source =
    a72LatticeSurgeryLayerFusionRegisteredBroadcast.vfpgaSource
    // {
      accelerator = a72LatticeSurgeryLayerFusionRegisteredBroadcast;
    };
  microblossom-a72-lattice-surgery-layer-fusion-registered-broadcast-sim-e2e =
    a72LatticeSurgeryLayerFusionRegisteredBroadcast.simE2e;
  microblossom-a72-circuit-level-d3-layer-fusion-registered-broadcast-sim-e2e =
    a72CircuitD3LayerFusionRegisteredBroadcast.simE2e;
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-max-growable-vfpga-source =
    a72LatticeSurgeryLayerFusionPipelinedMaxGrowable.vfpgaSource
    // {
      accelerator = a72LatticeSurgeryLayerFusionPipelinedMaxGrowable;
    };
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-max-growable-sim-e2e =
    a72LatticeSurgeryLayerFusionPipelinedMaxGrowable.simE2e;
  microblossom-a72-circuit-level-d3-layer-fusion-pipelined-max-growable-sim-e2e =
    a72CircuitD3LayerFusionPipelinedMaxGrowable.simE2e;
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-loop-vfpga-source =
    a72LatticeSurgeryLayerFusionPipelinedLoop.vfpgaSource
    // {
      accelerator = a72LatticeSurgeryLayerFusionPipelinedLoop;
    };
  microblossom-a72-lattice-surgery-layer-fusion-pipelined-loop-sim-e2e =
    a72LatticeSurgeryLayerFusionPipelinedLoop.simE2e;
  microblossom-a72-circuit-level-d3-layer-fusion-pipelined-loop-sim-e2e =
    a72CircuitD3LayerFusionPipelinedLoop.simE2e;
  microblossom-d3-qshell-golden-decode = d3QshellGoldenDecode;
  microblossom-sim-max-growable-pipeline-latency = simMaxGrowablePipelineLatency;
  microblossom-d3-graph = d3Fixture;
  microblossom-d3-rtl = d3Rtl;
  microblossom-d3-qshell-core = d3QshellCore;
  microblossom-d3-qshell-app-hw-source = d3QshellAppHwSource;
  microblossom-d3-qshell-coprocessor-app-hw-source = d3QshellCoprocessorAppHwSource;
  microblossom-d3-qshell-simulation-hw-source = d3QshellSimulationHwSource;
  microblossom-d3-qshell-u280-sim = d3QshellSimulationPackages."microblossom-d3-qshell-u280-sim";
  microblossom-d3-qshell-v80-sim = d3QshellSimulationPackages."microblossom-d3-qshell-v80-sim";
  qshell-u280-shell = qshellU280Shell;
  qshell-u280-shell-synth = qshellU280Shell.coyoteTwoStage.stages.synth;
  microblossom-d3-qshell-u280-app = d3QshellApps.u280;
  microblossom-d3-qshell-v80-app = d3QshellApps.v80;
  microblossom-d3-qshell-v80-coprocessor-app = d3QshellCoprocessorApp;
  microblossom-d3-r5-service-contract = legacyR5FirmwareEntry.graphContract;
  microblossom-d3-r5-service-source = r5ServiceSource;
  microblossom-d3-r5-service-firmware = r5ServiceFirmware;
  microblossom-circuit-level-d15-r5-link-map-experiment = d15R5LinkMapExperiment;
  microblossom-d3-v80-coprocessor-compatibility-bundle = d3CoprocessorCompatibilityBundle;
  microblossom-d3-v80-r5-app = d3V80R5App;
  microblossom-d3-v80-r5-app-synth = d3QshellCoprocessorApp.coyoteTwoStage.stages.synth;
  microblossom-d3-v80-r5-app-routed = d3QshellCoprocessorApp.coyoteTwoStage.stages.routed;
  microblossom-d3-v80-r5-firmware = r5ServiceFirmware;
  microblossom-d3-qshell-u280-app-synth = d3QshellApps.u280.coyoteTwoStage.stages.synth;
  microblossom-circuit-level-d9-qshell-u280-integrated-strict = circuitD9QshellU280Integrated;
  microblossom-circuit-level-d9-qshell-u280-integrated-strict-synth =
    circuitD9QshellU280IntegratedSynth;
  microblossom-d3-qshell-v80-app-synth = d3QshellApps.v80.coyoteTwoStage.stages.synth;
  microblossom-circuit-level-d9-qshell-v80-app-congestion-spread-strict =
    circuitD9V80PhysicalApps.congestionSpread;
  microblossom-circuit-level-d9-qshell-v80-app-timing-driven-strict =
    circuitD9V80PhysicalApps.timingDriven;
  microblossom-d3-qshell-v80-coprocessor-app-synth =
    d3QshellCoprocessorApp.coyoteTwoStage.stages.synth;
  microblossom-circuit-level-d9-qshell-v80-coprocessor-app-hw-source =
    circuitD9QshellCoprocessorAppHwSource;
  microblossom-circuit-level-d13-coyote-hw-source =
    graphMatrix."circuit-level-d13".hostDrivenHwSource;
  microblossom-circuit-level-d9-qshell-v80-coprocessor-app-nonstrict = d9CoprocessorApp;
  microblossom-circuit-level-d9-qshell-v80-coprocessor-app-nonstrict-routed =
    circuitD9QshellCoprocessorApp.coyoteTwoStage.stages.routed;
  microblossom-circuit-level-d9-qshell-v80-coprocessor-app-project =
    circuitD9QshellCoprocessorProject;
  microblossom-circuit-level-d9-qshell-v80-coprocessor-app-synth =
    circuitD9QshellCoprocessorApp.coyoteTwoStage.stages.synth;
  update-qshell-abi = updateQshellAbi;
  microblossom-circuit-level-d15-v80-app-ooc-synth = circuitD15CapacityOocSynthesis;
  verilator-5_014 = verilator_5_014;
}
// graphMatrixPackages
// graphVariantPackages
// circuitR5Packages
// coyoteDriverPackages

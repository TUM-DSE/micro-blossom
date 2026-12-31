# Hardware test of the R5 co-processor example: circuit-level d9 MicroBlossom
# decoded by the V80's Cortex-R5 #0 on the example's QShell co-processor shell
# and vFPGA.
#
# The image's own firmware is loaded, its endpoint bound (core halted) and
# QShell's service and route configured; every corpus case is decoded once and
# must equal the expected record byte for byte; then every case is decoded
# `repetitions` times in one bridge process (rounds continue), each response
# byte-exact, the host round trip reported but not gated; then the route is
# torn down, the binding quiesced and unbound. QDMA error registers must stay
# zero throughout.
#
# Expected records: the RTL co-simulation of the image's accelerator RTL over
# the corpus, turned into response records by the firmware's own response
# builder, each a valid decode with SolverSerial's minimum weight.
{
  pkgs,
  lib,
  mkHardwareTest,
  # examples.r5-coprocessor: images.shell, images.application
  example,
  # the circuit-level-d9 R5 application entry (firmware, source, contract,
  # runner, corpus RTL co-simulation)
  service,
  # the Rust service with the software accelerator, host build
  modelLibrary,
  bridge,
  routeConfig,
  repetitions ? 2000,
}:
let
  tools = ./r5-hardware-test;
  firstRound = 1;
  # The route-configuration and bridge tools read the application's decoder
  # contract: the bundle the example's application package belongs to.
  bundle = example.extras.package;

  expected = pkgs.runCommand "microblossom-r5-d9-hardware-test-expected" {
    nativeBuildInputs = [
      pkgs.python3
      pkgs.stdenv.cc
    ];
    TOOLS = tools;
    SOURCE = service.source;
    CONTRACT = service.contractRoot;
    MODEL_LIBRARY = "${modelLibrary}/lib/libmicroblossom_r5_service.a";
    CORPUS = ../src/cpu/r5-service-rust/src/materializer.rs;
    COSIM = service.rtlCosimCorpus;
    GRAPH_ID = "${service.spec.id}-v1";
    FIRST_ROUND = firstRound;
    REPETITIONS = repetitions;
  } "bash ${tools}/expected.sh";

  program =
    name: script:
    pkgs.writeShellApplication {
      name = "microblossom-r5-d9-${name}";
      runtimeInputs = [ pkgs.python3 ];
      text = ''exec python3 -I ${tools}/${script} "$@"'';
    };
  decode = program "decode" "r5_decode.py";
  latency = program "latency" "r5_latency.py";
  route = program "route" "r5_route.py";
  routeCommand = operation: [
    (lib.getExe route)
    operation
    "--route-config"
    (lib.getExe routeConfig)
    "--decoder-contract"
    "${bundle}/metadata/decoder-contract.json"
    "--graph-contract"
    "${service.contractRoot}/graph-service-contract.json"
    "--route"
    "${expected}/route.json"
  ];
in
mkHardwareTest {
  name = "r5-d9";
  board = "v80";
  images.r5 = {
    inherit example;
    image = "shell";
  };
  # Placed only; its traffic goes through the R5.
  applications.d9 = { };
  partials = [
    {
      image = "r5";
      region = 0;
      application = "d9";
      package = example.images.application;
    }
  ];
  steps = [
    {
      name = "load";
      image = "r5";
      firmware = {
        package = service.firmware;
        place = [ "d9" ];
      };
    }
    {
      name = "bind";
      bind.route = {
        configure = routeCommand "configure";
        teardown = routeCommand "teardown";
      };
    }
    {
      name = "decode";
      host = {
        command = [
          (lib.getExe decode)
          "--runner"
          "${service.runnerPackage}/bin/${service.runnerBinary}"
          "--bridge"
          (lib.getExe bridge)
          "--cases"
          "${expected}/runner-cases.txt"
          "--first-round"
          (toString firstRound)
        ];
        outputs.records = "${expected}/decode.records";
        timeoutSeconds = 600;
      };
    }
    {
      name = "latency";
      host = {
        command = [
          (lib.getExe latency)
          "--bridge"
          (lib.getExe bridge)
          "--cases"
          "${expected}/latency-cases.txt"
          "--repetitions"
          (toString repetitions)
          "--route"
          "${expected}/route.json"
          "--graph"
          "d9"
        ];
        outputs.conditions = "${expected}/latency.conditions";
        timeoutSeconds = 3600;
      };
    }
    {
      name = "unbind";
      unbind = { };
    }
  ];
}
// {
  inherit expected;
}

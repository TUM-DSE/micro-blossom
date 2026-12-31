# Hardware test of the A72 circuit-level d9 example: MicroBlossom with
# offloading and layer fusion on the d=9 circuit-level memory graph (the R5
# co-processor's graph), decoded by the board's A72 through the direct control
# window with the posted /dev/vfpga-user mapping.
#
#   yardstick-<case>   the six d9 cases of the R5 comparison (empty, two
#                      singletons, a direct pair, four defects, a tie pair),
#                      one set each, batch decode, 1000 passes: the per-case
#                      decode latency of the A72
#   stim-p1e-03        the first 10,000 Stim shots at p = 0.001, layer fusion
#                      with the 9 rounds released 1 us apart by the load-stall
#                      emulator, one pass: the latency after the last round
#                      (accelerator timer, A72_LATENCY phase=last_round)
#
# Expected results: fusion-blossom's minimum weights for every case; for the
# batch decodes also the matchings of the accelerator's RTL simulation
# (Verilator, the same RTL as the image). The control path, mapping,
# accelerator identity and decode summary are compared too. Latency is
# reported, not gated.
{
  pkgs,
  lib,
  mkHardwareTest,
  # examples.a72-d9: images.image = the application's hw, extras.boot-image
  example,
  # the accelerator (config, decoder, rtl, simE2e) and its Coyote application
  # with the direct control window ({ hw, bootImage, software })
  accelerator,
  application,
  # microblossom_a72_reference
  simTools,
  sets ? ./fixtures/circuit-level-d9-sets,
  yardstick ? [
    "empty"
    "singleton-v0"
    "singleton-v432"
    "direct-pair"
    "four-defect"
    "tie-pair"
  ],
  yardstickRepeat ? 1000,
}:
let
  graph = accelerator.config.graph;
  reference = "${simTools}/bin/microblossom_a72_reference";
  share = "/usr/share/microblossom";
  yardstickSet = name: "${sets}/yardstick-${name}.defects";

  # The yardstick cases as one set, decoded by the A72 binary against the
  # simulated accelerator (batch); its weights must equal fusion-blossom's.
  yardstickSim = pkgs.runCommand "microblossom-a72-d9-hardware-test-sim-yardstick" { } ''
    export HOME=$TMPDIR
    # The d=9 accelerator's Verilator build alone takes about three hours.
    export MICROBLOSSOM_SIM_CACHE=$TMPDIR/sim-cache
    cat ${lib.concatMapStringsSep " " yardstickSet yardstick} > cases.defects
    ${lib.getExe accelerator.simE2e} --skip-contract --workdir "$TMPDIR/sim" --timeout 21600 \
      --cases-file cases.defects --repeat 2 --corrections > sim.log 2>&1 \
      || { tail -50 sim.log; exit 1; }
    grep -q '^A72_COMPARE .* mismatches=0$' sim.log
    grep -q '^A72_RTL_PARITY identical ' sim.log
    grep -q '^A72_PREMATCH .* mismatches=0 ' sim.log
    grep -q '^A72_HARDWARE .* offloading=1$' "$TMPDIR/sim/decode.a72.log"
    cmp "$TMPDIR/sim/cases.defects" cases.defects
    mkdir -p "$out"
    cp sim.log "$TMPDIR"/sim/{expected.txt,decode.a72.log,layers.txt} "$out/"
  '';

  configs = {
    batch = {
      name = "batch-direct-posted";
      mode = "batch";
    };
    layer-fusion = {
      name = "layer-fusion-direct-posted";
      mode = "layer-fusion";
    };
  };

  conditions = c: cases: info: ''
    printf '%s\n' "window path=direct fallback=none" "mapping kind=posted fallback=none" \
      "hardware info=${info} offloading=1" "mode ${c.mode}" \
      "summary cases=${toString cases} accelerator_errors=0 repeat_mismatches=0"
  '';

  # Per yardstick case: weights and RTL matchings of its line of the
  # simulation (renumbered to index 0); for the Stim set fusion-blossom's
  # weights; the conditions; the accelerator's identity words; the layer table.
  expected = pkgs.runCommand "microblossom-a72-d9-hardware-test-expected" { } (
    ''
      mkdir -p "$out"
      info=$(sed -n 's/^A72_HARDWARE info=\([0-9a-f,]*\) .*/\1/p' ${yardstickSim}/decode.a72.log)
      [ -n "$info" ]
      echo "$info" > "$out/identity"
      ${reference} layers ${graph} "$out/layers.txt" > /dev/null
      cmp ${yardstickSim}/layers.txt "$out/layers.txt"
    ''
    + lib.concatImapStrings (
      i: name:
      let
        index = toString (i - 1);
      in
      ''
        mkdir "$out/yardstick-${name}"
        sed -n 's/^index=${index} /index=0 /p' ${yardstickSim}/expected.txt \
          > "$out/yardstick-${name}/weights"
        sed -n 's/^A72_CASE index=${index} \(defects=[^ ]* matching=[^ ]*\) .*/index=0 \1/p' \
          ${yardstickSim}/decode.a72.log > "$out/yardstick-${name}/matchings"
        [ "$(wc -l < "$out/yardstick-${name}/weights")" = 1 ]
        [ "$(wc -l < "$out/yardstick-${name}/matchings")" = 1 ]
        ${reference} expected ${graph} ${yardstickSet name} own.txt > /dev/null
        cmp own.txt "$out/yardstick-${name}/weights"
        ${conditions configs.batch 1 "$info"} > "$out/yardstick-${name}/conditions"
      ''
    ) yardstick
    + ''
      mkdir "$out/stim-p1e-03"
      ${reference} expected ${graph} ${sets}/stim-p1e-03.defects \
        "$out/stim-p1e-03/weights" > /dev/null
      cases=$(wc -l < "$out/stim-p1e-03/weights")
      [ "$cases" = 10000 ]
      ${conditions configs.layer-fusion "$cases" "$info"} > "$out/stim-p1e-03/conditions"
    ''
  );

  # The A72 Linux of the boot image, with the decoder, the graph, its layer
  # table and the sets appended to the initramfs.
  linux =
    let
      inherit (application.software) kernel linuxDtb initramfs;
    in
    pkgs.runCommand "microblossom-a72-d9-hardware-test-linux" { } ''
      mkdir -p "$out"
      ln -s ${kernel}/Image "$out/Image"
      ln -s ${linuxDtb}/v80-coyote-apu-linux.dtb "$out/v80-coyote-apu-linux.dtb"
      {
        echo "dir /usr/share 0755 0 0"
        echo "dir ${share} 0755 0 0"
        echo "dir ${share}/sets 0755 0 0"
        echo "file /usr/bin/microblossom-a72 ${accelerator.decoder}/bin/microblossom-a72 0755 0 0"
        echo "file ${share}/graph.json ${graph} 0644 0 0"
        echo "file ${share}/layers.txt ${expected}/layers.txt 0644 0 0"
        ${lib.concatMapStrings (name: ''
          echo "file ${share}/sets/yardstick-${name}.defects ${yardstickSet name} 0644 0 0"
        '') yardstick}
        echo "file ${share}/sets/stim-p1e-03.defects ${sets}/stim-p1e-03.defects 0644 0 0"
      } > extra.list
      ${kernel}/bin/gen_init_cpio extra.list > extra.cpio
      cat ${initramfs}/initramfs.cpio extra.cpio > "$out/initramfs.cpio"
    '';

  process = pkgs.writeShellApplication {
    name = "microblossom-a72-hardware-test-result";
    runtimeInputs = [ pkgs.python3 ];
    text = ''exec python3 -I ${./a72-hardware-test-result.py} "$@"'';
  };

  decodeCommand =
    set: c: repeat:
    lib.concatStringsSep " " (
      [
        "microblossom-a72"
        "--mmio-dev /dev/vfpga-user"
        "--mmio-window direct"
        "--mmio-size 0x10000"
        "--readout-base 0x8000"
        "--timer-hz 250e6"
        "--graph ${share}/graph.json"
        "--layers ${share}/layers.txt"
      ]
      ++ lib.optional (
        c.mode == "layer-fusion"
      ) "--layer-fusion --round-interval-ns 1000 --arrival-delay-ns 1000"
      ++ [
        "--repeat ${toString repeat}"
        "decode ${share}/sets/${set}.defects"
      ]
    );

  step =
    {
      set,
      c,
      repeat,
      timeoutSeconds,
    }:
    {
      name = "${set}-${c.name}";
      image = "d9";
      console = {
        command = decodeCommand set c repeat;
        process = [
          (lib.getExe process)
          "--reference"
          reference
          "--graph"
          "${graph}"
          "--cases"
          "${sets}/${set}.defects"
        ]
        ++ lib.optional (c.mode == "batch") "--matchings";
        outputs = {
          weights = "${expected}/${set}/weights";
          conditions = "${expected}/${set}/conditions";
        }
        // lib.optionalAttrs (c.mode == "batch") { matchings = "${expected}/${set}/matchings"; };
        inherit timeoutSeconds;
      };
    };
in
# The expected results are exposed for building them before the images.
(mkHardwareTest {
  name = "a72-d9";
  board = "v80";
  images.d9 = {
    inherit example;
    image = "image";
    pdi = "${application.bootImage}/bitstreams/cyt_top_apu.pdi";
    driver = false;
    apu = {
      inherit linux;
      inherit (application.software) bootTool;
    };
    # MicroBlossom's hardware information words in vFPGA 0's user window
    # (BAR4 + 0x120000 + 8), as the simulated accelerator reports them.
    identity = {
      bar = 4;
      offset = "0x120008";
      words = "${expected}/identity";
    };
  };
  applications = { };
  partials = [ ];
  steps =
    map (
      name:
      step {
        set = "yardstick-${name}";
        c = configs.batch;
        repeat = yardstickRepeat;
        timeoutSeconds = 600;
      }
    ) yardstick
    ++ [
      # About 3.5 MB of decode log over the 115200 baud console.
      (step {
        set = "stim-p1e-03";
        c = configs.layer-fusion;
        repeat = 1;
        timeoutSeconds = 1800;
      })
    ];
})
// {
  inherit expected linux;
}

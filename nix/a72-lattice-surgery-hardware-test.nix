# Hardware test of the A72 lattice-surgery example: the d=3 Z-Z lattice-surgery
# syndrome sets decoded by the board's A72 on the example's MicroBlossom vFPGA
# (layer fusion, offloading, direct A72 control window).
#
# Every set is decoded three ways, 100 passes each:
#   batch-shell-strict          every round present, the shell control window,
#                               strict /dev/mem mapping (the access path of
#                               rose runs r03/r04)
#   batch-direct-posted         every round present, the direct A72 control
#                               window, posted /dev/vfpga-user mapping
#   layer-fusion-direct-posted  rounds arriving 1 us apart (load-stall
#                               emulator), the decoder fusing them as they
#                               arrive; direct window, posted mapping
# Expected results: fusion-blossom's minimum weights for every case, and for
# batch decodes the matchings of the accelerator's RTL simulation (Verilator,
# the same RTL as the image). The control path, mapping, accelerator identity
# and decode summary are compared too. Latency is reported, not gated.
{
  pkgs,
  lib,
  mkHardwareTest,
  # examples.a72-layer-fusion: images.image = the application's hw, extras.boot-image
  example,
  # the accelerator (config, decoder, rtl, simE2e) and its Coyote application
  # with the direct control window ({ hw, bootImage, software })
  accelerator,
  application,
  # microblossom_a72_reference
  simTools,
  sets ? ./fixtures/lattice-surgery-sets,
  setNames ? [
    "p1e-03"
    "p5e-03"
    "p1e-02"
  ],
  repeat ? 100,
}:
let
  graph = accelerator.config.graph;
  reference = "${simTools}/bin/microblossom_a72_reference";
  share = "/usr/share/microblossom";

  # The set decoded by the A72 binary against the simulated accelerator, on
  # the modeled A72 timeline; its results must equal fusion-blossom's.
  simulate =
    set: mode:
    pkgs.runCommand "microblossom-a72-lattice-surgery-hardware-test-sim-${set}-${mode}" { } ''
      export HOME=$TMPDIR
      ${lib.getExe accelerator.simE2e} --skip-contract --workdir "$TMPDIR/sim" --timeout 7200 \
        --cases-file ${sets}/${set}.defects --repeat 2 --corrections \
        ${lib.optionalString (mode == "layer-fusion") "--layer-fusion"} > sim.log 2>&1 \
        || { tail -50 sim.log; exit 1; }
      grep -q '^A72_COMPARE .* mismatches=0$' sim.log
      grep -q '^A72_RTL_PARITY identical ' sim.log
      grep -q '^A72_PREMATCH .* mismatches=0 ' sim.log
      grep -q '^A72_HARDWARE .* offloading=1$' "$TMPDIR/sim/decode.a72.log"
      ${
        if mode == "layer-fusion" then
          "grep -q '^A72_LAYER_FUSION layers=' \"$TMPDIR/sim/decode.a72.log\""
        else
          "! grep -q '^A72_LAYER_FUSION layers=' \"$TMPDIR/sim/decode.a72.log\""
      }
      cmp "$TMPDIR/sim/cases.defects" ${sets}/${set}.defects
      mkdir -p "$out"
      cp sim.log "$TMPDIR"/sim/{expected.txt,decode.a72.log,layers.txt} "$out/"
    '';

  configs = [
    {
      name = "batch-shell-strict";
      mode = "batch";
      window = "shell";
      mapping = "strict";
      device = "/dev/mem";
    }
    {
      name = "batch-direct-posted";
      mode = "batch";
      window = "direct";
      mapping = "posted";
      device = "/dev/vfpga-user";
    }
    {
      name = "layer-fusion-direct-posted";
      mode = "layer-fusion";
      window = "direct";
      mapping = "posted";
      device = "/dev/vfpga-user";
    }
  ];

  # Per set: fusion-blossom's weights, the RTL matchings of the batch decode,
  # and the conditions every configuration must report; the accelerator's
  # identity words; the graph's layer table.
  expected = pkgs.runCommand "microblossom-a72-lattice-surgery-hardware-test-expected" { } (
    ''
      mkdir -p "$out"
      info=""
    ''
    + lib.concatMapStrings (
      set:
      let
        batch = simulate set "batch";
        fusion = simulate set "layer-fusion";
      in
      ''
        mkdir "$out/${set}"
        cmp ${batch}/expected.txt ${fusion}/expected.txt
        cp ${batch}/expected.txt "$out/${set}/weights"
        sed -n 's/^A72_CASE \(index=[0-9]* defects=[^ ]* matching=[^ ]*\) .*/\1/p' \
          ${batch}/decode.a72.log > "$out/${set}/matchings"
        [ "$(wc -l < "$out/${set}/matchings")" = "$(wc -l < "$out/${set}/weights")" ]
        set_info=$(sed -n 's/^A72_HARDWARE info=\([0-9a-f,]*\) .*/\1/p' ${batch}/decode.a72.log)
        [ -z "$info" ] || [ "$info" = "$set_info" ]
        info=$set_info
        cases=$(sed -n 's/^A72_SUMMARY cases=\([0-9]*\) .*/\1/p' ${batch}/decode.a72.log)
        [ -e "$out/layers.txt" ] || cp ${batch}/layers.txt "$out/"
        cmp ${batch}/layers.txt "$out/layers.txt"
        cmp ${fusion}/layers.txt "$out/layers.txt"
        ${lib.concatMapStrings (c: ''
          printf '%s\n' \
            "window path=${c.window} fallback=none" \
            "mapping kind=${c.mapping} fallback=none" \
            "hardware info=$info offloading=1" \
            "mode ${c.mode}" \
            "summary cases=$cases accelerator_errors=0 repeat_mismatches=0" \
            > "$out/${set}/conditions-${c.name}"
        '') configs}
      ''
    ) setNames
    + ''
      echo "$info" > "$out/identity"
    ''
  );

  # The A72 Linux of the boot image, with the decoder, the graph, its layer
  # table and the sets appended to the initramfs.
  linux =
    let
      inherit (application.software) kernel linuxDtb initramfs;
    in
    pkgs.runCommand "microblossom-a72-lattice-surgery-hardware-test-linux" { } ''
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
        ${lib.concatMapStrings (set: ''
          echo "file ${share}/sets/${set}.defects ${sets}/${set}.defects 0644 0 0"
        '') setNames}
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
    set: c:
    lib.concatStringsSep " " (
      [
        "microblossom-a72"
        "--mmio-dev ${c.device}"
        "--mmio-window ${c.window}"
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
in
mkHardwareTest {
  name = "a72-lattice-surgery";
  board = "v80";
  images.lattice-surgery = {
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
  steps = lib.concatMap (
    set:
    map (c: {
      name = "${set}-${c.name}";
      image = "lattice-surgery";
      console = {
        command = decodeCommand set c;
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
          conditions = "${expected}/${set}/conditions-${c.name}";
        }
        // lib.optionalAttrs (c.mode == "batch") { matchings = "${expected}/${set}/matchings"; };
        timeoutSeconds = 900;
      };
    }) configs
  ) setNames;
}

# Circuit-level d=9 syndrome sets

Syndromes on the circuit-level d=9 memory graph (`circuit-level-d9`, 433
vertices, 1737 edges, 73 virtual; graph sha256 9582b1c0…, the R5
co-processor's graph), in the embedded defects format: little-endian `u32`
vertex indices, each syndrome terminated by `0xffffffff`.

| File | Cases | sha256 |
|---|---|---|
| `yardstick-empty.defects` | no defect | ad95131bc0b799c0b1af477fb14fcf26a6a9f76079e48bf090acb7e8367bfd0e |
| `yardstick-singleton-v0.defects` | vertex 0 | 5981693c8df83eea16da42a0f748facb299546688544a0c2887ed5ffbf086e86 |
| `yardstick-singleton-v432.defects` | vertex 432 | ddaebb0956b8ff0ecc8de7d61234b6f321d7ec7a62ad746a1d5f6364ab9f5906 |
| `yardstick-direct-pair.defects` | 0, 3 | db158ef975fc3c32c23ab5bc349f5260d6800c08657db074572112d1e4e3e03b |
| `yardstick-four-defect.defects` | 0, 147, 294, 432 | 1600b6a710201eb6e776f72d4119520407689b588f23d33ca6efc8bf2e3c00ed |
| `yardstick-tie-pair.defects` | 0, 6 | 5be077c6458273e69747f7df7d368394852d2ecfc21298184094513705c06e19 |
| `stim-p1e-03.defects` | first 10,000 Stim shots at p = 0.001 | ce747a03e2433e1ebe9a2183da88d8c38d051f635ccaeba3873f60c390832ace |

The yardstick cases are the six golden d9 cases of the R5 co-processor (the
same-graph comparison of the A72 and the R5). The Stim shots are the first
10,000 of the 50,000-shot set the A72 decoded with layer fusion on the V80
(9 rounds, 1 µs apart).

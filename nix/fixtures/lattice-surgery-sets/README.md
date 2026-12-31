# Lattice-surgery syndrome sets

Syndromes of the d=3 Z-Z lattice-surgery program whose decoding graph is
`../lattice-surgery-zz-d3-si1000-p0.001.json` (two rotated patches: 3 memory,
3 merged, split, 3 memory rounds; SI1000 noise). Each file holds the first
1000 shots of the 50,000-shot corpus sampled at that physical error rate by
QShell's lattice-surgery evaluation (`evaluation/lattice-surgery`), in the
embedded defects format: little-endian `u32` vertex indices, each syndrome
terminated by `0xffffffff`. They are the sets the A72 decoded on the V80 in
the camera-ready runs.

| File | p | sha256 |
|---|---|---|
| `p1e-03.defects` | 0.001 | 17e452bc2e7d6e0e7552d562d49ab070f3c3265a0be55a1cee96ec798e03d2f1 |
| `p5e-03.defects` | 0.005 | e115afb915b18345ecd4cae5b7330c0fea96eed5a22f1d3a990d0664f7dab27f |
| `p1e-02.defects` | 0.01 | 979800c2bcd3f9bc9f4ff083ac972c89fbbbf4ea08c4d2a6bfc96f68ae0471b9 |

All three are decoded on the p = 0.001 graph, which the accelerator is built for.

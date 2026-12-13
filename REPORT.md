# The Matrix-Multiply Unit — Mini-Project Part 1 Report

Khyathi Sri Basireddy — Roll Number: 2023102065

## 1. Measurements

Time = cycles × logic_depth (finish time). Cost = cells × logic_depth (area × delay). Design C2 is an extra variant, described below the table; it is not one of the three required designs.

| Metric                    | Design A | Design B | Design C | C2 (extra) |
|---|---:|---:|---:|---:|
| W1 cycles | 40,961 | 53,249 | 41,985 | 41,473 |
| W1 stalls | 1 | 12,289 | 1,025 | 513 |
| W2 cycles | 299,009 | 397,313 | 300,033 | 299,521 |
| W2 stalls | 1 | 98,305 | 1,025 | 513 |
| Cells | 113,160 | 32,524 | 33,059 | 59,971 |
| Logic depth | 71 | 54 | 54 | 58 |
| W1 Time (cycles × depth) | 2,908,231 | 2,875,446 | 2,267,190 | 2,405,434 |
| W2 Time (cycles × depth) | 21,229,639 | 21,454,902 | 16,201,782 | 17,372,218 |
| Cost (cells × depth) | 8,034,360 | 1,756,296 | 1,785,186 | 3,478,318 |
| MACs/request (W1, W2) | 6.4, 7.014 (identical across | designs) | | |
| Correctness | PASS | PASS | PASS | PASS |

Sorting by different columns gives different winners:

- **Design A** has the fewest cycles and stalls, but the deepest logic (71) and by far the most cells, so it loses on both Time and Cost.
- **Design B** has the lowest Cost and the fewest cells, but the most cycles and stalls.
- **Design C** has the lowest Time on both W1 and W2, at a Cost only 1.6% above B's.

**Design C2 (extra, not one of the three required designs).** C2 is Design C, but its multiply engine does two steps of the sum per cycle instead of one. Everything else is the same: two copies of A and B, a Mul is accepted in one cycle, and ReadC still waits for the engine to finish. Because each cycle does more work, a Mul now takes ℓ = 2 cycles instead of ℓ = 4. This cuts the wait at the end of each output tile in half (from 4 × 256 = 1,024 cycles to 2 × 256 = 512). The downside is that each cycle now has twice as much arithmetic to do, so the design uses more cells and has a longer logic depth. We include C2 to help explain the trade-offs in Sections 3 and 4. It is not one of our candidate designs.

## 2. Predictions vs. measurement

**Setup.** A K-tile is 8 loads and 1 Mul (9 requests, 64 MACs). ℓ is the number of cycles a Mul occupies the arithmetic: ℓ = 1 for A, ℓ = 4 for B and C. Since cycles = requests + stalls, a cycles-per-tile prediction is a stall prediction. Both workloads have 256 output tiles and K/4 K-tiles per output tile (16 for W1, 128 for W2).

| Design | Cycles per K-tile | Predicted total cycles | W1 predicted | W1 measured | W2 predicted | W2 measured |
|---|---|---|---:|---:|---:|---:|
| A | 8 + ℓ = 9 | #req + 1 | 40,961 | 40,961 | 299,009 | 299,009 |
| B | 8 + ℓ = 12 | #req + (ℓ − 1) · #Mul + 1 | 53,249 | 53,249 | 397,313 | 397,313 |
| C (first guess) | max(9, ℓ + 1) = 9 | #req + 1 | 40,961 | 41,985 | 299,009 | 300,033 |

**A and B held exactly.** In A a Mul takes one cycle, so nothing waits and the only stall is the final response landing one cycle after the last request. In B the Mul rule does not dequeue until its last step, so the FIFO head stays `Mul` for ℓ cycles and no load can start: ℓ − 1 = 3 stall cycles on every Mul.

**C was wrong by exactly ℓ × 256 = 1,024 cycles.** We expected the next tile's loads, which write the other bank, to hide the Mul completely. The missed case is the last Mul of each output tile: only ReadC requests follow it, and a ReadC must wait for the Mul to finish, because C has one copy and an overlapping read could return a partial sum (§3 of the spec). That exposes all ℓ cycles once per output tile: for ℓ ≤ 8, cycles per output tile = (#K-tiles) · 9 + ℓ + 16, so total stalls = ℓ · 256 + 1 = 1,025. The stall count is the same on W1 and W2 because it scales with output tiles, not depth. As a consistency check, the extra variant C2 (Section 1) has ℓ = 2, and the formula gives 2 · 256 + 1 = 513, which matches the measured 513.

**Ranking predictions.** Cell count: predicted A ≫ C ≳ B (A has 64 multipliers against 16 for B and C; C adds a second bank of A and B); measured 113,160 (A), 33,059 (C), 32,524 (B), which matches. Logic depth: predicted A > C ≳ B (A sums four products per cycle, B and C add one; C also has a bank-select mux); measured 71 (A), 54 (B), 54 (C). A is the deepest as predicted, but B and C are equal, so C was not deeper than B. Section 3 explains what sets the longest path.

## 3. Answers

**Did your prediction hold?** A and B matched exactly. C missed by ℓ × 256 = 1,024 cycles (4 cycles per output tile): the last Mul of each output tile is followed by ReadC requests, which must wait for the engine to finish.

**Where do your cycles go?** Stalls = cycles − requests.

- A: 1 (the last response lands a cycle after the last request).
- B: 12,289 (W1) and 98,305 (W2), which is (ℓ − 1) = 3 per Mul plus 1, because the Mul holds the queue head for ℓ cycles and no load can start. That is 23.1% and 24.7% of B's cycles.
- C: 1,025 on both workloads, which is ℓ = 4 per output tile plus 1, only where a Mul is followed by ReadC. That is 2.44% (W1) and 0.34% (W2) of C's cycles.

**Why is MACs-per-request the same for all three designs?** It counts requests and MACs, not cycles. All three designs receive the same request stream: a tile is 8 loads and 1 Mul, which is 64 MACs per 9 requests (7.11), and the ReadC requests add requests without adding MACs, giving 262,144 / 40,960 = 6.400 (W1) and 2,097,152 / 299,008 = 7.014 (W2). Internal parallelism changes how many cycles the requests take, never how many there are. To move it, the interface must change: carry more data per request, or name a whole tile or K-loop in one request (Appendix A: 3 requests per tile, about 64 / 3 ≈ 21 MACs per request).

**What sets your longest path?** One output is `C[i][j] + Σ (l = 0..3) A[i][l] · B[l][j]`. In A, as written, this is one multiply followed by four additions in series, all in one cycle; in B and C it is one multiply and one addition per cycle. The multiply is the same in all three, so the summation over K sets the difference: the 17 extra levels (71 vs 54) come from its additional additions. This is inferred from the code and the measured depths, since `area-delay.sh` reports only the length of the longest path. Fewer multipliers is not the cause: B and C have a quarter of A's multipliers, but their depth is lower because they add once per cycle. C2 shows the reverse: two multiply-adds per cycle raised depth from 54 to 58.

**What happens when a LoadA arrives while a Mul is in progress?** The spec's §3 requires the same responses as a one-at-a-time execution, so the Mul must keep using the A it was issued with. B makes the load wait: the Mul stays at the head of the queue until its last step, which costs ℓ − 1 = 3 stall cycles per Mul. C lets the load write the second bank while the Mul reads the first, which costs 256 extra flip-flops (33,059 vs 32,524 cells); ReadC still waits for the Mul, since C has only one copy of the result.

**Why does W2 cost more than W1 per unit of readout, but less per MAC?**

- **Per readout, W2 costs more.** Both workloads have the same 4,096 ReadC requests, but W2 does 8 times the work between readouts (128 Muls against 16), so cycles per ReadC rise: A 10.00 → 73.00, B 13.00 → 97.00, C 10.25 → 73.25.
- **Per MAC, W2 costs less.** Readout is a smaller share of the requests (1.37% against 10%), so cycles per MAC fall: A 0.1563 → 0.1426 (−8.8%), B 0.2031 → 0.1895 (−6.7%), C 0.1602 → 0.1431 (−10.7%).
- **Most sensitive: C. Least sensitive: B.** C's stalls (1,025) are fixed by the 256 output tiles, so they shrink from 2.44% of its cycles on W1 to 0.34% on W2. B's stalls grow with the number of Muls, so they stay near 24% (23.1% and 24.7%).

**How wide does the accumulator have to be?** Let K = 4 be the products summed per Mul and N the number of Muls between readouts. Nothing clears C except a ReadC, so the worst case is K·N same-signed products, each of magnitude up to 2^(2·(W_ELEM − 1)). This needs

> W_ACC ≥ 2·W_ELEM + ⌈log₂(K·N)⌉, i.e. N ≤ 2^(W_ACC − 2·W_ELEM) / K.

At W_ACC = 16: N ≤ 2⁰ / 4 = 1/4, so not even one Mul is safe (one worst-case Mul gives 4 · 128² = 65,536, which needs 18 bits). At 32 bits, N ≤ 16,384. W2 needs N = 128, which needs at least 25 bits, so 24 bits is not safe in the worst case and 32 is the next standard width.

**When does a DMA-fed unit stop being instruction-bound?** *Memory bandwidth.* With DMA, one descriptor names a whole tile, so instruction supply stops being the limit and memory bandwidth takes over. An S × S × S tile moves 2S² bytes for S³ MACs, which is S/2 MACs per byte. At S = 4 that is 2 MACs per byte, so a unit doing 64 MACs per cycle at 1 GHz needs 32 GB/s. The unit is therefore memory-bound from the start, at S = 4, unless memory can supply that. For the same 64 GMAC/s the need falls as 128/S GB/s (16 at S = 8, 8 at S = 16), so larger tiles relieve it.
*OS guarantee.* Page pinning: the pages named by an in-flight transfer must not move or be swapped out. The spec's §2 interface needs no such guarantee, because every byte passes through a register the CPU already owns.

**When BSV does not do what you expect.** `make schedule` on Design C reports no conflicts between its five rules. The loads fire in the same cycle as `rl_mul_step`, because the schedule runs the engine's read before the load's write. `rl_read_c` and `rl_mul_step` both use `rg_c`, but their guards (`!rg_busy` and `rg_busy`) are never true together, so ReadC simply waits for the engine: the ℓ = 4 cycle wait that gives the 1,025 stalls. Since bsc schedules whole rules, C splits the Mul into `rl_mul_start`, which accepts it in one cycle, and `rl_mul_step`, which runs the steps under `rg_busy`. A single multi-cycle rule would hold the Mul at the queue head and block the loads, as in B.

## 4. Final Design Choice

**Design C, under the priority of minimising total time (cycles × depth).** C has the lowest Time on both workloads: 22% below A and 21% below B on W1, and about 24% below both on W2 (16,201,782 vs. 21,229,639 and 21,454,902). It gets there with B's logic depth (54) and only 535 more cells than B (+1.6%), the price of a second bank of A and B. A has the fewest cycles, but a depth of 71 and 3.4 times C's cells.

**Strongest argument against.** On the Cost axis B is slightly better (1,756,296 vs. 1,785,186) and simpler, so if area were the priority B would win. C's gain also needs deep accumulation: B stalls 3n cycles per output tile and C stalls 4 (n = K-tiles per output tile), so C only wins for n ≥ 2. **Rebuttal:** both workloads have n ≥ 16.
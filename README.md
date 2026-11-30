# DAB Converter – Fixed-Gain PI Voltage Control (800 V → 400 V, 2 kW, 100 kHz)

MATLAB/Simulink models and design scripts for a **dual active bridge (DAB)** DC–DC converter with
**single phase shift (SPS)** modulation and one **fixed-gain PI voltage controller** that keeps its
performance over a wide operating range.

The plant gain of a DAB changes with the operating point. Over the range used here (input ±15 %,
load ±25 %, output 400–500 V) it changes by a factor of **6.2**, so gains tuned only at the nominal
point settle in up to 63 ms. This project checks the closed-loop poles at all **103 reachable
operating points** and picks one pair of gains that meets the specifications at every one of them.

<p align="center">
  <img src="docs/figures/circuit.png" width="70%" alt="DAB converter circuit">
</p>

## Specifications

| Parameter | Value |
| --- | --- |
| Input / output voltage | 800 V / 400 V |
| Rated power | 2 kW |
| Switching frequency | 100 kHz |
| Transformer turns ratio | 2 : 1 |
| Series inductance L<sub>r</sub> | 220 µH |
| Output capacitance C<sub>o</sub> | 104.17 µF |
| Load R<sub>o</sub> | 80 Ω |
| MOSFET on-resistance | 0.1 Ω |
| Nominal phase shift | 30° |

## Controller

* Averaged model: G(s) = b / (s + a), with the gain b depending on V<sub>in</sub> and on the operating phase shift.
* Specifications: damping ratio ζ ≥ 0.69 and 2 % settling time t<sub>s</sub> ≤ 30 ms at **every** operating point.
* Selected gains: **K<sub>p</sub> = 0.0066, K<sub>i</sub> = 1.1** (set by the weakest point: 680 V, 60 Ω, 450 V).
* Sampled PI (once per switching period, 10 µs), output limited to 0–90°, clamping anti-windup, zero-order hold.

<p align="center">
  <img src="docs/figures/control.png" width="70%" alt="Control loop">
</p>

<p align="center">
  <img src="docs/figures/design_map.png" width="45%" alt="Settling time and damping at the 103 operating points">
  <br><em>Settling time and damping ratio at the 103 operating points: nominal-point gains vs. selected gains</em>
</p>

## Results (Simulink, switching-level, 20 ns step)

**Open loop (φ = 30°)**

| Quantity | Calculated | Simulated |
| --- | --- | --- |
| Output voltage | 404 V | 402.6 V |
| Load current | 5.05 A | 5.03 A |
| Inductor voltage pulse | ±1608 V | ≈ ±1605 V |
| Inductor current peak | 3.09 A | 3.09 A |
| Capacitor current | +1 / −11 A | +1 / −11 A |
| Settling time | 42 ms | 40 ms |

**Closed loop** (change applied at 0.1 s, removed at 0.2 s)

| Test | Max / min V<sub>o</sub> (V) | Settling time (ms) | Phase shift | ISE (0.1 s / 0.2 s) |
| --- | --- | --- | --- | --- |
| Reference 400 → 500 V | 505.5 / 398.4 | 18.3 | 40.0° | 12.86 / 9.03 |
| Input 800 → 900 V | 407.0 / 393.2 | 16.4 | 25.6° | 0.30 / 0.30 |
| Load 80 → 100 Ω | 411.9 / 388.6 | 19.1 | 22.7° | 0.87 / 0.85 |

Overshoot stays below 3 % and the output settles in under 20 ms in all three tests.

<p align="center">
  <img src="results/figures/cl_test1.png" width="32%" alt="Reference tracking">
  <img src="results/figures/cl_test2.png" width="32%" alt="Input voltage variation">
  <img src="results/figures/cl_test3.png" width="32%" alt="Load variation">
</p>

## Repository layout

```
simulations/   MATLAB/Simulink models and scripts
design/        design_map.py – checks ts and ζ at all 103 operating points
results/       figures (PDF + PNG) and the ISE table from the MATLAB run
verification/  stand-alone C switching simulator used as a cross-check
docs/          project report, presentation and the circuit / control diagrams (TikZ)
```

## How to run

**MATLAB / Simulink** (R2020a or newer, Simscape Electrical), inside `simulations/`:

```matlab
make_dab_100kHz_models    % builds dab_cl_improved_100kHz.slx (about 1 min)
run_improved_100kHz       % open-loop check + 3 closed-loop tests, figures and ISE table
dab_open_loop_sim         % optional: open-loop waveforms without Simulink
```

Each closed-loop test runs for 0.3 s with a 20 ns step, so it takes several minutes.

**Design check** (Python 3, NumPy, Matplotlib):

```bash
cd design && python design_map.py
```

**Cross-check simulator** (C):

```bash
cd verification
gcc -O2 -o dabsim dab_switching_sim.c -lm
TEST=1 OUT=test1.csv ./dabsim          # TEST 0 = open loop, 1 = reference, 2 = input, 3 = load
python analyse_results.py test1.csv
```

## Team

Department of Electrical Engineering, National Institute of Technology Rourkela.

## License

MIT – see [LICENSE](LICENSE).

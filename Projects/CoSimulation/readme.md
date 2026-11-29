# QSPICE Co-Simulation

A collection of closed-loop co-simulation examples connecting **Qorvo QSPICE** (simulating a continuous-time analog plant) with **MATLAB**, **Simulink**, **GNU Octave**, and **Python**. Every example in the [CoSimulation repository](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation) solves the same discrete-time PI control benchmark so you can compare workflows side by side—or adapt the reusable universal TCP block to your own algorithms.

---

## Two Integration Workflows

* **C-Code Generation (Native DLL):** Export standalone ANSI C89/C90 code from MATLAB or Simulink and compile it with QSPICE's built-in Digital Mars C++ compiler (`dmc.exe`) into a fast native `.dll`.
* **Live TCP/IP Co-Simulation (`127.0.0.1:55000`):** Stream data in real time between QSPICE's built-in Berkeley Socket API and a local MATLAB, GNU Octave, or Python server. Sample-edge alignment is enforced with `Trunc()` (`t_tol = 1 ns`) and `*ForKeeps` gating so the external controller evaluates strictly at each discrete sample interval (`Ts`).

---

## Project Directory

| Folder | Integration Method | Tools Required | What's Inside |
| :--- | :--- | :--- | :--- |
| [`0_Qspice_Standalone_pi_block`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/0_Qspice_Standalone_pi_block) | Native C++ C-Block | QSPICE only | Fast reference baseline implementing the discrete PI controller directly in `pi_block.cpp`. |
| [`MATLAB_QSPICE_Integration`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/MATLAB_QSPICE_Integration) | CodeGen DLL & Live TCP | QSPICE, MATLAB (R2021a+ for TCP; MATLAB/Simulink Coder for CodeGen) | Four examples: `01_MATLAB_CodeGen`, `02_Simulink_CodeGen` (`ert.tlc`/`grt.tlc`), `03_TCP_CoSimulation`, and [`04_TCP_CoSimulation_Universal`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/MATLAB_QSPICE_Integration/04_TCP_CoSimulation_Universal). |
| [`Octave_QSPICE_Integration`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/Octave_QSPICE_Integration) | Live TCP/IP | QSPICE, GNU Octave (`instrument-control`) | Open-source TCP co-simulation for both the PI benchmark (`01_TCP_CoSimulation`) and the universal block (`02_TCP_CoSimulation_Universal`). |
| [`Python_QSPICE_Integration`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/Python_QSPICE_Integration) | Live TCP/IP | QSPICE, Python (standard library only) | Zero-dependency Python TCP server for [`01_TCP_CoSimulation`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/Python_QSPICE_Integration/01_TCP_CoSimulation) and [`02_TCP_CoSimulation_Universal`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/Python_QSPICE_Integration/02_TCP_CoSimulation_Universal). |

---

## Shared Closed-Loop Benchmark (`my_circuit.qsch`)

All examples share the same closed-loop schematic so waveforms (`V(ref)`, `V(out)`, `V(err)`, `V(u)`) match across every environment:

* **Step Reference (`V1`):** 0 V to 1 V step (`PWL 0 0 20u 1`)
* **Error Subtractor (`X3`):** Computes `err = ref - out`
* **Discrete-Time PI Controller (`X1`):** `kp = 0.8`, `ki = 1200`, sampling period `Ts = 50 µs` (20 kHz)
* **Continuous-Time Plant (`X2`):** 2nd-order Laplace transfer function (natural frequency $\omega_n = 3162\text{ rad/s} \approx 503\text{ Hz}$, damping ratio $\zeta = 0.632$, `IC = 0`)
* **Transient Analysis:** `.tran 10m`

---

## Universal Co-Simulation Template (`TcpUniversal`)

Want to test your own control law or DSP algorithm without touching C++ socket code? Use the `TcpUniversal` block (`TcpUniversal.qsym` + `tcpuniversal.cpp`), included in the MATLAB, Octave, and Python universal folders:

* **8 Inputs & 8 Outputs:** `in1`–`in8` and `out1`–`out8`
* **8 User Parameters + Sample Rate:** `TcpParam1`–`TcpParam8` plus `Ts`
* **8 Persistent States:** `s1`–`s8` inside `mUniversal.m` (MATLAB/Octave) or `pyUniversal.py` (Python), automatically reset (`rst`) at the start of every QSPICE run

Just drop `TcpUniversal` into your schematic, edit `mUniversal.m` or `pyUniversal.py`, and run.

---

## Quick Start

> **Important:** Place the project folder in a path with **no spaces** (for example, `C:\Qspice_Demo\`, not `C:\My Projects\Qspice Demo\`) so QSPICE's `dmc.exe` compiler builds the C-Block DLL cleanly.

### 1. Standalone C++ Baseline
Open `my_circuit.qsch` in [`0_Qspice_Standalone_pi_block`](https://github.com/KSKelvin-Github/Qspice/tree/main/Projects/CoSimulation/0_Qspice_Standalone_pi_block) and click **Run**—QSPICE automatically compiles `pi_block.cpp` into `pi_block.dll`.

### 2. MATLAB / Simulink Code Generation
1. Run `matlab_codegen.m` (`01_MATLAB_CodeGen`) or `pi_simulink_generation.m` (`02_Simulink_CodeGen`) to generate the ANSI C89/C90 files.
2. Open `my_circuit.qsch` in QSPICE and click **Run**.

### 3. Live TCP/IP Co-Simulation (MATLAB, GNU Octave, or Python)
1. **Start the TCP server first** in your chosen environment:
   * **MATLAB:** Run `matlab_tcp_server_java.m` or `matlab_tcp_server_tcpserver.m`.
   * **GNU Octave:** Install/load `instrument-control` (`pkg install -forge instrument-control`) and run `octave_tcp_server_tcpserver.m`.
   * **Python:** Run `python python_tcp_server.py` (supports `--port 55000`, `--quiet`, and `--once`).
2. **Run QSPICE:** Open `my_circuit.qsch` in the matching folder and click **Run**.

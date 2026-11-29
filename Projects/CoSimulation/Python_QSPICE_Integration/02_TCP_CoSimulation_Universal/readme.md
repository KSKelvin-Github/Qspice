# QSPICE Universal TCP Co-Simulation (Python)

A plug-and-play discrete-time TCP co-simulation template between **QSPICE** and **Python**. It is designed for quick functional evaluation of custom control or signal-processing algorithms without setting up code generation or rewriting C++ interface code for every new experiment.

![alt text](./screen-capture.png)

## Overview

The `TcpUniversal` QSPICE C-Block provides a fixed, general-purpose interface over a local TCP socket (`127.0.0.1:55000`):

- **8 Inputs:** `in1` .. `in8`
- **8 Outputs:** `out1` .. `out8`
- **8 User Parameters:** `TcpParam1` .. `TcpParam8`
- **Sampling Period:** `Ts`
- **8 Persistent States:** `s1` .. `s8` inside `pyUniversal.py` (automatically reset at the start of every QSPICE run)

To test a new algorithm, you only need to edit **Section 3** of `pyUniversal.py`—no C++ recompilation or server restart required.

## Repository Files

| File | Description |
| :--- | :--- |
| `my_circuit.qsch` | Demo QSPICE closed-loop schematic (2nd-order plant with a Forward-Euler PI controller on channel 1). |
| `TcpUniversal.qsym` | Reusable QSPICE symbol for the 8-in / 8-out / 8-parameter `TcpUniversal` DLL block. |
| `tcpuniversal.cpp` | QSPICE C++ Berkeley Socket client compiled automatically by QSPICE into `tcpuniversal.dll` (with zero-order-hold outputs `out_hold[8]`). |
| `pyUniversal.py` | Discrete-time algorithm module in Python (`pyUniversal(in_vec, param, Ts, rst, t)`). |
| `python_tcp_universal_server.py` | Persistent Python TCP server using built-in `socket` and `struct` with `TCP_NODELAY` enabled (standard library only, no external packages required). |

## Prerequisites

- **QSPICE** (Windows)
- **Python 3.9+** (standard library only; no `pip install` packages required)
- **No spaces in the working directory path** (e.g., use `C:\Qspice_Demo\`, not `C:\My Projects\Qspice Demo\`).

## Co-Simulation Workflow

1. **Start the local TCP server** (keep it running in the background; press `Ctrl+C` in the terminal to stop):
   ```bash
   python python_tcp_universal_server.py
   ```
2. **Run the QSPICE simulation:**
   - Open `my_circuit.qsch` in QSPICE and click **Run**.
   - QSPICE automatically compiles `tcpuniversal.cpp` into a `.dll` and connects to the running Python server over `127.0.0.1:55000`.
3. **Iterate on your algorithm without restarting the server:**
   - Edit **Section 3** of `pyUniversal.py`, save the file, and rerun the simulation in QSPICE.
   - `python_tcp_universal_server.py` automatically hot-reloads `pyUniversal.py` (`importlib.reload`) and resets `s1..s8` on every new QSPICE connection.

## Technical Notes

- **Discrete-Time Execution:** `TcpUniversal` behaves as a discrete control block that updates once per sampling period `Ts`. Using QSPICE's `Trunc()` hook and `*ForKeeps` flag, it only communicates with Python on accepted, non-hypothetical timesteps and holds `out_hold[0..7]` between sample instants.
- **Binary Protocol (Little-Endian, `127.0.0.1:55000`):**
  - **QSPICE → Server (156 bytes):** `int32` command (`PORT_EVALUATE = 2`) followed by 19 `float64` values `[t, in1..in8, TcpParam1..TcpParam8, Ts, rst]`.
  - **Server → QSPICE (64 bytes):** 8 `float64` values `[out1..out8]`.
- **Console Speed Tip:** Pass `--quiet` (or `--print-every N`) to `python_tcp_universal_server.py` to reduce or disable console printing for faster long runs:
  ```bash
  python python_tcp_universal_server.py --quiet
  ```

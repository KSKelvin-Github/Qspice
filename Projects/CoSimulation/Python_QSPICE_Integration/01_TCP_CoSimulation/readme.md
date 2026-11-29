# Python–QSPICE TCP Co-Simulation (Berkeley Socket API)

Real-time closed-loop co-simulation between **Qorvo QSPICE** and **Python** using QSPICE's built-in **Berkeley Socket API** (`127.0.0.1:55000`). This project runs a discrete-time Proportional-Integral (PI) controller natively in Python (`pi_controller.py`) using only the Python standard library—with zero MATLAB/Octave licensing, no C-code generation step, and no external Winsock or pip packages.

![alt text](./screen-capture.png)

## Project Files

| File | Description |
| :--- | :--- |
| **`my_circuit.qsch`** | QSPICE closed-loop schematic with a step reference (`V1`), error subtractor (`X3`), `PI_block` C-Block (`X1`), and a continuous-time 2nd-order Laplace plant (`X2`). |
| **`pi_block.cpp`** | QSPICE C++ client using the native Berkeley Socket API (`BerkeleySocket`, `SocketSend`, `SocketRecv`, `SocketClose`, `ConfigureBuffer`). Samples at period $T_s$ on accepted (`*ForKeeps`) timesteps, holds the output (`u_hold`) between sample instants, and uses `Trunc()` ($t_{\text{tol}} = 1\text{ ns}$) to align solver steps to discrete sample edges. |
| **`python_tcp_server.py`** | Persistent Python TCP server listening on `127.0.0.1:55000` with `TCP_NODELAY` enabled (`socket` + `struct`). Detects QSPICE disconnect (EOF) immediately, resets `pi_controller` state and the listening loop between runs, and releases port `55000` cleanly on `Ctrl+C`. |
| **`pi_controller.py`** | Discrete-time Forward-Euler PI controller (`PIController` class and `pi_controller()` function) with persistent integrator state (`integ_state`) and synchronous reset (`rst > 0.5`). |

## Closed-Loop Benchmark Parameters

This demo simulates a closed-loop digital PI controller regulating a continuous-time 2nd-order system over `.tran 10m`:

* **Reference Input (`V1`):** Step from $0\text{ V}$ to $1\text{ V}$ (`PWL 0 0 20u 1`)
* **Error Summer (`X3`):** $e(t) = V(\text{ref}) - V(\text{out})$
* **2nd-Order Plant (`X2`):**
  $$G(s) = \frac{\omega_n^2}{s^2 + 2\zeta\omega_n s + \omega_n^2}$$
  with $\omega_n = 3162\text{ rad/s}$ ($f_n \approx 503\text{ Hz}$), $\zeta = 0.632$, and $\text{IC} = 0$.
* **Discrete PI Controller (`X1` / `pi_controller.py`):**
  $$I[k] = I[k-1] + K_i T_s e[k], \qquad u[k] = K_p e[k] + I[k]$$
  configured on the schematic with $K_p = 0.8$, $K_i = 1200$, and $T_s = 50\ \mu\text{s}$ ($f_s = 20\text{ kHz}$).

## Requirements & One-Time Setup

* **QSPICE:** Standard QSPICE installation with its built-in Digital Mars C++ compiler (`dmc`).
* **Python:** Python 3.9+ (uses only built-in standard library modules: `socket`, `struct`, `argparse`, `time`, `sys`). No `pip install` packages are required.

## How to Run

1. **Start the Python TCP Server:**
   Open a terminal in this project folder and run:
   ```bash
   python python_tcp_server.py
   ```
   Keep it running in the background once the console displays:
   ```text
   Python TCP Server running on 127.0.0.1:55000 (Press Ctrl+C to stop).

   Waiting for QSPICE simulation... (Ctrl+C to terminate)
   ```

2. **Run the QSPICE Simulation:**
   Open `my_circuit.qsch` in QSPICE and click **Run**.
   * QSPICE automatically compiles `pi_block.cpp` into `pi_block.dll` (manual build command: `dmc -mn -WD -o pi_block.cpp kernel32.lib`).
   * QSPICE connects to `127.0.0.1:55000`, exchanges discrete sample packets with Python across the $10\text{ ms}$ transient simulation, and plots `V(err)`, `V(u)`, `V(ref)`, and `V(out)`.

3. **Repeated Runs & Stopping:**
   * **Re-run freely:** When QSPICE finishes, Python immediately detects the closed socket (EOF), prints `Simulation finished (... steps in ... s -> ... ms/step). Resetting server...`, calls `reset_pi_controller()`, and waits for your next QSPICE run. `pi_block.cpp` also sends `rst = 1.0` on the first sample step of each run.
   * **Stop the server:** Press **`Ctrl+C`** in the terminal (the `with socket.socket(...)` context manager automatically closes and releases port `55000`).

## TCP Binary Protocol (Little-Endian)

Packets use QSPICE's native `ConfigureBuffer()` / `SocketSend()` / `SocketRecv()` framing and are decoded in Python via precompiled `struct.Struct` formats (`<i`, `<6d`, `<d`):

* **QSPICE $\rightarrow$ Python ($52\text{ bytes}$ per sample step):**
  * $4\text{ bytes}$ (`int32`): Command code (`PORT_EVALUATE = 2`)
  * $48\text{ bytes}$ ($6 \times \text{float64}$): `[t, err, kp, ki, Ts, rst]`
* **Python $\rightarrow$ QSPICE ($8\text{ bytes}$ per sample step):**
  * $8\text{ bytes}$ ($1 \times \text{float64}$): `[u]` (computed PI controller output)

## Console Logging & CLI Options

`python_tcp_server.py` supports command-line flags for logging and port configuration:

```bash
python python_tcp_server.py --quiet          # Disable per-step console printing for maximum speed
python python_tcp_server.py --print-every 5  # Print Step 1 and every 5th step thereafter (default: 10)
python python_tcp_server.py --port 55000     # Override listening port (default: 55000)
python python_tcp_server.py --once           # Exit automatically after one simulation run
```

## Troubleshooting

* **`OSError: [WinError 10048] Only one usage of each socket address ...`:** Port `55000` is still held by another server instance (Python, MATLAB, or Octave). Close the existing terminal/server or run on another port before restarting.
* **`Failed to connect to Python server on localhost:55000`:** Ensure `python python_tcp_server.py` is running and showing `Waiting for QSPICE simulation...` *before* clicking **Run** in QSPICE.
* **C++ Compilation Error in QSPICE:** Verify that the full working directory path contains no spaces and right-click `PI_block` $\rightarrow$ **C++ Interface** $\rightarrow$ **Compile C++** to inspect the compiler output.

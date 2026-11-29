# Python – QSPICE TCP Co-Simulation

Python : https://www.python.org/
`Free, open-source, standard-library-only TCP co-simulation with zero external packages`

Closed-loop co-simulation between **QSPICE** and **Python** over a local TCP connection (`127.0.0.1:55000`) using QSPICE's built-in **Berkeley Socket API** and Python's standard-library **`socket`** and **`struct`** modules (`TCP_NODELAY` enabled). This setup runs discrete-time control and signal-processing algorithms natively in Python without requiring MATLAB, Simulink Coder, or third-party Python packages.

![alt text](./02_TCP_CoSimulation_Universal/screen-capture.png)

## Projects Included

| Folder | Description |
| :--- | :--- |
| **`01_TCP_CoSimulation`** | Fixed-interface discrete-time PI controller demo (`pi_block.cpp`, `pi_controller.py`, `python_tcp_server.py`, `my_circuit.qsch`). |
| **`02_TCP_CoSimulation_Universal`** | Universal 8-in / 8-out / 8-parameter discrete-time template (`tcpuniversal.cpp`, `mUniversal.py`, `python_tcp_universal_server.py`, `TcpUniversal.qsym`, `my_circuit.qsch`) with automatic hot-reloading of `mUniversal.py` on every new QSPICE run. |

## Requirements & Setup

1. **Space-Free Path:** Place all project files in a folder path with **no spaces** (e.g., `C:\Qspice_Python_Demo\`).
2. **Python 3.9+:** Install Python (standard library only—no `pip install` packages required).
   ```bash
   python --version
   ```
3. **QSPICE:** Standard QSPICE installation with its built-in Digital Mars C++ compiler (`dmc`).

## Quick Start

1. Open a terminal in the target project subfolder (`01_TCP_CoSimulation` or `02_TCP_CoSimulation_Universal`) and start the Python TCP server:
   ```bash
   # For 01_TCP_CoSimulation:
   python python_tcp_server.py

   # For 02_TCP_CoSimulation_Universal:
   python python_tcp_universal_server.py
   ```
2. Open `my_circuit.qsch` in QSPICE and click **Run** to compile the C++ Berkeley Socket client and co-simulate with Python over `127.0.0.1:55000`.
3. Press **`Ctrl+C`** in the terminal to stop the server cleanly.

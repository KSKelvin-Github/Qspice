"""
Universal 8-in / 8-out / 8-param discrete-time Python function
for QSPICE TcpUniversal TCP co-simulation.

Python port of pyUniversal.m:
    out = pyUniversal(in_vec, param, Ts, rst, t)

Input Arguments:
    in_vec - Sequence of 8 floats: QSPICE block inputs     [in1 .. in8]
    param  - Sequence of 8 floats: QSPICE block parameters [TcpParam1 .. TcpParam8]
    Ts     - Discrete sampling period (s)
    rst    - Synchronous reset flag (> 0.5 resets all persistent states to 0.0)
    t      - Current QSPICE simulation time (s)

Output:
    List of 8 floats: QSPICE block outputs [out1 .. out8]

Persistent States:
    s1 .. s8 retain internal memory across consecutive sample periods Ts.
    All 8 states are automatically zeroed on the first step of each
    QSPICE run (rst > 0.5) and whenever the Python server accepts a new
    TCP connection (or hot-reloads pyUniversal.py).
"""

from typing import List, Optional, Sequence

# =========================================================================
# 1. Persistent State Variables (8 States)
# =========================================================================
_initialized: bool = False
s1: float = 0.0
s2: float = 0.0
s3: float = 0.0
s4: float = 0.0
s5: float = 0.0
s6: float = 0.0
s7: float = 0.0
s8: float = 0.0


def reset_states() -> None:
    """Reset all 8 persistent state variables to 0.0."""
    global _initialized, s1, s2, s3, s4, s5, s6, s7, s8
    _initialized = False
    s1 = s2 = s3 = s4 = s5 = s6 = s7 = s8 = 0.0


def pyUniversal(
    in_vec: Sequence[float],
    param: Sequence[float],
    Ts: float,
    rst: float,
    t: float,
) -> List[float]:
    """Execute one discrete-time step of the universal 8x8x8 algorithm."""
    global _initialized, s1, s2, s3, s4, s5, s6, s7, s8

    if not _initialized or rst > 0.5:
        s1 = s2 = s3 = s4 = s5 = s6 = s7 = s8 = 0.0
        _initialized = True

    # =====================================================================
    # 2. Unpack 8 Inputs & 8 Parameters (Optional Convenience Aliases)
    # =====================================================================
    in1, in2, in3, in4, in5, in6, in7, in8 = in_vec
    p1, p2, p3, p4, p5, p6, p7, p8 = param

    # =====================================================================
    # 3. User Algorithm (Replace with your custom discrete-time logic)
    # =====================================================================
    # Default example: Forward-Euler PI controller on channel 1
    #   in1 -> error signal, p1 -> kp, p2 -> ki, s1 -> integrator state, out1 -> u
    s1 = s1 + p2 * Ts * in1
    out1 = p1 * in1 + s1

    # Unused channels default to 0.0 (assign as needed)
    out2 = 0.0
    out3 = 0.0
    out4 = 0.0
    out5 = 0.0
    out6 = 0.0
    out7 = 0.0
    out8 = 0.0

    # =====================================================================
    # 4. Pack 8 Outputs
    # =====================================================================
    return [out1, out2, out3, out4, out5, out6, out7, out8]
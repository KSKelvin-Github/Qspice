"""
Discrete-time Forward-Euler PI controller with synchronous reset.

Python port of pi_controller.m for QSPICE TCP co-simulation.
"""

from typing import Optional


class PIController:
    """Stateful discrete-time Forward-Euler PI controller."""

    def __init__(self) -> None:
        self.integ_state: Optional[float] = None

    def reset(self) -> None:
        """Reset the internal integrator state."""
        self.integ_state = None

    def step(self, err: float, kp: float, ki: float, Ts: float, rst: float) -> float:
        """Compute one discrete-time PI control step.

        Args:
            err: Control error signal (setpoint minus feedback).
            kp:  Proportional gain.
            ki:  Integral gain.
            Ts:  Discrete sampling period (s).
            rst: Reset control flag (> 0.5 resets integrator state to 0.0).

        Returns:
            Computed controller output command u.
        """
        if self.integ_state is None or rst > 0.5:
            self.integ_state = 0.0

        # Accumulate integral term using Forward-Euler discrete integration
        self.integ_state += ki * Ts * err

        # Sum proportional and integral terms to compute controller output
        u = kp * err + self.integ_state
        return u


# Module-level default instance to mirror MATLAB's persistent variable behavior
_default_controller = PIController()


def reset_pi_controller() -> None:
    """Clear the persistent integrator state (equivalent to 'clear pi_controller')."""
    _default_controller.reset()


def pi_controller(err: float, kp: float, ki: float, Ts: float, rst: float) -> float:
    """Compute one discrete-time Forward-Euler PI step with persistent state.

    Matches the exact signature and numerical behavior of pi_controller.m:
        u = pi_controller(err, kp, ki, Ts, rst)
    """
    return _default_controller.step(err, kp, ki, Ts, rst)
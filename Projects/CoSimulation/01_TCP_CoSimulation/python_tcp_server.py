#!C:\Users\%USERNAME%\AppData\Local\Microsoft\WindowsApps\python.exe
# =========================================================================
# Python High-Speed TCP Co-Simulation Server for QSPICE
# =========================================================================
# Description:
#   Runs a persistent local TCP server on 127.0.0.1:55000 using Python's
#   built-in socket and struct modules with TCP_NODELAY enabled for low
#   per-step latency (no third-party packages required).
#
#   Executes pi_controller.py natively in Python.
#
# Binary Protocol (Little-Endian):
#   Receive from QSPICE (52 bytes for PORT_EVALUATE):
#     - 4 bytes  (int32)  : Command code (PORT_EVALUATE = 2)
#     - 48 bytes (6x f64) : [t, err, kp, ki, Ts, rst]
#   Send to QSPICE (8 bytes):
#     - 8 bytes  (1x f64) : [u] (computed PI controller output)
#
# Usage:
#   1. Run this script in a terminal first:
#        python python_tcp_server.py
#      (Optional flags: --port 55000 --quiet --once)
#   2. Open and run my_circuit.qsch in QSPICE.
#   3. Press Ctrl+C in the terminal to stop the server.
# =========================================================================

import argparse
import socket
import struct
import sys
import time
from typing import Optional

from pi_controller import pi_controller, reset_pi_controller

# =========================================================================
# 1. Protocol Constants & Default Configuration
# =========================================================================
PORT_EVALUATE = 2
PORT_MAX_STEPSIZE = 3
PORT_TRUNCATE = 4

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 55000
DEFAULT_PRINT_EVERY = 10  # Print console update every N received packets

# Precompiled little-endian struct formats for minimal per-step overhead
STRUCT_CMD = struct.Struct("<i")     # 4 bytes: int32 command code
STRUCT_EVAL = struct.Struct("<6d")   # 48 bytes: [t, err, kp, ki, Ts, rst]
STRUCT_DOUBLE = struct.Struct("<d")  # 8 bytes: single float64
STRUCT_TRUNC = struct.Struct("<7d")  # 56 bytes: [t, err, kp, ki, Ts, rst, dt]


def recv_exact(conn: socket.socket, num_bytes: int) -> Optional[bytes]:
    """Read exactly num_bytes from a TCP socket, or return None on clean EOF."""
    buf = bytearray(num_bytes)
    view = memoryview(buf)
    received = 0
    while received < num_bytes:
        n = conn.recv_into(view[received:])
        if n == 0:
            return None
        received += n
    return bytes(buf)


def handle_client(
    conn: socket.socket,
    verbose: bool = True,
    print_every: int = DEFAULT_PRINT_EVERY,
) -> tuple[int, float]:
    """Serve one complete QSPICE simulation run over an accepted TCP connection."""
    # Disable Nagle's algorithm for immediate 8-byte reply transmission
    conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)

    # Reset persistent state as an extra safeguard on every new connection
    reset_pi_controller()
    print("QSPICE connected! Co-simulation running...")

    if verbose:
        print(
            f"\n{'Step':>5s} | {'t (s)':>8s} | {'err':>9s} | "
            f"{'kp':>6s} | {'ki':>6s} | {'Ts':>6s} | {'rst':>3s} | {'u (out)':>9s}"
        )
        print("-" * 70)

    step_count = 0
    t_start = time.perf_counter()

    try:
        while True:
            cmd_raw = recv_exact(conn, STRUCT_CMD.size)
            if cmd_raw is None:
                break

            (cmd,) = STRUCT_CMD.unpack(cmd_raw)

            if cmd == PORT_EVALUATE:
                payload = recv_exact(conn, STRUCT_EVAL.size)
                if payload is None:
                    break
                t, err, kp, ki, Ts, rst = STRUCT_EVAL.unpack(payload)

                # Compute one discrete PI step in Python and send 8-byte reply
                u = pi_controller(err, kp, ki, Ts, rst)
                conn.sendall(STRUCT_DOUBLE.pack(u))
                step_count += 1

                if verbose and (step_count == 1 or step_count % print_every == 0):
                    print(
                        f"{step_count:5d} | {t:8.4f} | {err:9.4f} | "
                        f"{kp:6.2f} | {ki:6.2f} | {Ts:6.3f} | {rst:3.0f} | {u:9.4f}"
                    )

            elif cmd == PORT_MAX_STEPSIZE:
                payload = recv_exact(conn, STRUCT_DOUBLE.size)
                if payload is None:
                    break
                conn.sendall(STRUCT_DOUBLE.pack(1e308))

            elif cmd == PORT_TRUNCATE:
                payload = recv_exact(conn, STRUCT_TRUNC.size)
                if payload is None:
                    break
                conn.sendall(STRUCT_DOUBLE.pack(1e308))

            else:
                print(f"Warning: Unknown command code {cmd}; closing connection.")
                break
    except (ConnectionResetError, BrokenPipeError, OSError):
        # QSPICE closed or reset the socket at the end of the simulation
        pass

    elapsed = time.perf_counter() - t_start
    return step_count, elapsed


def run_server(
    host: str = DEFAULT_HOST,
    port: int = DEFAULT_PORT,
    verbose: bool = True,
    print_every: int = DEFAULT_PRINT_EVERY,
    once: bool = False,
) -> None:
    """Start the TCP co-simulation server and handle QSPICE connections."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as server_socket:
        server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        server_socket.bind((host, port))
        server_socket.listen(1)
        server_socket.settimeout(0.5)  # 500 ms accept timeout so Ctrl+C stays responsive

        print(f"Python TCP Server running on {host}:{port} (Press Ctrl+C to stop).")

        try:
            while True:
                print("\nWaiting for QSPICE simulation... (Ctrl+C to terminate)")
                conn = None
                while conn is None:
                    try:
                        conn, _addr = server_socket.accept()
                    except socket.timeout:
                        continue

                with conn:
                    step_count, elapsed = handle_client(
                        conn, verbose=verbose, print_every=print_every
                    )

                ms_per_step = (elapsed / max(step_count, 1)) * 1000.0
                print(
                    f"Simulation finished ({step_count} steps in {elapsed:.3f} s "
                    f"-> {ms_per_step:.2f} ms/step). Resetting server..."
                )

                if once:
                    break
        except KeyboardInterrupt:
            print("\nServer stopped by user (Ctrl+C).")


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Python High-Speed TCP Co-Simulation Server for QSPICE."
    )
    parser.add_argument(
        "positional_port",
        nargs="?",
        type=int,
        default=None,
        help="Optional port number (supports QSPICE auto-launch convention).",
    )
    parser.add_argument(
        "--host",
        default=DEFAULT_HOST,
        help=f"Bind address (default: {DEFAULT_HOST}).",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=None,
        help=f"TCP port to listen on (default: {DEFAULT_PORT}).",
    )
    parser.add_argument(
        "--quiet",
        action="store_true",
        help="Disable per-step console printing for maximum simulation speed.",
    )
    parser.add_argument(
        "--print-every",
        type=int,
        default=DEFAULT_PRINT_EVERY,
        help=f"Print console update every N packets (default: {DEFAULT_PRINT_EVERY}).",
    )
    parser.add_argument(
        "--once",
        action="store_true",
        help="Exit after a single simulation run completes.",
    )
    return parser.parse_args(argv)


if __name__ == "__main__":
    args = parse_args(sys.argv[1:])
    listen_port = args.port or args.positional_port or DEFAULT_PORT
    run_server(
        host=args.host,
        port=listen_port,
        verbose=not args.quiet,
        print_every=max(args.print_every, 1),
        once=args.once,
    )
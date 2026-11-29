% =========================================================================
% Discrete-Time PI Controller Verification Testbench
% =========================================================================
% Description:
%   Simulates and verifies the discrete-time Forward-Euler PI controller
%   (pi_controller.m) against a synthetic triangular piecewise-linear (PWL)
%   error pulse prior to exporting C code for QSPICE.
%
%   - Resets persistent internal states via 'clear pi_controller' and an
%     initial reset pulse (rst(1) = 1) to match QSPICE Init() behavior.
%   - Samples a PWL error pulse (0 -> 1 -> 0 over [0, 2] s) at period Ts.
%   - Plots the sampled error trajectory alongside the zero-order-hold
%     (stair-step) controller output as a golden reference for QSPICE.
%
% Dependencies:
%   pi_controller.m
%
% Last Updated : 22-Nov-2026
% =========================================================================

% Clear Command Window, close all open figure windows, and reset workspace variables
clc; close all; clear;

% Reset persistent internal states inside pi_controller before starting a fresh run
clear pi_controller;

% Define piecewise-linear (PWL) error profile breakpoints (time in seconds, amplitude)
pwl.t = [0, 1, 2];
pwl.v = [0, 1, 0];

% Set discrete-time PI controller gains and sampling period
kp = 2;                 % Proportional gain
ki = 1;                 % Integral gain
Ts = 0.1;               % Sampling period (s)

% Generate uniform discrete simulation time vector and interpolate error signal (0 outside [0, 2] s)
etime = 0:Ts:10;
err = interp1(pwl.t, pwl.v, etime, 'linear', 0);

% Pre-allocate output array and initialize reset signal (assert reset on first sample)
N = length(etime);
u = zeros(1, N);
rst = zeros(1, N);
rst(1) = 1;             % Initialize integrator cleanly at t = 0

% Step through each sample instant and compute PI controller output
for n = 1:N
    u(n) = pi_controller(err(n), kp, ki, Ts, rst(n));
end

% Plot error trajectory and zero-order-hold (stair-step) controller output
figure('Name', 'Discrete PI Controller Verification', 'Color', 'w');
plot(etime, err, 'b-', 'LineWidth', 1.5, 'DisplayName', 'Error (err)');
hold on;
stairs(etime, u, 'r-', 'LineWidth', 1.5, 'DisplayName', 'PI Output (u)');
grid on;
xlabel('Time (s)');
ylabel('Amplitude');
title(sprintf('Discrete-Time PI Response (k_p = %.1f, k_i = %.1f, T_s = %.2f s)', kp, ki, Ts));
legend('Location', 'best');
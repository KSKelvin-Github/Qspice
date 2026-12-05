% =========================================================================
% MATLAB-to-QSPICE Interactive Command-Line Demo Script
% =========================================================================
% Description:
%   Demonstrates an end-to-end automated simulation and visualization workflow
%   between MATLAB and QSPICE. The script displays an overview of supported
%   example schematics, prompts the user to select a QSPICE schematic (.qsch),
%   executes the simulation headlessly, parses the resulting binary waveform
%   (.qraw) and post-processed measurement (.out) files, and automatically
%   launches an interactive axis-selection dialog and plot tailored to the
%   analysis type:
%
%   1. Real data, single run (.tran, .dc)     : 2D multi-trace line plot
%   2. Real data, .step sweep (.tran, .dc)    : 2D parametric line plot with legend
%   3. Complex data, single run (.ac)         : 2-tile Bode plot (Magnitude dB & Phase deg)
%   4. Complex data, .step sweep (.ac)        : 2-tile parametric Bode plot with legend
%   5. Combined .step + .meas results         : 2D filled contour plot with sample markers
%
%   All intermediate files (.cir, .out, .qraw) are automatically deleted
%   once parsed into MATLAB workspace variables.
%
% Workspace Outputs:
%   qraw : Struct containing waveform data, expressions, flags, and .step metadata
%   step : Struct containing parsed .step parameter names, values, and ranges
%   out  : Struct containing evaluated .meas names, expressions, and scalar results
%
% Dependencies:
%   qsch2qraw.m, qraw_parser.m, cir2out.m, out_parser.m
%
% GitHub       : https://github.com/KSKelvin-Github/Qspice
% Last Updated : 05-Dec-2026
% =========================================================================

% Clear Command Window, close all open figure windows, and reset workspace
clc;
close all;
clear all;

% Display modal instruction dialog listing supported plot modes and example schematics,
% then pause execution until the user clicks OK
msg = {
    'Demonstrates the basic workflow for Matlab2Qspice.', ...
    '', ...
    'Supported plot modes:', ...
    '1. Plot Real Data Without .step (e.g., .tran, .dc)', ...
    '    - demo.basic.DCsweep (.dc).qsch', ...
    '    - demo.basic.Transient (.tran).qsch', ...
    '', ...
    '2. Plot Real Data With .step Sweep', ...
    '    - demo.step.2StepParams (.tran).qsch', ...
    '', ...
    '3. Plot Complex Data Without .step (Bode Magnitude & Phase)', ...
    '    - demo.basic.ACanalysis (.ac).qsch', ...
    '    - demo.basic.FRA (.bode).qsch', ...
    '', ...
    '4. Plot Complex Data With .step Sweep (Bode Magnitude & Phase)', ...
    '    - demo.step.2StepParams (.ac).qsch', ...
    '', ...
    '5. Contour Plot for Combined .meas + .step Analysis', ...
    '    - demo.step.2StepParams (.tran).qsch'
};
uiwait(msgbox(msg, 'QSPICE FFT Instructions', 'help', 'modal'));

% =========================================================================
% 0. Select Schematic (.qsch), Run QSPICE, and Parse Output Data
% =========================================================================
% Output variables produced in this section:
%   [qraw] : Simulation waveform data from .qraw (type 'help qraw_parser')
%   [step] : .step sweep metadata from console   (type 'help qsch2qraw')
%   [out]  : .meas measurement data from .out    (type 'help cir2out')

% Prompt user to choose a QSPICE schematic file; exit gracefully if canceled
[filename, filepath] = uigetfile('*.qsch', 'Select a QSPICE Schematic (.qsch)');
if isequal(filename, 0)
    disp('File selection canceled.');
    return;
end

% Construct full schematic path and run headless QSPICE simulation
full_qsch_path = fullfile(filepath, filename);
[Qpath, step] = qsch2qraw(full_qsch_path);      % Generate .cir and .qraw in source folder

% Parse binary waveform data (.qraw) and evaluate .meas directives (.out) via QPOST
qraw  = qraw_parser(Qpath);                         % Parse .qraw waveform file into MATLAB struct
Qpath = cir2out(Qpath);                             % Process .out with QPOST
out   = out_parser(Qpath);                          % Parse .out measurement file into MATLAB struct

% Safely clean up temporary simulation artifacts from disk
if isfile(Qpath.cir),  delete(Qpath.cir);  end
if isfile(Qpath.out),  delete(Qpath.out);  end
if isfile(Qpath.qraw), delete(Qpath.qraw); end

% =========================================================================
% 1. Plot Real Data Without .step (e.g., .tran, .dc)
% =========================================================================
if strcmp(qraw.flags, 'real') && ~qraw.step.status
    % Allow multi-selection on Y-axis (multiY = true) to overlay multiple signals
    [idxx, idxy, ~, ok] = selectAxesDialog(qraw.expr, '2D', true);
    if ok
        figure('Color', 'w', 'Position', [100, 100, 700, 500]);
        plot(qraw.data(:, idxx), qraw.data(:, idxy), 'LineWidth', 1.5);
        grid on;
        box on;
        set(gca, 'FontSize', 11, 'LineWidth', 1);
        xlabel(qraw.expr{idxx}, 'Interpreter', 'none', 'FontWeight', 'bold');
        
        % Use exact expression name for a single trace, or generic label + legend for multiple traces
        if length(idxy) == 1
            ylabel(qraw.expr{idxy}, 'Interpreter', 'none', 'FontWeight', 'bold');
        else
            ylabel('Amplitude', 'FontWeight', 'bold');
            legend(qraw.expr{idxy}, 'Interpreter', 'none', 'Location', 'best');
        end
        
        % Display plot mode and filename in a two-line title (TeX disabled for literal underscores)
        title({'1. Plot Real Data Without .step (e.g., .tran, .dc)',filename}, 'Interpreter', 'none', 'FontSize', 13, 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');
    end
end

% =========================================================================
% 2. Plot Real Data With .step Sweep
% =========================================================================
if strcmp(qraw.flags, 'real') && qraw.step.status
    % Restrict Y-axis to single trace selection (multiY = false) so each .step run is distinct
    [idxx, idxy, ~, ok] = selectAxesDialog(qraw.expr, '2D', false);
    if ok
        figure('Color', 'w', 'Position', [100, 100, 700, 500]);
        hold on;
        % Iterate through each .step index range and plot its corresponding curve
        for n = 1:qraw.step.TotalStep
            plot(qraw.data(qraw.step.rng{n}, idxx), qraw.data(qraw.step.rng{n}, idxy), 'LineWidth', 1.5);
        end
        hold off;
        grid on;
        box on;
        set(gca, 'FontSize', 11, 'LineWidth', 1);
        xlabel(qraw.expr{idxx}, 'Interpreter', 'none', 'FontWeight', 'bold');
        ylabel(qraw.expr{idxy}, 'Interpreter', 'none', 'FontWeight', 'bold');
        legend(qraw.step.textstr, 'Interpreter', 'none', 'Location', 'eastoutside');
        title({'2. Plot Real Data With .step Sweep',filename}, 'Interpreter', 'none', 'FontSize', 13, 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');
    end
end

% =========================================================================
% 3. Plot Complex Data Without .step (Bode Magnitude & Phase)
% =========================================================================
if strcmp(qraw.flags, 'complex') && ~qraw.step.status
    [idxx, idxy, ~, ok] = selectAxesDialog(qraw.expr, '2D', false);
    if ok
        figure('Color', 'w', 'Position', [100, 100, 700, 500]);
        t = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
        title(t, {'3. Plot Complex Data Without .step (Bode Magnitude & Phase)',filename}, 'Interpreter', 'none', 'FontSize', 13, 'FontWeight', 'bold');

        % Top tile: Magnitude in decibels (20*log10) on logarithmic frequency axis
        ax1 = nexttile;
        semilogx(qraw.data(:, idxx), 20 * log10(abs(qraw.data(:, idxy))), 'LineWidth', 1.5);
        grid on; grid minor;
        box on;
        set(ax1, 'FontSize', 11, 'LineWidth', 1);
        ylabel(['|', qraw.expr{idxy}, '| (dB)'], 'Interpreter', 'none', 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');

        % Bottom tile: Wrapped phase in degrees on logarithmic frequency axis
        ax2 = nexttile;
        semilogx(qraw.data(:, idxx), angle(qraw.data(:, idxy)) * 180 / pi, 'LineWidth', 1.5);
        grid on; grid minor;
        box on;
        set(ax2, 'FontSize', 11, 'LineWidth', 1);
        xlabel(qraw.expr{idxx}, 'Interpreter', 'none', 'FontWeight', 'bold');
        ylabel(['\angle ', qraw.expr{idxy}, ' (deg)'], 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');

        % Synchronize frequency zoom/pan across Magnitude and Phase
        linkaxes([ax1, ax2], 'x');

        % Optional Nyquist plot:
        % figure('Color', 'w');
        % polarplot(angle(qraw.data(:, idxy)), abs(qraw.data(:, idxy)), 'LineWidth', 1.5);
    end
end

% =========================================================================
% 4. Plot Complex Data With .step Sweep (Bode Magnitude & Phase)
% =========================================================================
if strcmp(qraw.flags, 'complex') && qraw.step.status
    [idxx, idxy, ~, ok] = selectAxesDialog(qraw.expr, '2D', false);
    if ok
        figure('Color', 'w', 'Position', [100, 100, 700, 500]);
        t = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
        title(t, {'4. Plot Complex Data With .step Sweep (Bode Magnitude & Phase)', filename}, 'Interpreter', 'none', 'FontSize', 13, 'FontWeight', 'bold');

        % Top tile: Magnitude (dB) across all .step runs
        ax1 = nexttile;
        hold on;
        for n = 1:qraw.step.TotalStep
            semilogx(qraw.data(qraw.step.rng{n}, idxx), 20 * log10(abs(qraw.data(qraw.step.rng{n}, idxy))), 'LineWidth', 1.5);
        end
        hold off;
        grid on; grid minor;
        box on;
        set(ax1, 'FontSize', 11, 'LineWidth', 1);
        ylabel(['|', qraw.expr{idxy}, '| (dB)'], 'Interpreter', 'none', 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');
        % Dock shared .step legend along the right edge of the tiled layout
        lgd = legend(qraw.step.textstr, 'Interpreter', 'none');
        lgd.Layout.Tile = 'east';

        % Bottom tile: Phase (degrees) across all .step runs
        ax2 = nexttile;
        hold on;
        for n = 1:qraw.step.TotalStep
            semilogx(qraw.data(qraw.step.rng{n}, idxx), angle(qraw.data(qraw.step.rng{n}, idxy)) * 180 / pi, 'LineWidth', 1.5);
        end
        hold off;
        grid on; grid minor;
        box on;
        set(ax2, 'FontSize', 11, 'LineWidth', 1);
        xlabel(qraw.expr{idxx}, 'Interpreter', 'none', 'FontWeight', 'bold');
        ylabel(['\angle ', qraw.expr{idxy}, ' (deg)'], 'FontWeight', 'bold');
        xlim('tight');
        ylim('padded');

        % Synchronize frequency zoom/pan across Magnitude and Phase
        linkaxes([ax1, ax2], 'x');

        % Optional Nyquist plot:
        % figure('Color', 'w');
        % polarplot(angle(qraw.data(:, idxy)), abs(qraw.data(:, idxy)), 'LineWidth', 1.5);
    end
end

% =========================================================================
% 5. Contour Plot for Combined .meas + .step Analysis
% =========================================================================
if out.status && step.status    % Only run contour plot if both .meas and .step are available
    % Merge .step parameter arrays into 'out' (.out alone does not store .step values)
    out.name = [step.name, out.name];
    out.data = [step.data, out.data];
    out.meas = [step.name, out.meas];

    % Prompt user to map X, Y (typically two stepped parameters) and Z (a .meas output)
    [idxx, idxy, idxz, ok] = selectAxesDialog(out.name, '3D', false);
    if ok
        figure('Color', 'w', 'Position', [150, 100, 700, 500]);
        % Construct a uniform 100x100 grid and interpolate scattered/stepped data onto it
        xx = linspace(min(out.data{idxx}), max(out.data{idxx}), 100);
        yy = linspace(min(out.data{idxy}), max(out.data{idxy}), 100);
        [X, Y] = meshgrid(xx, yy);
        Z = griddata(out.data{idxx}, out.data{idxy}, out.data{idxz}, X, Y);

        % Render 20-level filled contour map overlaid with actual simulated grid points
        contourf(X, Y, Z, 20, 'LineColor', [0.25 0.25 0.25], 'LineWidth', 0.5);
        hold on;
        plot(out.data{idxx}, out.data{idxy}, 'ko', 'MarkerFaceColor', 'w', 'MarkerSize', 4);
        hold off;

        % Configure colormap and colorbar labeled with the selected Z-axis measurement
        colormap(turbo);
        cb = colorbar;
        cb.Label.String = out.name{idxz};
        cb.Label.Interpreter = 'none';
        cb.Label.FontWeight = 'bold';
        cb.Label.FontSize = 11;

        grid on;
        box on;
        set(gca, 'FontSize', 11, 'LineWidth', 1);
        xlabel(out.name{idxx}, 'Interpreter', 'none', 'FontWeight', 'bold');
        ylabel(out.name{idxy}, 'Interpreter', 'none', 'FontWeight', 'bold');
        % Display measurement name and its underlying .meas expression in a two-line title
        title({out.name{idxz}, out.meas{idxz}}, 'Interpreter', 'none', 'FontSize', 12, 'FontWeight', 'bold');
    end
end

% =========================================================================
% Local Helper Function: Single Unified Axis Selection Dialog
% =========================================================================
function [idxx, idxy, idxz, ok] = selectAxesDialog(itemList, mode, multiY)
% selectAxesDialog  Modal UI dialog for choosing X, Y, and optional Z plot variables.
%
% Inputs:
%   itemList : Cell array of variable/expression names to populate dropdowns/listboxes
%   mode     : '2D' (X and Y axes only) or '3D' (X, Y, and Z axes for contour plots)
%   multiY   : Logical flag; true uses a multi-select listbox for Y, false uses a dropdown
%
% Outputs:
%   idxx     : Selected index for the X-axis variable
%   idxy     : Selected index (or vector of indices if multiY is true) for the Y-axis
%   idxz     : Selected index for the Z-axis variable (empty when mode is '2D')
%   ok       : Logical true if confirmed via OK, false if canceled or window closed

    % Initialize outputs
    idxx = []; idxy = []; idxz = []; ok = false;
    nItems  = numel(itemList);
    idxData = 1:nItems;

    % Size dialog based on mode and whether Y uses a multi-select listbox
    is3D = strcmpi(mode, '3D');
    if multiY
        figH = 340;
    elseif is3D
        figH = 220;
    else
        figH = 175;
    end

    % Create modal dialog window and bind window close ('X') to cancel handler
    fig = uifigure('Name', 'Select Plot Axes', 'Position', [400, 300, 380, figH], ...
                   'Resize', 'off', 'WindowStyle', 'modal');
    fig.CloseRequestFcn = @(~, ~) onCancel();

    % Configure grid layout rows according to dialog variant (3D vs 2D multi-Y vs 2D single-Y)
    if is3D
        gl = uigridlayout(fig, [4, 2]);
        gl.RowHeight = {30, 30, 30, 36};
    elseif multiY
        gl = uigridlayout(fig, [3, 2]);
        gl.RowHeight = {30, '1x', 36};
    else
        gl = uigridlayout(fig, [3, 2]);
        gl.RowHeight = {30, 30, 36};
    end
    gl.ColumnWidth = {90, '1x'};
    gl.Padding     = [15, 15, 15, 15];
    gl.RowSpacing  = 10;

    % --- X-Axis (Dropdown) ---
    lblX = uilabel(gl, 'Text', 'X-Axis:', 'FontWeight', 'bold');
    lblX.Layout.Row = 1; lblX.Layout.Column = 1;
    ddX = uidropdown(gl, 'Items', itemList, 'ItemsData', idxData, 'Value', 1);
    ddX.Layout.Row = 1; ddX.Layout.Column = 2;

    % --- Y-Axis (Multi-select Listbox OR Dropdown) ---
    lblY = uilabel(gl, 'Text', 'Y-Axis:', 'FontWeight', 'bold', 'VerticalAlignment', 'top');
    lblY.Layout.Row = 2; lblY.Layout.Column = 1;
    if multiY
        ctrlY = uilistbox(gl, 'Items', itemList, 'ItemsData', idxData, ...
                          'Multiselect', 'on', 'Value', min(2, nItems));
    else
        ctrlY = uidropdown(gl, 'Items', itemList, 'ItemsData', idxData, ...
                           'Value', min(2, nItems));
    end
    ctrlY.Layout.Row = 2; ctrlY.Layout.Column = 2;

    % --- Z-Axis (Dropdown, 3D Contour Mode Only) ---
    ddZ = [];
    if is3D
        lblZ = uilabel(gl, 'Text', 'Z-Axis:', 'FontWeight', 'bold');
        lblZ.Layout.Row = 3; lblZ.Layout.Column = 1;
        ddZ = uidropdown(gl, 'Items', itemList, 'ItemsData', idxData, ...
                         'Value', min(3, nItems));
        ddZ.Layout.Row = 3; ddZ.Layout.Column = 2;
        btnRow = 4;
    else
        btnRow = 3;
    end

    % --- OK / Cancel Buttons ---
    btnGrid = uigridlayout(gl, [1, 2], 'Padding', [0, 0, 0, 0]);
    btnGrid.Layout.Row = btnRow;
    btnGrid.Layout.Column = [1, 2];

    uibutton(btnGrid, 'Text', 'OK', 'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) onOK());
    uibutton(btnGrid, 'Text', 'Cancel', 'ButtonPushedFcn', @(~, ~) onCancel());

    % Pause execution until user clicks OK, Cancel, or closes the dialog
    uiwait(fig);

    % Nested callback: capture selected indices and close modal figure
    function onOK()
        idxx = ddX.Value;
        idxy = ctrlY.Value;
        if is3D
            idxz = ddZ.Value;
        end
        ok = true;
        delete(fig);
    end

    % Nested callback: discard selections and close modal figure
    function onCancel()
        ok = false;
        delete(fig);
    end
end
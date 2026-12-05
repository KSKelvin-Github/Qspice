function fig = plotWaveformComparison(res, varargin)
% PLOTWAVEFORMCOMPARISON Visualize LTspice vs QSPICE waveform comparison.
%
%   FIG = PLOTWAVEFORMCOMPARISON(RES) creates a 3-panel synchronized figure
%   from the output struct RES returned by COMPAREWAVEFORMS:
%     1. Overlay of LTspice vs QSPICE waveforms + peak deviation marker
%     2. Signed pointwise error (QSPICE - LTspice) with +/- RMSE band
%     3. Normalized error (% of Pk-Pk) over time
%
%   Optional Name-Value pairs:
%     'FigureHandle' - Existing figure handle to draw into (default: new figure)
%     'ShowParity'   - If true, 3rd panel shows QSPICE vs LTspice parity scatter
%                      plot instead of % error vs time (default: false)
%
%   See also: compareWaveforms, spiceCompareApp

    fig = [];
    showParity = false;
    if mod(numel(varargin), 2) ~= 0
        error('plotWaveformComparison:InvalidArgs', 'Optional arguments must be Name-Value pairs.');
    end
    for k = 1:2:numel(varargin)
        key = lower(char(varargin{k}));
        val = varargin{k+1};
        switch key
            case 'figurehandle', fig = val;
            case 'showparity',   showParity = logical(val);
            otherwise
                error('plotWaveformComparison:UnknownOption', 'Unknown option: %s', char(varargin{k}));
        end
    end

    if isempty(fig) || ~ishandle(fig)
        fig = figure('Name', sprintf('Waveform Comparison: %s vs %s', res.signal1, res.signal2), ...
                     'Color', 'w', 'Position', [100, 80, 1080, 660]);
    else
        figure(fig);
        clf(fig);
    end

    % Auto-scale time axis (ns, us, ms, s) for readable plots
    [tScale, tUnit] = chooseTimeScale(res.t(end) - res.t(1), max(abs(res.t)));
    tPlot = res.t * tScale;
    tMaxPlot = res.metrics.tMaxAbsErr * tScale;

    uStr = res.unit;
    if ~isempty(uStr)
        yUnitLbl = sprintf(' (%s)', uStr);
    else
        yUnitLbl = '';
    end

    m = res.metrics;

    % --- Panel 1: Overlay ---
    ax1 = subplot(3, 1, 1);
    plot(ax1, tPlot, res.y1, '-', 'Color', [0.00, 0.45, 0.74], 'LineWidth', 1.6, ...
         'DisplayName', res.label1);
    hold(ax1, 'on');
    plot(ax1, tPlot, res.y2, '--', 'Color', [0.85, 0.33, 0.10], 'LineWidth', 1.4, ...
         'DisplayName', res.label2);
    % Mark worst-case deviation point
    [~, maxIdx] = max(res.absErr);
    plot(ax1, tMaxPlot, res.y1(maxIdx), 'ko', 'MarkerSize', 7, 'MarkerFaceColor', [1 0.85 0.1], ...
         'DisplayName', sprintf('Max |\\Delta| @ %.4g %s', tMaxPlot, tUnit));
    hold(ax1, 'off');
    grid(ax1, 'on');
    ylabel(ax1, sprintf('Amplitude%s', yUnitLbl));
    title(ax1, sprintf('Overlay: %s  vs  %s   [%s]', ...
          res.label1, res.label2, m.closenessGrade), 'Interpreter', 'none');
    legend(ax1, 'Location', 'southeast', 'Interpreter', 'none');

    % --- Panel 2: Signed Pointwise Difference ---
    ax2 = subplot(3, 1, 2);
    % Shade +/- RMSE band
    tFill = [tPlot(1), tPlot(end), tPlot(end), tPlot(1)];
    yFill = [-m.rmse, -m.rmse, m.rmse, m.rmse];
    patch(ax2, tFill, yFill, [0.88, 0.93, 0.99], 'EdgeColor', 'none', ...
          'DisplayName', sprintf('\\pmRMSE (%.3g %s)', m.rmse, uStr));
    hold(ax2, 'on');
    plot(ax2, [tPlot(1), tPlot(end)], [0, 0], ':', 'Color', [0.4 0.4 0.4], ...
         'HandleVisibility', 'off');
    plot(ax2, tPlot, res.err, '-', 'Color', [0.64, 0.08, 0.18], 'LineWidth', 1.2, ...
         'DisplayName', 'Error (Cmp - Ref)');
    plot(ax2, tMaxPlot, m.errAtMax, 'ko', 'MarkerSize', 7, 'MarkerFaceColor', [1 0.85 0.1], ...
         'DisplayName', sprintf('Peak: %+.3g %s', m.errAtMax, uStr));
    hold(ax2, 'off');
    grid(ax2, 'on');
    ylabel(ax2, sprintf('\\Delta (Cmp - Ref)%s', yUnitLbl));
    title(ax2, sprintf('Difference  |  RMSE = %.4g %s (%.3g%% Pk-Pk)  |  MAE = %.4g %s  |  Max |\\Delta| = %.4g %s  |  r = %.6f', ...
          m.rmse, uStr, m.nrmsePkPkPct, m.mae, uStr, m.maxAbsErr, uStr, m.pearsonR));
    legend(ax2, 'Location', 'southeast');

    % --- Panel 3: Relative Error % OR Parity Scatter ---
    ax3 = subplot(3, 1, 3);
    if ~showParity
        plot(ax3, [tPlot(1), tPlot(end)], [0, 0], ':', 'Color', [0.4 0.4 0.4], ...
             'HandleVisibility', 'off');
        hold(ax3, 'on');
        plot(ax3, tPlot, res.relErrPct, '-', 'Color', [0.30, 0.15, 0.65], 'LineWidth', 1.2);
        hold(ax3, 'off');
        grid(ax3, 'on');
        xlabel(ax3, sprintf('Time (%s)', tUnit));
        ylabel(ax3, 'Error (% of Ref Pk-Pk)');
        title(ax3, sprintf('Normalized Error  |  95th pct |\\Delta| = %.3g %s  |  99th pct |\\Delta| = %.3g %s  |  Est. Lag = %+.3g %s', ...
              m.p95AbsErr, uStr, m.p99AbsErr, uStr, m.estimatedLagSec * tScale, tUnit));
        linkaxes([ax1, ax2, ax3], 'x');
        xlim(ax1, [tPlot(1), tPlot(end)]);
    else
        % Subsample if huge for fast scatter rendering
        nP = numel(res.y1);
        stride = max(1, floor(nP / 5000));
        plot(ax3, res.y1(1:stride:end), res.y2(1:stride:end), '.', ...
             'Color', [0.00, 0.45, 0.74], 'MarkerSize', 6);
        hold(ax3, 'on');
        lo = min(min(res.y1), min(res.y2));
        hi = max(max(res.y1), max(res.y2));
        plot(ax3, [lo, hi], [lo, hi], 'r--', 'LineWidth', 1.2);
        hold(ax3, 'off');
        grid(ax3, 'on');
        xlabel(ax3, sprintf('%s%s', res.label1, yUnitLbl), 'Interpreter', 'none');
        ylabel(ax3, sprintf('%s%s', res.label2, yUnitLbl), 'Interpreter', 'none');
        title(ax3, sprintf('Parity Plot (y = x ideal)  |  R^2 = %.6f  |  r = %.6f', ...
              m.rSquared, m.pearsonR));
        linkaxes([ax1, ax2], 'x');
        xlim(ax1, [tPlot(1), tPlot(end)]);
    end
end

function [scale, unitStr] = chooseTimeScale(span, maxAbsT)
    ref = max(span, maxAbsT);
    if ref == 0
        scale = 1; unitStr = 's';
    elseif ref < 1e-6
        scale = 1e9; unitStr = 'ns';
    elseif ref < 1e-3
        scale = 1e6; unitStr = 'us';
    elseif ref < 1
        scale = 1e3; unitStr = 'ms';
    else
        scale = 1; unitStr = 's';
    end
end

function res = compareWaveforms(varargin)
% COMPAREWAVEFORMS Quantitatively compare two transient SPICE waveforms.
%
%   Calling conventions:
%     RES = COMPAREWAVEFORMS(RAW1, SIG1, RAW2, SIG2, Name, Value, ...)
%       Compares signal SIG1 from READSPICERAW struct RAW1 (e.g. LTspice)
%       against signal SIG2 from RAW2 (e.g. QSPICE).
%
%     RES = COMPAREWAVEFORMS(T1, Y1, T2, Y2, Name, Value, ...)
%       Compares numeric time/value vectors (T1, Y1) against (T2, Y2).
%
%   Optional Name-Value pairs:
%     'TimeWindow'       - [tStart, tEnd] in seconds (default: [] = full overlap)
%     'GridMode'         - Common time grid strategy:
%                            'union'   (default) merge all unique timestamps from both
%                            'uniform' evenly spaced grid with NumUniformPoints
%                            'ref'     use reference (1st) waveform timestamps
%                            'cmp'     use compared (2nd) waveform timestamps
%     'NumUniformPoints' - Number of points for uniform grid & lag check (default: 20000)
%     'InterpMethod'     - Interpolation method: 'linear' (default) or 'pchip'
%     'Step1'            - Step index for RAW1 (default: 1)
%     'Step2'            - Step index for RAW2 (default: 1)
%     'EstimateLag'      - Estimate constant time lag via FFT cross-correlation (default: true)
%     'Label1'           - Display label for 1st waveform (default: simulator/signal)
%     'Label2'           - Display label for 2nd waveform (default: simulator/signal)
%     'Unit'             - Physical unit string, e.g. 'V' or 'A' (auto-detected if empty)
%
%   Output struct RES contains:
%     t, y1, y2, err, absErr, relErrPct   - Aligned waveforms on common time grid
%     timeWindow, gridMode, interpMethod  - Comparison settings used
%     nPoints, duration                   - Grid point count and time span (s)
%     metrics                             - Struct of quantitative closeness metrics:
%       .rmse              - Continuous-time (trapz) RMS error
%       .mae               - Continuous-time (trapz) Mean Absolute Error
%       .maxAbsErr         - Worst-case pointwise |y2 - y1|
%       .tMaxAbsErr        - Timestamp (s) where maxAbsErr occurs
%       .errAtMax          - Signed error (y2 - y1) at tMaxAbsErr
%       .meanOffset        - Signed time-weighted DC offset: mean(y2 - y1)
%       .p95AbsErr         - 95th percentile |error| (time-uniform)
%       .p99AbsErr         - 99th percentile |error| (time-uniform)
%       .nrmsePkPkPct      - RMSE / Pk-Pk(ref) * 100 (%)
%       .nrmseRmsPct       - RMSE / RMS(ref) * 100 (%)
%       .maxErrPkPkPct     - MaxAbsErr / Pk-Pk(ref) * 100 (%)
%       .maePkPkPct        - MAE / Pk-Pk(ref) * 100 (%)
%       .pearsonR          - Time-weighted Pearson correlation coefficient
%       .rSquared          - Time-weighted R^2 (1 - SSE/SST)
%       .estimatedLagSec   - Optimal time shift dt (s) via cross-correlation
%       .lagAlignedRmse    - RMSE after compensating constant time shift dt
%       .closenessGrade    - Human-readable closeness verdict
%     stats1, stats2                      - Min, Max, Mean, RMS, Pk-Pk of each signal
%
%   See also: readSpiceRaw, getSpiceTrace, plotWaveformComparison, batchCompareWaveforms

    if nargin < 4
        error('compareWaveforms:TooFewArgs', ...
            'Expected at least 4 arguments: (raw1, sig1, raw2, sig2) or (t1, y1, t2, y2).');
    end

    % Parse Name-Value options starting at arg 5
    opts = parseOptions(varargin(5:end));

    % Extract (t1, y1) and (t2, y2) depending on input mode
    if isstruct(varargin{1}) && isstruct(varargin{3})
        raw1 = varargin{1};
        sig1 = varargin{2};
        raw2 = varargin{3};
        sig2 = varargin{4};

        [t1, y1, info1] = getSpiceTrace(raw1, sig1, 'Step', opts.Step1, 'UniqueTime', true);
        [t2, y2, info2] = getSpiceTrace(raw2, sig2, 'Step', opts.Step2, 'UniqueTime', true);

        if isempty(opts.Label1)
            opts.Label1 = sprintf('%s: %s', raw1.simulator, info1.name);
        end
        if isempty(opts.Label2)
            opts.Label2 = sprintf('%s: %s', raw2.simulator, info2.name);
        end
        if isempty(opts.Unit)
            opts.Unit = unitFromType(info1.type, info1.name);
        end
        sigName1 = info1.name;
        sigName2 = info2.name;
    else
        t1 = double(varargin{1}(:).');
        y1 = double(varargin{2}(:).');
        t2 = double(varargin{3}(:).');
        y2 = double(varargin{4}(:).');

        [t1, y1] = cleanTimeSeries(t1, y1);
        [t2, y2] = cleanTimeSeries(t2, y2);

        if isempty(opts.Label1), opts.Label1 = 'Waveform 1 (Ref)'; end
        if isempty(opts.Label2), opts.Label2 = 'Waveform 2 (Cmp)'; end
        sigName1 = opts.Label1;
        sigName2 = opts.Label2;
    end

    if numel(t1) < 2 || numel(t2) < 2
        error('compareWaveforms:InsufficientPoints', ...
            'Both waveforms must have at least 2 distinct time points.');
    end

    % Determine overlapping time window
    tOverlapStart = max(t1(1), t2(1));
    tOverlapEnd   = min(t1(end), t2(end));
    if tOverlapEnd <= tOverlapStart
        error('compareWaveforms:NoOverlap', ...
            'Waveforms have no overlapping time range: [%.6g, %.6g] vs [%.6g, %.6g].', ...
            t1(1), t1(end), t2(1), t2(end));
    end

    if isempty(opts.TimeWindow)
        tStart = tOverlapStart;
        tEnd   = tOverlapEnd;
    else
        tw = double(opts.TimeWindow);
        if numel(tw) ~= 2 || tw(2) <= tw(1)
            error('compareWaveforms:InvalidWindow', ...
                'TimeWindow must be [tStart, tEnd] with tEnd > tStart.');
        end
        tStart = max(tw(1), tOverlapStart);
        tEnd   = min(tw(2), tOverlapEnd);
        if tEnd <= tStart
            error('compareWaveforms:WindowOutsideOverlap', ...
                'Requested TimeWindow [%.6g, %.6g] does not overlap common data [%.6g, %.6g].', ...
                tw(1), tw(2), tOverlapStart, tOverlapEnd);
        end
    end

    % Build common time grid inside [tStart, tEnd]
    switch lower(opts.GridMode)
        case 'union'
            t1In = t1(t1 >= tStart & t1 <= tEnd);
            t2In = t2(t2 >= tStart & t2 <= tEnd);
            tGrid = unique([tStart, t1In, t2In, tEnd]);
        case 'uniform'
            nU = max(10, round(opts.NumUniformPoints));
            tGrid = linspace(tStart, tEnd, nU);
        case 'ref'
            t1In = t1(t1 >= tStart & t1 <= tEnd);
            tGrid = unique([tStart, t1In, tEnd]);
        case 'cmp'
            t2In = t2(t2 >= tStart & t2 <= tEnd);
            tGrid = unique([tStart, t2In, tEnd]);
        otherwise
            error('compareWaveforms:InvalidGridMode', ...
                'GridMode must be ''union'', ''uniform'', ''ref'', or ''cmp''.');
    end

    % Interpolate both signals onto common grid
    y1i = interp1(t1, y1, tGrid, opts.InterpMethod);
    y2i = interp1(t2, y2, tGrid, opts.InterpMethod);

    % Signed & absolute pointwise deviation (QSPICE - LTspice)
    err    = y2i - y1i;
    absErr = abs(err);

    duration = tGrid(end) - tGrid(1);

    % Continuous-time (time-weighted via trapz) statistics — immune to adaptive timestep bias!
    stats1 = computeSignalStats(tGrid, y1i, duration);
    stats2 = computeSignalStats(tGrid, y2i, duration);

    rmse       = sqrt(trapz(tGrid, err.^2) / duration);
    mae        = trapz(tGrid, absErr) / duration;
    meanOffset = trapz(tGrid, err) / duration;

    [maxAbsErr, maxIdx] = max(absErr);
    tMaxAbsErr = tGrid(maxIdx);
    errAtMax   = err(maxIdx);

    % Normalized percentage metrics
    if stats1.pkpk > 0
        nrmsePkPkPct  = 100 * rmse / stats1.pkpk;
        maxErrPkPkPct = 100 * maxAbsErr / stats1.pkpk;
        maePkPkPct    = 100 * mae / stats1.pkpk;
        relErrPct     = 100 * err / stats1.pkpk;
    else
        nrmsePkPkPct  = NaN;
        maxErrPkPkPct = NaN;
        maePkPkPct    = NaN;
        if stats1.rms > 0
            relErrPct = 100 * err / stats1.rms;
        else
            relErrPct = zeros(size(err));
        end
    end

    if stats1.rms > 0
        nrmseRmsPct = 100 * rmse / stats1.rms;
    else
        nrmseRmsPct = NaN;
    end

    % Time-weighted Pearson correlation & R^2
    dy1 = y1i - stats1.mean;
    dy2 = y2i - stats2.mean;
    var1 = trapz(tGrid, dy1.^2) / duration;
    var2 = trapz(tGrid, dy2.^2) / duration;
    cov12 = trapz(tGrid, dy1 .* dy2) / duration;

    if var1 > 0 && var2 > 0
        pearsonR = cov12 / sqrt(var1 * var2);
        pearsonR = max(-1, min(1, pearsonR));
    elseif var1 == 0 && var2 == 0
        pearsonR = 1.0;
    else
        pearsonR = NaN;
    end

    if var1 > 0
        rSquared = 1 - (rmse^2 / var1);
    else
        if rmse == 0
            rSquared = 1.0;
        else
            rSquared = -Inf;
        end
    end

    % Uniformly sampled auxiliary grid for time-unbiased percentiles & FFT lag estimation
    nUnif = max(2048, min(100000, round(opts.NumUniformPoints)));
    tUnif = linspace(tStart, tEnd, nUnif);
    y1u = interp1(t1, y1, tUnif, opts.InterpMethod);
    y2u = interp1(t2, y2, tUnif, opts.InterpMethod);
    absErrU = sort(abs(y2u - y1u));
    p95AbsErr = absErrU(max(1, min(nUnif, ceil(0.95 * nUnif))));
    p99AbsErr = absErrU(max(1, min(nUnif, ceil(0.99 * nUnif))));

    % Optional cross-correlation time-lag estimation (pure FFT, no toolboxes required)
    estimatedLagSec = 0;
    lagAlignedRmse  = rmse;
    if opts.EstimateLag && var1 > 0 && var2 > 0
        [estimatedLagSec, lagAlignedRmse] = estimateTimeLag(tUnif, y1u, y2u, t1, y1, t2, y2, opts.InterpMethod);
    end

    % Determine closeness grade using NRMSE % (prefer Pk-Pk, fallback to RMS)
    refPct = nrmsePkPkPct;
    if isnan(refPct), refPct = nrmseRmsPct; end
    closenessGrade = classifyCloseness(refPct, rmse);

    % Pack metrics struct
    metrics = struct();
    metrics.rmse            = rmse;
    metrics.mae             = mae;
    metrics.maxAbsErr       = maxAbsErr;
    metrics.tMaxAbsErr      = tMaxAbsErr;
    metrics.errAtMax        = errAtMax;
    metrics.meanOffset      = meanOffset;
    metrics.p95AbsErr       = p95AbsErr;
    metrics.p99AbsErr       = p99AbsErr;
    metrics.nrmsePkPkPct    = nrmsePkPkPct;
    metrics.nrmseRmsPct     = nrmseRmsPct;
    metrics.maxErrPkPkPct   = maxErrPkPkPct;
    metrics.maePkPkPct      = maePkPkPct;
    metrics.pearsonR        = pearsonR;
    metrics.rSquared        = rSquared;
    metrics.estimatedLagSec = estimatedLagSec;
    metrics.lagAlignedRmse  = lagAlignedRmse;
    metrics.closenessGrade  = closenessGrade;

    % Pack output struct
    res = struct();
    res.signal1      = sigName1;
    res.signal2      = sigName2;
    res.label1       = opts.Label1;
    res.label2       = opts.Label2;
    res.unit         = opts.Unit;
    res.timeWindow   = [tStart, tEnd];
    res.overlapRange = [tOverlapStart, tOverlapEnd];
    res.gridMode     = opts.GridMode;
    res.interpMethod = opts.InterpMethod;
    res.nPoints      = numel(tGrid);
    res.nPointsOrig1 = numel(t1);
    res.nPointsOrig2 = numel(t2);
    res.duration     = duration;
    res.t            = tGrid;
    res.y1           = y1i;
    res.y2           = y2i;
    res.err          = err;
    res.absErr       = absErr;
    res.relErrPct    = relErrPct;
    res.metrics      = metrics;
    res.stats1       = stats1;
    res.stats2       = stats2;
end

% =============================================================================
% HELPER FUNCTIONS
% =============================================================================

function opts = parseOptions(args)
    opts = struct();
    opts.TimeWindow       = [];
    opts.GridMode         = 'union';
    opts.NumUniformPoints = 20000;
    opts.InterpMethod     = 'linear';
    opts.Step1            = 1;
    opts.Step2            = 1;
    opts.EstimateLag      = true;
    opts.Label1           = '';
    opts.Label2           = '';
    opts.Unit             = '';

    if mod(numel(args), 2) ~= 0
        error('compareWaveforms:InvalidArgs', 'Optional arguments must be Name-Value pairs.');
    end
    for k = 1:2:numel(args)
        key = lower(char(args{k}));
        val = args{k+1};
        switch key
            case 'timewindow',       opts.TimeWindow = val;
            case 'gridmode',         opts.GridMode = char(val);
            case 'numuniformpoints', opts.NumUniformPoints = double(val);
            case 'interpmethod',     opts.InterpMethod = char(val);
            case 'step1',            opts.Step1 = double(val);
            case 'step2',            opts.Step2 = double(val);
            case 'estimatelag',      opts.EstimateLag = logical(val);
            case 'label1',           opts.Label1 = char(val);
            case 'label2',           opts.Label2 = char(val);
            case 'unit',             opts.Unit = char(val);
            otherwise
                error('compareWaveforms:UnknownOption', 'Unknown option: %s', char(args{k}));
        end
    end
end

function [t, y] = cleanTimeSeries(t, y)
    if numel(t) ~= numel(y)
        error('compareWaveforms:LengthMismatch', 'Time and signal vectors must have the same length.');
    end
    [t, ord] = sort(t, 'ascend');
    y = y(ord);
    [t, lastIdx] = unique(t, 'last');
    y = y(lastIdx);
end

function st = computeSignalStats(t, y, duration)
    st = struct();
    st.min  = min(y);
    st.max  = max(y);
    st.pkpk = st.max - st.min;
    st.mean = trapz(t, y) / duration;
    st.rms  = sqrt(trapz(t, y.^2) / duration);
end

function u = unitFromType(tp, name)
    tpL = lower(char(tp));
    if ~isempty(strfind(tpL, 'volt')) || strncmpi(name, 'V(', 2) %#ok<STREMP>
        u = 'V';
    elseif ~isempty(strfind(tpL, 'curr')) || strncmpi(name, 'I(', 2) || strncmpi(name, 'Ix(', 3) %#ok<STREMP>
        u = 'A';
    elseif ~isempty(strfind(tpL, 'power'))
        u = 'W';
    else
        u = '';
    end
end

function [lagSec, alignedRmse] = estimateTimeLag(tU, y1u, y2u, t1, y1, t2, y2, interpMethod)
% Pure-MATLAB FFT cross-correlation with parabolic subsample refinement.
% Positive lagSec means y2 is delayed relative to y1 (y2(t + lagSec) ~= y1(t)).
    N = numel(tU);
    dt = (tU(end) - tU(1)) / (N - 1);

    a = y1u - mean(y1u);
    b = y2u - mean(y2u);

    % Zero-pad to power of 2 >= 2*N for linear cross-correlation
    nFft = 2^nextpow2(2 * N - 1);
    % xcorr(b, a): peak at positive lag k means b(n + k) aligns with a(n)
    cc = real(ifft(fft(b, nFft) .* conj(fft(a, nFft))));

    % Restrict lag search to +/- 10% of the window to prevent wrap-around / spurious cycles
    maxLagSamples = max(1, floor(0.10 * N));
    posPart = cc(1 : maxLagSamples + 1);              % lags 0 .. +maxLagSamples
    negPart = cc(nFft - maxLagSamples + 1 : nFft);    % lags -maxLagSamples .. -1
    ccWin   = [negPart, posPart];
    lagGrid = (-maxLagSamples : maxLagSamples);

    [~, pkIdx] = max(ccWin);
    bestLagSamples = lagGrid(pkIdx);

    % Parabolic subsample refinement around peak
    if pkIdx > 1 && pkIdx < numel(ccWin)
        cL = ccWin(pkIdx - 1);
        c0 = ccWin(pkIdx);
        cR = ccWin(pkIdx + 1);
        denom = (cL - 2*c0 + cR);
        if abs(denom) > 0
            delta = 0.5 * (cL - cR) / denom;
            if abs(delta) <= 1
                bestLagSamples = bestLagSamples + delta;
            end
        end
    end

    lagSec = bestLagSamples * dt;

    % Compute RMSE on overlapping region after shifting y2 by -lagSec
    tS = max([tU(1), t1(1), t2(1) - lagSec]);
    tE = min([tU(end), t1(end), t2(end) - lagSec]);
    if tE > tS
        mask = tU >= tS & tU <= tE;
        if nnz(mask) >= 10
            tEval = tU(mask);
            y1e = interp1(t1, y1, tEval, interpMethod);
            y2e = interp1(t2, y2, tEval + lagSec, interpMethod);
            alignedRmse = sqrt(trapz(tEval, (y2e - y1e).^2) / (tEval(end) - tEval(1)));
            return;
        end
    end
    alignedRmse = NaN;
end

function g = classifyCloseness(nrmsePct, rmse)
    if isnan(nrmsePct)
        if rmse == 0
            g = 'Identical (0 error)';
        else
            g = 'Flat Reference (see absolute RMSE)';
        end
    elseif nrmsePct < 0.1
        g = 'Excellent Match (<0.1% NRMSE)';
    elseif nrmsePct < 1.0
        g = 'Very Close (<1% NRMSE)';
    elseif nrmsePct < 5.0
        g = 'Close (<5% NRMSE)';
    elseif nrmsePct < 15.0
        g = 'Moderate Deviation (5-15% NRMSE)';
    else
        g = 'Significant Deviation (>=15% NRMSE)';
    end
end

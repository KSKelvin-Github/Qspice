function [summary, results] = batchCompareWaveforms(raw1, raw2, signalPairs, varargin)
% BATCHCOMPAREWAVEFORMS Compare multiple signal pairs between LTspice and QSPICE.
%
%   [SUMMARY, RESULTS] = BATCHCOMPAREWAVEFORMS(RAW1, RAW2) automatically
%   matches signals with identical (case-insensitive) names between RAW1 and
%   RAW2 and computes quantitative closeness metrics for every matched pair.
%
%   [SUMMARY, RESULTS] = BATCHCOMPAREWAVEFORMS(RAW1, RAW2, SIGNALPAIRS)
%   compares specific user-selected signal pairs. SIGNALPAIRS can be:
%     - [] or omitted : auto-match common signal names (case-insensitive)
%     - 1xK cellstr   : same signal name in both files, e.g. {'V(out)', 'I(L1)'}
%     - Kx2 cellstr   : explicit mapping {ltSignal, qSignal; ...}
%
%   Optional Name-Value pairs:
%     All options supported by COMPAREWAVEFORMS ('TimeWindow', 'GridMode',
%     'InterpMethod', 'Step1', 'Step2', 'EstimateLag', etc.), plus:
%     'ExportCSV' - File path to export the summary table as CSV (default: '')
%     'SortBy'    - Sort summary descending by 'nrmsePkPkPct' (default),
%                   'rmse', 'maxAbsErr', or 'none'
%
%   Outputs:
%     SUMMARY - MATLAB table (or struct array in GNU Octave) summarizing all
%               compared signal pairs and closeness metrics.
%     RESULTS - Cell array of full COMPAREWAVEFORMS result structs.
%
%   See also: readSpiceRaw, compareWaveforms, plotWaveformComparison

    if nargin < 3 || isempty(signalPairs)
        signalPairs = autoMatchSignals(raw1, raw2);
    elseif iscell(signalPairs) && isvector(signalPairs) && size(signalPairs, 2) ~= 2
        % 1D list of signal names -> same name in both files
        signalPairs = signalPairs(:);
        signalPairs = [signalPairs, signalPairs];
    elseif iscell(signalPairs) && size(signalPairs, 2) == 2
        % Already Kx2 mapping
    else
        error('batchCompareWaveforms:InvalidPairs', ...
            'signalPairs must be empty, a 1D cellstr, or a Kx2 cellstr.');
    end

    % Separate batch-only options from compareWaveforms options
    exportCSV = '';
    sortBy = 'nrmsePkPkPct';
    cmpArgs = {};
    if mod(numel(varargin), 2) ~= 0
        error('batchCompareWaveforms:InvalidArgs', 'Optional arguments must be Name-Value pairs.');
    end
    for k = 1:2:numel(varargin)
        key = lower(char(varargin{k}));
        val = varargin{k+1};
        switch key
            case 'exportcsv'
                exportCSV = char(val);
            case 'sortby'
                sortBy = char(val);
            otherwise
                cmpArgs{end+1} = varargin{k}; %#ok<AGROW>
                cmpArgs{end+1} = val;         %#ok<AGROW>
        end
    end

    nPairs = size(signalPairs, 1);
    if nPairs == 0
        warning('batchCompareWaveforms:NoMatches', ...
            'No matching signals found between %s and %s.', raw1.filename, raw2.filename);
        summary = [];
        results = {};
        return;
    end

    results = cell(nPairs, 1);
    rows = struct( ...
        'Signal_Ref',      cell(nPairs, 1), ...
        'Signal_Cmp',      cell(nPairs, 1), ...
        'Unit',            cell(nPairs, 1), ...
        'RMSE',            cell(nPairs, 1), ...
        'MAE',             cell(nPairs, 1), ...
        'MaxAbsErr',       cell(nPairs, 1), ...
        'tMaxAbsErr_s',    cell(nPairs, 1), ...
        'NRMSE_PkPk_Pct',  cell(nPairs, 1), ...
        'MaxErr_PkPk_Pct', cell(nPairs, 1), ...
        'MeanOffset',      cell(nPairs, 1), ...
        'Pearson_r',       cell(nPairs, 1), ...
        'R_Squared',       cell(nPairs, 1), ...
        'EstLag_s',        cell(nPairs, 1), ...
        'LagAligned_RMSE', cell(nPairs, 1), ...
        'Verdict',         cell(nPairs, 1));

    for i = 1:nPairs
        s1 = char(signalPairs{i, 1});
        s2 = char(signalPairs{i, 2});
        res = compareWaveforms(raw1, s1, raw2, s2, cmpArgs{:});
        results{i} = res;
        m = res.metrics;

        rows(i).Signal_Ref      = res.signal1;
        rows(i).Signal_Cmp      = res.signal2;
        rows(i).Unit            = res.unit;
        rows(i).RMSE            = m.rmse;
        rows(i).MAE             = m.mae;
        rows(i).MaxAbsErr       = m.maxAbsErr;
        rows(i).tMaxAbsErr_s    = m.tMaxAbsErr;
        rows(i).NRMSE_PkPk_Pct  = m.nrmsePkPkPct;
        rows(i).MaxErr_PkPk_Pct = m.maxErrPkPkPct;
        rows(i).MeanOffset      = m.meanOffset;
        rows(i).Pearson_r       = m.pearsonR;
        rows(i).R_Squared       = m.rSquared;
        rows(i).EstLag_s        = m.estimatedLagSec;
        rows(i).LagAligned_RMSE = m.lagAlignedRmse;
        rows(i).Verdict         = m.closenessGrade;
    end

    % Sort descending by chosen deviation metric
    if ~strcmpi(sortBy, 'none') && nPairs > 1
        switch lower(sortBy)
            case 'nrmsepkkpct'
                vals = [rows.NRMSE_PkPk_Pct];
            case 'nrmsepkk'
                vals = [rows.NRMSE_PkPk_Pct];
            case 'nrmsepkpkpct'
                vals = [rows.NRMSE_PkPk_Pct];
            case 'rmse'
                vals = [rows.RMSE];
            case 'maxabserr'
                vals = [rows.MaxAbsErr];
            otherwise
                vals = [rows.NRMSE_PkPk_Pct];
        end
        vals(isnan(vals)) = -Inf;
        [~, ord] = sort(vals, 'descend');
        rows = rows(ord);
        results = results(ord);
    end

    % Convert to MATLAB table if available (fallback to struct array in Octave)
    if exist('struct2table', 'file') == 2 || exist('struct2table', 'builtin') == 5
        summary = struct2table(rows, 'AsArray', true);
    else
        summary = rows;
    end

    % Optional CSV export
    if ~isempty(exportCSV)
        writeSummaryCSV(exportCSV, rows);
    end
end

function pairs = autoMatchSignals(raw1, raw2)
% Auto-match signal names case-insensitively across stored traces & aliases
    names1 = raw1.allVariableNames;
    names2 = raw2.allVariableNames;
    norm2 = cellfun(@normalizeSignalName, names2, 'UniformOutput', false);

    pairs = {};
    for i = 1:numel(names1)
        n1 = normalizeSignalName(names1{i});
        hit = find(strcmp(norm2, n1), 1);
        if ~isempty(hit)
            pairs(end+1, :) = {names1{i}, names2{hit}}; %#ok<AGROW>
        end
    end
end

function s = normalizeSignalName(name)
% Normalize case and whitespace: e.g. "V(Out)" -> "v(out)"
    s = lower(regexprep(char(name), '\s+', ''));
end

function writeSummaryCSV(csvPath, rows)
    fid = fopen(csvPath, 'w');
    if fid == -1
        error('batchCompareWaveforms:CSVOpenFailed', 'Could not write CSV: %s', csvPath);
    end
    cleanupObj = onCleanup(@() fclose(fid)); %#ok<NASGU>

    fprintf(fid, ['Signal_Ref,Signal_Cmp,Unit,RMSE,MAE,MaxAbsErr,tMaxAbsErr_s,' ...
                  'NRMSE_PkPk_Pct,MaxErr_PkPk_Pct,MeanOffset,Pearson_r,R_Squared,' ...
                  'EstLag_s,LagAligned_RMSE,Verdict\n']);
    for i = 1:numel(rows)
        r = rows(i);
        fprintf(fid, '"%s","%s","%s",%.8g,%.8g,%.8g,%.8g,%.6g,%.6g,%.8g,%.8f,%.8f,%.8g,%.8g,"%s"\n', ...
            r.Signal_Ref, r.Signal_Cmp, r.Unit, r.RMSE, r.MAE, r.MaxAbsErr, r.tMaxAbsErr_s, ...
            r.NRMSE_PkPk_Pct, r.MaxErr_PkPk_Pct, r.MeanOffset, r.Pearson_r, r.R_Squared, ...
            r.EstLag_s, r.LagAligned_RMSE, r.Verdict);
    end
end

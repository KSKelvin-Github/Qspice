function fig = spiceCompareApp(ltFileInit, qFileInit)
% SPICECOMPAREAPP Interactive MATLAB GUI to compare LTspice & QSPICE waveforms.
%
%   SPICECOMPAREAPP() opens the interactive waveform comparison application.
%
%   SPICECOMPAREAPP(LTFILE, QFILE) opens the application and immediately loads
%   the specified LTspice (.raw) and QSPICE (.qraw) transient files.
%
%   Features:
%     - Open LTspice (.raw) and QSPICE (.qraw) binary or ASCII transient files
%     - Search/filter signals and auto-match matching node/current names
%     - Select arbitrary signal pairs across the two platforms (even if names differ)
%     - Choose time window [tStart, tEnd] (e.g. steady-state only), common grid
%       mode (Union / Uniform / LTspice / QSPICE), and interpolation method
%     - Inspect synchronized 3-panel plots (Overlay, Signed Error, % Error / Parity)
%     - Read quantitative closeness metrics: RMSE, NRMSE %, MAE, Max |Delta|,
%       Mean Offset, Pearson r, R^2, and cross-correlation time-lag estimate
%     - Run Batch Compare across all matched signals and export CSV / Workspace
%
%   See also: readSpiceRaw, compareWaveforms, batchCompareWaveforms

    % Application state stored via nested-function closure
    state = struct();
    state.raw1       = [];
    state.raw2       = [];
    state.visNames1  = {};
    state.visNames2  = {};
    state.lastResult = [];
    state.lastDir    = pwd;

    % Create main figure (classic figure + uicontrol works in all MATLAB versions)
    fig = figure( ...
        'Name', 'LTspice vs QSPICE Transient Waveform Comparator', ...
        'NumberTitle', 'off', ...
        'Color', [0.96, 0.97, 0.98], ...
        'Units', 'normalized', ...
        'Position', [0.05, 0.06, 0.90, 0.84], ...
        'MenuBar', 'figure', ...
        'ToolBar', 'figure');

    % =========================================================================
    % LEFT CONTROL PANEL
    % =========================================================================
    pLeft = uipanel('Parent', fig, 'Units', 'normalized', ...
        'Position', [0.01, 0.015, 0.27, 0.97], ...
        'BackgroundColor', [0.97, 0.98, 0.99], ...
        'BorderType', 'line', 'HighlightColor', [0.80, 0.84, 0.89]);

    % --- File 1 (LTspice / Reference) ---
    uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.955, 0.56, 0.032], 'String', '1. LTspice (Reference)', ...
        'FontWeight', 'bold', 'FontSize', 10, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99], 'ForegroundColor', [0.00, 0.35, 0.65]);

    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.60, 0.955, 0.37, 0.034], 'String', 'Open .raw ...', ...
        'FontWeight', 'bold', 'BackgroundColor', [0.88, 0.93, 0.99], ...
        'Callback', @(~,~) onOpenFile(1));

    hInfo1 = uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.918, 0.94, 0.034], 'String', 'No file loaded.', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99], 'ForegroundColor', [0.35, 0.35, 0.40]);

    uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.888, 0.18, 0.025], 'String', 'Filter:', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99]);

    hFilter1 = uicontrol('Parent', pLeft, 'Style', 'edit', 'Units', 'normalized', ...
        'Position', [0.21, 0.888, 0.48, 0.028], 'String', '', ...
        'BackgroundColor', 'w', 'HorizontalAlignment', 'left', ...
        'Callback', @(~,~) onFilterChanged(1));

    hStep1 = uicontrol('Parent', pLeft, 'Style', 'popupmenu', 'Units', 'normalized', ...
        'Position', [0.71, 0.888, 0.26, 0.028], 'String', {'Step 1'}, ...
        'Enable', 'off', 'BackgroundColor', 'w', ...
        'Callback', @(~,~) onSignalSelectionChanged(1));

    hList1 = uicontrol('Parent', pLeft, 'Style', 'listbox', 'Units', 'normalized', ...
        'Position', [0.03, 0.720, 0.94, 0.163], 'String', {'(Load LTspice .raw file)'}, ...
        'BackgroundColor', 'w', 'FontName', 'FixedWidth', 'FontSize', 9, ...
        'Callback', @(~,~) onSignalSelectionChanged(1));

    % --- File 2 (QSPICE / Compared) ---
    uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.678, 0.56, 0.032], 'String', '2. QSPICE (Compared)', ...
        'FontWeight', 'bold', 'FontSize', 10, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99], 'ForegroundColor', [0.75, 0.25, 0.05]);

    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.60, 0.678, 0.37, 0.034], 'String', 'Open .qraw ...', ...
        'FontWeight', 'bold', 'BackgroundColor', [0.99, 0.91, 0.86], ...
        'Callback', @(~,~) onOpenFile(2));

    hInfo2 = uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.641, 0.94, 0.034], 'String', 'No file loaded.', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99], 'ForegroundColor', [0.35, 0.35, 0.40]);

    uicontrol('Parent', pLeft, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.611, 0.18, 0.025], 'String', 'Filter:', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.97, 0.98, 0.99]);

    hFilter2 = uicontrol('Parent', pLeft, 'Style', 'edit', 'Units', 'normalized', ...
        'Position', [0.21, 0.611, 0.48, 0.028], 'String', '', ...
        'BackgroundColor', 'w', 'HorizontalAlignment', 'left', ...
        'Callback', @(~,~) onFilterChanged(2));

    hStep2 = uicontrol('Parent', pLeft, 'Style', 'popupmenu', 'Units', 'normalized', ...
        'Position', [0.71, 0.611, 0.26, 0.028], 'String', {'Step 1'}, ...
        'Enable', 'off', 'BackgroundColor', 'w', ...
        'Callback', @(~,~) onSignalSelectionChanged(2));

    hList2 = uicontrol('Parent', pLeft, 'Style', 'listbox', 'Units', 'normalized', ...
        'Position', [0.03, 0.443, 0.94, 0.163], 'String', {'(Load QSPICE .qraw file)'}, ...
        'BackgroundColor', 'w', 'FontName', 'FixedWidth', 'FontSize', 9, ...
        'Callback', @(~,~) onSignalSelectionChanged(2));

    % --- Auto-match checkbox ---
    hAutoMatch = uicontrol('Parent', pLeft, 'Style', 'checkbox', 'Units', 'normalized', ...
        'Position', [0.03, 0.408, 0.94, 0.028], ...
        'String', 'Auto-match signal name (case-insensitive)', ...
        'Value', 1, 'FontSize', 8.5, 'BackgroundColor', [0.97, 0.98, 0.99], ...
        'Callback', @(~,~) onAutoMatchToggled());

    % --- Comparison Settings Panel ---
    pOpts = uipanel('Parent', pLeft, 'Title', 'Comparison Settings', ...
        'Units', 'normalized', 'Position', [0.03, 0.165, 0.94, 0.235], ...
        'BackgroundColor', [0.97, 0.98, 0.99], 'FontWeight', 'bold', 'FontSize', 9);

    uicontrol('Parent', pOpts, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.77, 0.28, 0.16], 'String', 'Time Start (s):', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', 'BackgroundColor', [0.97, 0.98, 0.99]);
    hTStart = uicontrol('Parent', pOpts, 'Style', 'edit', 'Units', 'normalized', ...
        'Position', [0.33, 0.77, 0.42, 0.17], 'String', '', 'BackgroundColor', 'w');

    uicontrol('Parent', pOpts, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.78, 0.56, 0.19, 0.37], 'String', 'Full', ...
        'TooltipString', 'Reset time window to full overlap', ...
        'Callback', @(~,~) resetTimeWindow());

    uicontrol('Parent', pOpts, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.55, 0.28, 0.16], 'String', 'Time End (s):', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', 'BackgroundColor', [0.97, 0.98, 0.99]);
    hTEnd = uicontrol('Parent', pOpts, 'Style', 'edit', 'Units', 'normalized', ...
        'Position', [0.33, 0.55, 0.42, 0.17], 'String', '', 'BackgroundColor', 'w');

    uicontrol('Parent', pOpts, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.32, 0.28, 0.16], 'String', 'Time Grid:', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', 'BackgroundColor', [0.97, 0.98, 0.99]);
    hGridMode = uicontrol('Parent', pOpts, 'Style', 'popupmenu', 'Units', 'normalized', ...
        'Position', [0.33, 0.32, 0.64, 0.18], ...
        'String', {'Union (All Solver Steps)', 'Uniform (20,000 pts)', 'LTspice Grid (Ref)', 'QSPICE Grid (Cmp)'}, ...
        'Value', 1, 'BackgroundColor', 'w', 'Callback', @(~,~) runComparisonIfReady());

    uicontrol('Parent', pOpts, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.03, 0.09, 0.28, 0.16], 'String', 'Interp / 3rd:', ...
        'FontSize', 8.5, 'HorizontalAlignment', 'left', 'BackgroundColor', [0.97, 0.98, 0.99]);
    hInterp = uicontrol('Parent', pOpts, 'Style', 'popupmenu', 'Units', 'normalized', ...
        'Position', [0.33, 0.09, 0.28, 0.18], 'String', {'linear', 'pchip'}, ...
        'Value', 1, 'BackgroundColor', 'w', 'Callback', @(~,~) runComparisonIfReady());
    hThirdPlot = uicontrol('Parent', pOpts, 'Style', 'popupmenu', 'Units', 'normalized', ...
        'Position', [0.63, 0.09, 0.34, 0.18], 'String', {'% Error', 'Parity Plot'}, ...
        'Value', 1, 'BackgroundColor', 'w', 'Callback', @(~,~) updatePlots());

    % --- Action Buttons ---
    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.03, 0.108, 0.94, 0.046], 'String', 'Compare Selected Waveforms', ...
        'FontWeight', 'bold', 'FontSize', 10, ...
        'BackgroundColor', [0.12, 0.47, 0.78], 'ForegroundColor', 'w', ...
        'Callback', @(~,~) runComparison());

    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.03, 0.060, 0.94, 0.040], 'String', 'Batch Compare All Matched Signals', ...
        'FontWeight', 'bold', 'FontSize', 9, 'BackgroundColor', [0.90, 0.94, 0.97], ...
        'Callback', @(~,~) onBatchCompare());

    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.03, 0.014, 0.46, 0.038], 'String', 'Export CSV', ...
        'FontSize', 8.5, 'Callback', @(~,~) onExportCSV());

    uicontrol('Parent', pLeft, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.51, 0.014, 0.46, 0.038], 'String', 'To Workspace', ...
        'FontSize', 8.5, 'Callback', @(~,~) onSendToWorkspace());

    % =========================================================================
    % RIGHT METRICS & PLOTS PANEL
    % =========================================================================
    pMetrics = uipanel('Parent', fig, 'Title', 'Quantitative Closeness Summary', ...
        'Units', 'normalized', 'Position', [0.29, 0.815, 0.70, 0.17], ...
        'BackgroundColor', 'w', 'FontWeight', 'bold', 'FontSize', 9.5, ...
        'BorderType', 'line', 'HighlightColor', [0.80, 0.84, 0.89]);

    hVerdict = uicontrol('Parent', pMetrics, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.015, 0.72, 0.97, 0.24], ...
        'String', 'Open an LTspice (.raw) and a QSPICE (.qraw) file to compare waveforms.', ...
        'FontSize', 10.5, 'FontWeight', 'bold', 'HorizontalAlignment', 'left', ...
        'BackgroundColor', 'w', 'ForegroundColor', [0.20, 0.25, 0.35]);

    hMetricsLeft = uicontrol('Parent', pMetrics, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.015, 0.04, 0.48, 0.66], 'String', '', ...
        'FontName', 'FixedWidth', 'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', 'w', 'ForegroundColor', [0.15, 0.15, 0.18]);

    hMetricsRight = uicontrol('Parent', pMetrics, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.51, 0.04, 0.48, 0.66], 'String', '', ...
        'FontName', 'FixedWidth', 'FontSize', 8.5, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', 'w', 'ForegroundColor', [0.15, 0.15, 0.18]);

    % Plot container panel with 3 axes
    pPlots = uipanel('Parent', fig, 'Units', 'normalized', ...
        'Position', [0.29, 0.015, 0.70, 0.79], ...
        'BackgroundColor', 'w', 'BorderType', 'line', ...
        'HighlightColor', [0.80, 0.84, 0.89]);

    ax1 = axes('Parent', pPlots, 'Units', 'normalized', 'Position', [0.08, 0.70, 0.89, 0.24]);
    ax2 = axes('Parent', pPlots, 'Units', 'normalized', 'Position', [0.08, 0.39, 0.89, 0.24]);
    ax3 = axes('Parent', pPlots, 'Units', 'normalized', 'Position', [0.08, 0.08, 0.89, 0.24]);
    grid(ax1, 'on'); title(ax1, 'Waveform Overlay (LTspice vs QSPICE)');
    grid(ax2, 'on'); title(ax2, 'Pointwise Difference (QSPICE - LTspice)');
    grid(ax3, 'on'); title(ax3, 'Normalized Error (% of Ref Pk-Pk)');

    % Preload files if supplied as arguments
    if nargin >= 1 && ~isempty(ltFileInit)
        loadFileIntoSlot(1, char(ltFileInit));
    end
    if nargin >= 2 && ~isempty(qFileInit)
        loadFileIntoSlot(2, char(qFileInit));
    end
    if ~isempty(state.raw1) && ~isempty(state.raw2)
        autoSelectInitialPair();
        runComparison();
    end

    % =========================================================================
    % CALLBACKS
    % =========================================================================

    function onOpenFile(slot)
        if slot == 1
            filterSpec = {'*.raw', 'SPICE Waveform Files (*.raw)'; '*.*', 'All Files'};
            dlgTitle = 'Select LTspice (.raw) Waveform File';
        else
            filterSpec = {'*.qraw', 'SPICE Waveform Files (*.qraw)'; '*.*', 'All Files'};
            dlgTitle = 'Select QSPICE (.qraw) Waveform File';
        end
        [fName, fPath] = uigetfile(filterSpec, dlgTitle, state.lastDir);
        if isequal(fName, 0)
            return;
        end
        state.lastDir = fPath;
        loadFileIntoSlot(slot, fullfile(fPath, fName));
        if ~isempty(state.raw1) && ~isempty(state.raw2)
            autoSelectInitialPair();
            runComparison();
        end
    end

    function loadFileIntoSlot(slot, fullPath)
        try
            set(fig, 'Pointer', 'watch');
            drawnow;
            raw = readSpiceRaw(fullPath);
            set(fig, 'Pointer', 'arrow');
        catch ME
            set(fig, 'Pointer', 'arrow');
            errordlg(sprintf('Failed to read file:\n%s\n\n%s', fullPath, ME.message), ...
                     'File Read Error');
            return;
        end

        [~, baseName, ext] = fileparts(fullPath);
        tSpanStr = sprintf('%.3g..%.3g s', min(raw.time), max(raw.time));
        infoStr = sprintf('%s%s | %s (%s) | %d pts | %d sigs | %s', ...
            baseName, ext, raw.simulator, raw.tracePrecision, raw.numPoints, ...
            numel(raw.allVariableNames), tSpanStr);

        if isfield(raw, 'stepLabels') && numel(raw.stepLabels) == raw.numSteps
            stepLabels = raw.stepLabels;
        else
            stepLabels = cell(1, raw.numSteps);
            for s = 1:raw.numSteps
                stepLabels{s} = sprintf('Step %d', s);
            end
        end

        if slot == 1
            state.raw1 = raw;
            set(hInfo1, 'String', infoStr);
            set(hStep1, 'String', stepLabels, 'Value', 1);
            if raw.numSteps > 1
                set(hStep1, 'Enable', 'on');
            else
                set(hStep1, 'Enable', 'off');
            end
            set(hFilter1, 'String', '');
            refreshSignalList(1);
        else
            state.raw2 = raw;
            set(hInfo2, 'String', infoStr);
            set(hStep2, 'String', stepLabels, 'Value', 1);
            if raw.numSteps > 1
                set(hStep2, 'Enable', 'on');
            else
                set(hStep2, 'Enable', 'off');
            end
            set(hFilter2, 'String', '');
            refreshSignalList(2);
        end

        resetTimeWindow();
    end

    function refreshSignalList(slot)
        if slot == 1
            raw = state.raw1;
            hFilt = hFilter1;
            hLst  = hList1;
        else
            raw = state.raw2;
            hFilt = hFilter2;
            hLst  = hList2;
        end

        if isempty(raw)
            return;
        end

        allNames = raw.allVariableNames;
        q = strtrim(get(hFilt, 'String'));
        if isempty(q)
            vis = allNames;
        else
            keep = false(size(allNames));
            for i = 1:numel(allNames)
                if ~isempty(strfind(lower(allNames{i}), lower(q))) %#ok<STREMP>
                    keep(i) = true;
                end
            end
            vis = allNames(keep);
        end

        if isempty(vis)
            vis = {'(No signals match filter)'};
        end

        if slot == 1
            state.visNames1 = vis;
        else
            state.visNames2 = vis;
        end
        set(hLst, 'String', vis, 'Value', 1);
    end

    function onFilterChanged(slot)
        refreshSignalList(slot);
        if ~isempty(state.raw1) && ~isempty(state.raw2)
            if get(hAutoMatch, 'Value') == 1
                sig = getSelectedSignal(slot);
                if ~isempty(sig)
                    matchSignalInSlot(3 - slot, sig);
                end
            end
            runComparisonIfReady();
        end
    end

    function onAutoMatchToggled()
        if get(hAutoMatch, 'Value') == 1 && ~isempty(state.raw1) && ~isempty(state.raw2)
            sig1 = getSelectedSignal(1);
            if ~isempty(sig1)
                matchSignalInSlot(2, sig1);
                runComparisonIfReady();
            end
        end
    end

    function s = normalizeSigName(name)
        s = lower(regexprep(strtrim(char(name)), '\s+', ''));
    end

    function matched = matchSignalInSlot(targetSlot, sigName)
    % Case-insensitive, whitespace-normalized match in targetSlot.
    % Searches currently filtered list first; if hidden by filter, searches
    % all signals in targetSlot and clears its filter so the match is visible.
        matched = false;
        if targetSlot == 1
            raw = state.raw1; vis = state.visNames1; hFilt = hFilter1; hLst = hList1;
        else
            raw = state.raw2; vis = state.visNames2; hFilt = hFilter2; hLst = hList2;
        end
        if isempty(raw) || isempty(sigName)
            return;
        end

        targetKey = normalizeSigName(sigName);

        % 1. Search visible (filtered) list first
        visKeys = cellfun(@normalizeSigName, vis, 'UniformOutput', false);
        hit = find(strcmp(visKeys, targetKey), 1);
        if ~isempty(hit)
            set(hLst, 'Value', hit);
            matched = true;
            return;
        end

        % 2. Search full signal list and clear target filter if found
        allKeys = cellfun(@normalizeSigName, raw.allVariableNames, 'UniformOutput', false);
        hitAll = find(strcmp(allKeys, targetKey), 1);
        if ~isempty(hitAll)
            set(hFilt, 'String', '');
            refreshSignalList(targetSlot);
            set(hLst, 'Value', hitAll);
            matched = true;
        end
    end

    function autoSelectInitialPair()
        % Pick first matching voltage/current signal between both files (case-insensitive)
        if isempty(state.raw1) || isempty(state.raw2)
            return;
        end
        norm2 = cellfun(@normalizeSigName, state.visNames2, 'UniformOutput', false);
        for i = 1:numel(state.visNames1)
            hit = find(strcmp(norm2, normalizeSigName(state.visNames1{i})), 1);
            if ~isempty(hit)
                set(hList1, 'Value', i);
                set(hList2, 'Value', hit);
                return;
            end
        end
    end

    function onSignalSelectionChanged(slot)
        if isempty(state.raw1) || isempty(state.raw2)
            return;
        end
        if get(hAutoMatch, 'Value') == 1
            sig = getSelectedSignal(slot);
            if ~isempty(sig)
                matchSignalInSlot(3 - slot, sig);
            end
        end
        runComparisonIfReady();
    end

    function sig = getSelectedSignal(slot)
        if slot == 1
            raw = state.raw1; vis = state.visNames1; hLst = hList1;
        else
            raw = state.raw2; vis = state.visNames2; hLst = hList2;
        end
        sig = '';
        if isempty(raw) || isempty(vis)
            return;
        end
        idx = get(hLst, 'Value');
        if idx >= 1 && idx <= numel(vis)
            cand = vis{idx};
            if ~strncmpi(cand, '(', 1)
                sig = cand;
            end
        end
    end

    function resetTimeWindow()
        if ~isempty(state.raw1) && ~isempty(state.raw2)
            s1 = get(hStep1, 'Value');
            s2 = get(hStep2, 'Value');
            r1 = state.raw1.stepRanges(min(s1, state.raw1.numSteps), :);
            r2 = state.raw2.stepRanges(min(s2, state.raw2.numSteps), :);
            t1 = state.raw1.time(r1(1):r1(2));
            t2 = state.raw2.time(r2(1):r2(2));
            tS = max(min(t1), min(t2));
            tE = min(max(t1), max(t2));
            if tE > tS
                set(hTStart, 'String', sprintf('%.6g', tS));
                set(hTEnd,   'String', sprintf('%.6g', tE));
            end
        end
    end

    function runComparisonIfReady()
        if ~isempty(state.raw1) && ~isempty(state.raw2) && ...
           ~isempty(getSelectedSignal(1)) && ~isempty(getSelectedSignal(2))
            runComparison();
        end
    end

    function runComparison()
        if isempty(state.raw1) || isempty(state.raw2)
            warndlg('Please load both an LTspice (.raw) and a QSPICE (.qraw) file first.', ...
                    'Files Required');
            return;
        end

        sig1 = getSelectedSignal(1);
        sig2 = getSelectedSignal(2);
        if isempty(sig1) || isempty(sig2)
            warndlg('Please select a signal from both lists.', 'Selection Required');
            return;
        end

        gridMap = {'union', 'uniform', 'ref', 'cmp'};
        gridMode = gridMap{get(hGridMode, 'Value')};

        interpList = get(hInterp, 'String');
        interpMethod = interpList{get(hInterp, 'Value')};

        step1 = get(hStep1, 'Value');
        step2 = get(hStep2, 'Value');

        tSVal = str2double(get(hTStart, 'String'));
        tEVal = str2double(get(hTEnd, 'String'));
        if ~isnan(tSVal) && ~isnan(tEVal) && tEVal > tSVal
            tw = [tSVal, tEVal];
        else
            tw = [];
        end

        try
            set(fig, 'Pointer', 'watch');
            drawnow;
            res = compareWaveforms(state.raw1, sig1, state.raw2, sig2, ...
                'TimeWindow', tw, ...
                'GridMode', gridMode, ...
                'InterpMethod', interpMethod, ...
                'Step1', step1, ...
                'Step2', step2, ...
                'EstimateLag', true);
            state.lastResult = res;
            set(fig, 'Pointer', 'arrow');
        catch ME
            set(fig, 'Pointer', 'arrow');
            errordlg(sprintf('Comparison failed:\n%s', ME.message), 'Comparison Error');
            return;
        end

        updateMetricsPanel();
        updatePlots();
    end

    function updateMetricsPanel()
        res = state.lastResult;
        if isempty(res), return; end
        m = res.metrics;
        s1 = res.stats1;
        s2 = res.stats2;
        u = res.unit;

        % Color-code verdict text
        nPct = m.nrmsePkPkPct;
        if isnan(nPct)
            vColor = [0.20, 0.25, 0.35];
        elseif nPct < 1.0
            vColor = [0.05, 0.52, 0.22]; % Green
        elseif nPct < 5.0
            vColor = [0.75, 0.45, 0.00]; % Amber
        else
            vColor = [0.78, 0.12, 0.12]; % Red
        end

        set(hVerdict, 'ForegroundColor', vColor, 'String', sprintf( ...
            'Verdict: %s   |   %s vs %s   (Grid: %s, %d pts)', ...
            m.closenessGrade, res.label1, res.label2, res.gridMode, res.nPoints));

        leftTxt = sprintf([ ...
            'RMSE (time-wtd)  : %-12.4g %s  (%.3g%% Pk-Pk, %.3g%% RMS)\n' ...
            'MAE  (time-wtd)  : %-12.4g %s  (%.3g%% Pk-Pk)\n' ...
            'Max |Delta|      : %-12.4g %s  (%.3g%% Pk-Pk @ t=%.4g s)\n' ...
            '95th / 99th |Err|: %.4g / %.4g %s\n' ...
            'Mean Offset (DC) : %+-.4g %s'], ...
            m.rmse, u, m.nrmsePkPkPct, m.nrmseRmsPct, ...
            m.mae, u, m.maePkPkPct, ...
            m.maxAbsErr, u, m.maxErrPkPkPct, m.tMaxAbsErr, ...
            m.p95AbsErr, m.p99AbsErr, u, ...
            m.meanOffset, u);

        rightTxt = sprintf([ ...
            'Pearson r / R^2  : %.6f  /  %.6f\n' ...
            'Est. Time Lag dt : %+.4g s  (Lag-aligned RMSE: %.4g %s)\n' ...
            'LTspice  [Min,Max]: [%.4g, %.4g] %s  | Pk-Pk: %.4g | RMS: %.4g\n' ...
            'QSPICE   [Min,Max]: [%.4g, %.4g] %s  | Pk-Pk: %.4g | RMS: %.4g\n' ...
            'Delta Pk-Pk / RMS : %+.4g / %+.4g %s'], ...
            m.pearsonR, m.rSquared, ...
            m.estimatedLagSec, m.lagAlignedRmse, u, ...
            s1.min, s1.max, u, s1.pkpk, s1.rms, ...
            s2.min, s2.max, u, s2.pkpk, s2.rms, ...
            (s2.pkpk - s1.pkpk), (s2.rms - s1.rms), u);

        set(hMetricsLeft, 'String', leftTxt);
        set(hMetricsRight, 'String', rightTxt);
    end

    function updatePlots()
        res = state.lastResult;
        if isempty(res), return; end

        m = res.metrics;
        uStr = res.unit;
        if ~isempty(uStr), yUnitLbl = sprintf(' (%s)', uStr); else, yUnitLbl = ''; end

        span = res.t(end) - res.t(1);
        refT = max(span, max(abs(res.t)));
        if refT < 1e-6,     tScale = 1e9; tUnit = 'ns';
        elseif refT < 1e-3, tScale = 1e6; tUnit = 'us';
        elseif refT < 1,    tScale = 1e3; tUnit = 'ms';
        else,               tScale = 1;   tUnit = 's';
        end

        tPlot = res.t * tScale;
        tMaxPlot = m.tMaxAbsErr * tScale;
        [~, maxIdx] = max(res.absErr);

        % --- Panel 1: Overlay ---
        cla(ax1);
        plot(ax1, tPlot, res.y1, '-', 'Color', [0.00, 0.45, 0.74], 'LineWidth', 1.6, ...
             'DisplayName', res.label1);
        hold(ax1, 'on');
        plot(ax1, tPlot, res.y2, '--', 'Color', [0.85, 0.33, 0.10], 'LineWidth', 1.4, ...
             'DisplayName', res.label2);
        plot(ax1, tMaxPlot, res.y1(maxIdx), 'ko', 'MarkerSize', 7, 'MarkerFaceColor', [1 0.85 0.1], ...
             'DisplayName', sprintf('Max |\\Delta| @ %.4g %s', tMaxPlot, tUnit));
        hold(ax1, 'off');
        grid(ax1, 'on');
        ylabel(ax1, sprintf('Amplitude%s', yUnitLbl));
        title(ax1, sprintf('Overlay: %s  vs  %s', res.label1, res.label2), 'Interpreter', 'none');
        legend(ax1, 'Location', 'southeast', 'Interpreter', 'none');

        % --- Panel 2: Signed Error ---
        cla(ax2);
        patch(ax2, [tPlot(1), tPlot(end), tPlot(end), tPlot(1)], ...
              [-m.rmse, -m.rmse, m.rmse, m.rmse], [0.88, 0.93, 0.99], ...
              'EdgeColor', 'none', 'DisplayName', sprintf('\\pmRMSE (%.3g %s)', m.rmse, uStr));
        hold(ax2, 'on');
        plot(ax2, [tPlot(1), tPlot(end)], [0, 0], ':', 'Color', [0.45, 0.45, 0.45], ...
             'HandleVisibility', 'off');
        plot(ax2, tPlot, res.err, '-', 'Color', [0.64, 0.08, 0.18], 'LineWidth', 1.2, ...
             'DisplayName', 'QSPICE - LTspice');
        plot(ax2, tMaxPlot, m.errAtMax, 'ko', 'MarkerSize', 7, 'MarkerFaceColor', [1 0.85 0.1], ...
             'DisplayName', sprintf('Peak: %+.3g %s', m.errAtMax, uStr));
        hold(ax2, 'off');
        grid(ax2, 'on');
        ylabel(ax2, sprintf('\\Delta%s', yUnitLbl));
        title(ax2, sprintf('Signed Difference (QSPICE - LTspice)   |   RMSE = %.4g %s   |   Max |\\Delta| = %.4g %s', ...
              m.rmse, uStr, m.maxAbsErr, uStr));
        legend(ax2, 'Location', 'southeast');

        % --- Panel 3: Normalized Error % OR Parity ---
        cla(ax3);
        showParity = (get(hThirdPlot, 'Value') == 2);
        if ~showParity
            plot(ax3, [tPlot(1), tPlot(end)], [0, 0], ':', 'Color', [0.45, 0.45, 0.45], ...
                 'HandleVisibility', 'off');
            hold(ax3, 'on');
            plot(ax3, tPlot, res.relErrPct, '-', 'Color', [0.30, 0.15, 0.65], 'LineWidth', 1.2);
            hold(ax3, 'off');
            grid(ax3, 'on');
            xlabel(ax3, sprintf('Time (%s)', tUnit));
            ylabel(ax3, 'Error (% Ref Pk-Pk)');
            title(ax3, sprintf('Normalized Error   |   NRMSE = %.3g%% Pk-Pk   |   Est. Lag = %+.3g %s', ...
                  m.nrmsePkPkPct, m.estimatedLagSec * tScale, tUnit));
            linkaxes([ax1, ax2, ax3], 'x');
            xlim(ax1, [tPlot(1), tPlot(end)]);
        else
            nP = numel(res.y1);
            stride = max(1, floor(nP / 6000));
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
            title(ax3, sprintf('Parity Scatter (y = x ideal)   |   R^2 = %.6f   |   r = %.6f', ...
                  m.rSquared, m.pearsonR));
            linkaxes([ax1, ax2], 'x');
            xlim(ax1, [tPlot(1), tPlot(end)]);
        end
    end

    function onBatchCompare()
        if isempty(state.raw1) || isempty(state.raw2)
            warndlg('Load both files before running batch comparison.', 'Files Required');
            return;
        end

        gridMap = {'union', 'uniform', 'ref', 'cmp'};
        gridMode = gridMap{get(hGridMode, 'Value')};
        interpList = get(hInterp, 'String');
        interpMethod = interpList{get(hInterp, 'Value')};
        tSVal = str2double(get(hTStart, 'String'));
        tEVal = str2double(get(hTEnd, 'String'));
        if ~isnan(tSVal) && ~isnan(tEVal) && tEVal > tSVal
            tw = [tSVal, tEVal];
        else
            tw = [];
        end

        try
            set(fig, 'Pointer', 'watch');
            drawnow;
            [summaryTbl, ~] = batchCompareWaveforms(state.raw1, state.raw2, [], ...
                'TimeWindow', tw, 'GridMode', gridMode, 'InterpMethod', interpMethod, ...
                'Step1', get(hStep1, 'Value'), 'Step2', get(hStep2, 'Value'));
            set(fig, 'Pointer', 'arrow');
        catch ME
            set(fig, 'Pointer', 'arrow');
            errordlg(sprintf('Batch comparison failed:\n%s', ME.message), 'Batch Error');
            return;
        end

        if isempty(summaryTbl)
            warndlg('No signals with matching names were found between the two files.', ...
                    'No Matches');
            return;
        end

        % Display interactive batch summary table in a popup window
        fBatch = figure('Name', 'Batch Comparison Summary (All Matched Signals)', ...
            'NumberTitle', 'off', 'Color', 'w', 'Units', 'normalized', ...
            'Position', [0.12, 0.22, 0.76, 0.52]);

        if isstruct(summaryTbl)
            colNames = fieldnames(summaryTbl);
            nR = numel(summaryTbl);
            nC = numel(colNames);
            tblData = cell(nR, nC);
            for r = 1:nR
                for c = 1:nC
                    tblData{r, c} = summaryTbl(r).(colNames{c});
                end
            end
        else
            colNames = summaryTbl.Properties.VariableNames;
            tblData = table2cell(summaryTbl);
        end

        uitable('Parent', fBatch, 'Units', 'normalized', ...
            'Position', [0.02, 0.14, 0.96, 0.82], ...
            'Data', tblData, 'ColumnName', colNames, 'FontSize', 9);

        uicontrol('Parent', fBatch, 'Style', 'pushbutton', 'Units', 'normalized', ...
            'Position', [0.02, 0.03, 0.22, 0.08], 'String', 'Export Summary CSV...', ...
            'FontWeight', 'bold', ...
            'Callback', @(~,~) onExportBatchCSV(tw, gridMode, interpMethod));

        uicontrol('Parent', fBatch, 'Style', 'pushbutton', 'Units', 'normalized', ...
            'Position', [0.26, 0.03, 0.24, 0.08], 'String', 'Send Table to Workspace', ...
            'Callback', @(~,~) assignBatchToBase(summaryTbl));
    end

    function onExportBatchCSV(tw, gridMode, interpMethod)
        [fName, fPath] = uiputfile('*.csv', 'Save Batch Summary CSV', ...
            fullfile(state.lastDir, 'waveform_batch_comparison.csv'));
        if isequal(fName, 0), return; end
        batchCompareWaveforms(state.raw1, state.raw2, [], ...
            'TimeWindow', tw, 'GridMode', gridMode, 'InterpMethod', interpMethod, ...
            'Step1', get(hStep1, 'Value'), 'Step2', get(hStep2, 'Value'), ...
            'ExportCSV', fullfile(fPath, fName));
        msgbox(sprintf('Saved batch summary to:\n%s', fullfile(fPath, fName)), 'Export Complete');
    end

    function assignBatchToBase(tbl)
        assignin('base', 'spiceBatchSummary', tbl);
        msgbox('Exported variable "spiceBatchSummary" to MATLAB Base Workspace.', 'Workspace Export');
    end

    function onExportCSV()
        res = state.lastResult;
        if isempty(res)
            warndlg('Run a comparison first before exporting.', 'Nothing to Export');
            return;
        end
        defaultName = sprintf('compare_%s.csv', regexprep(res.signal1, '[^a-zA-Z0-9_]', '_'));
        [fName, fPath] = uiputfile('*.csv', 'Export Aligned Waveform Comparison CSV', ...
            fullfile(state.lastDir, defaultName));
        if isequal(fName, 0), return; end

        outPath = fullfile(fPath, fName);
        fid = fopen(outPath, 'w');
        if fid == -1
            errordlg(sprintf('Cannot write file: %s', outPath), 'Export Error');
            return;
        end
        cleanupObj = onCleanup(@() fclose(fid)); %#ok<NASGU>

        fprintf(fid, '# Reference: %s\n# Compared: %s\n', res.label1, res.label2);
        fprintf(fid, '# RMSE=%.8g, MAE=%.8g, MaxAbsErr=%.8g, NRMSE_PkPk_Pct=%.6g, Pearson_r=%.8f\n', ...
            res.metrics.rmse, res.metrics.mae, res.metrics.maxAbsErr, ...
            res.metrics.nrmsePkPkPct, res.metrics.pearsonR);
        fprintf(fid, 'Time_s,Ref_LTspice,Cmp_QSPICE,Diff_Q_minus_LT,RelErr_PkPk_Pct\n');
        mat = [res.t(:), res.y1(:), res.y2(:), res.err(:), res.relErrPct(:)].';
        fprintf(fid, '%.12g,%.10g,%.10g,%.10g,%.8g\n', mat);

        msgbox(sprintf('Exported %d aligned points to:\n%s', numel(res.t), outPath), 'Export Complete');
    end

    function onSendToWorkspace()
        if ~isempty(state.raw1), assignin('base', 'ltRaw', state.raw1); end
        if ~isempty(state.raw2), assignin('base', 'qRaw', state.raw2); end
        if ~isempty(state.lastResult), assignin('base', 'cmpResult', state.lastResult); end
        msgbox('Exported ltRaw, qRaw, and cmpResult to MATLAB Base Workspace.', 'Workspace Export');
    end
end

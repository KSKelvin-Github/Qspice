function [t, y, info] = getSpiceTrace(raw, signalRef, varargin)
% GETSPICETRACE Extract time and waveform vector for a named signal or alias.
%
%   [T, Y] = GETSPICETRACE(RAW, SIGNALREF) extracts the time vector T (1xM)
%   and signal vector Y (1xM) from a struct returned by READSPICERAW.
%   SIGNALREF can be a signal name (case-insensitive, stored trace or QSPICE
%   .alias expression) or a 1-based integer index into RAW.variableNames.
%
%   [T, Y, INFO] = GETSPICETRACE(RAW, SIGNALREF, 'Step', S, 'UniqueTime', TF)
%   selects a specific .step index S (default: 1) and optionally deduplicates
%   repeated timestamps so the output is strictly monotonically increasing
%   for interpolation (default: true).
%
%   Supports QSPICE .alias expressions including:
%     - Differential voltages: V(a,b) -> (V(a)-V(b)), V(a,0) -> V(a), V(0,b) -> (-V(b))
%     - Internal/hierarchical node names (e.g. V(c1#internal), V(x1:n01))
%     - Physical units & SPICE prefixes: 0.001mho, 100umho, 10kohm, .027k, 1s, 1V, 1A
%     - Header .param references (e.g. .param R1=1K) and constants (pi, e)
%     - Nested / chained aliases and standard math functions (abs, sqrt, sin, ddt, etc.)
%
%   See also: readSpiceRaw, compareWaveforms

    stepIdx = 1;
    uniqueTime = true;
    if mod(numel(varargin), 2) ~= 0
        error('getSpiceTrace:InvalidArgs', 'Optional arguments must be Name-Value pairs.');
    end
    for k = 1:2:numel(varargin)
        key = lower(char(varargin{k}));
        val = varargin{k+1};
        switch key
            case 'step'
                stepIdx = double(val);
            case 'uniquetime'
                uniqueTime = logical(val);
            otherwise
                error('getSpiceTrace:UnknownOption', 'Unknown option: %s', char(varargin{k}));
        end
    end

    if stepIdx < 1 || stepIdx > raw.numSteps || floor(stepIdx) ~= stepIdx
        error('getSpiceTrace:InvalidStep', ...
            'Step index %g out of range [1, %d].', stepIdx, raw.numSteps);
    end

    rRange = raw.stepRanges(stepIdx, :);
    idxRange = rRange(1):rRange(2);
    t = double(raw.time(idxRange));

    info = struct('name', '', 'type', '', 'isAlias', false, 'expr', '', ...
                  'step', stepIdx, 'duplicatesRemoved', 0);

    if isnumeric(signalRef)
        vIdx = double(signalRef);
        if vIdx < 1 || vIdx > raw.numVariables || floor(vIdx) ~= vIdx
            error('getSpiceTrace:InvalidIndex', ...
                'Variable index %g out of range [1, %d].', vIdx, raw.numVariables);
        end
        y = double(raw.data(vIdx, idxRange));
        info.name = raw.variableNames{vIdx};
        info.type = raw.variableTypes{vIdx};
    else
        sigName = strtrim(char(signalRef));
        % 1. Exact case-sensitive match in stored variables
        vIdx = find(strcmp(raw.variableNames, sigName), 1);
        % 2. Case-insensitive match in stored variables
        if isempty(vIdx)
            vIdx = find(strcmpi(raw.variableNames, sigName), 1);
        end

        if ~isempty(vIdx)
            y = double(raw.data(vIdx, idxRange));
            info.name = raw.variableNames{vIdx};
            info.type = raw.variableTypes{vIdx};
        else
            % 3. Search QSPICE aliases
            aIdx = [];
            if isfield(raw, 'aliases') && ~isempty(raw.aliases)
                aNames = {raw.aliases.name};
                aIdx = find(strcmpi(aNames, sigName), 1);
            end
            if isempty(aIdx)
                error('getSpiceTrace:NotFound', ...
                    'Signal "%s" not found in %s.', sigName, raw.filename);
            end
            info.name    = raw.aliases(aIdx).name;
            info.type    = inferTypeFromName(info.name);
            info.isAlias = true;
            info.expr    = raw.aliases(aIdx).expr;
            y = evaluateAliasExpr(info.name, info.expr, raw, idxRange, {lower(info.name)});
        end
    end

    % Ensure row vectors
    t = t(:).';
    y = y(:).';

    % Deduplicate non-strictly-increasing timestamps (common at SPICE switching edges)
    if uniqueTime && numel(t) > 1
        [t, sortOrd] = sort(t, 'ascend');
        y = y(sortOrd);
        % Keep the last value at identical timestamps (post-event state)
        [tUniq, lastIdx] = unique(t, 'last');
        info.duplicatesRemoved = numel(t) - numel(tUniq);
        t = tUniq;
        y = y(lastIdx);
    end
end

function tp = inferTypeFromName(name)
    if strncmpi(name, 'V(', 2)
        tp = 'voltage';
    elseif strncmpi(name, 'I(', 2) || strncmpi(name, 'Ix(', 3)
        tp = 'current';
    elseif strncmpi(name, 'P(', 2)
        tp = 'power';
    else
        tp = 'alias';
    end
end

function y = evaluateAliasExpr(aliasName, expr, raw, idxRange, visitedAliases)
% Safely evaluate a QSPICE .alias expression such as:
%   (0.001mho*V(in,out))
%   (100mho*V(vo,c1#internal))
%   (0.0001mho*V(0,n01))
%   (V(in)-V(out))/1k
%   -I(V1)
    workExpr = strtrim(char(expr));
    nPts = numel(idxRange);
    tVec = double(raw.time(idxRange));

    % 1. Expand 2-node differential voltages V(nodeA, nodeB) -> (V(nodeA)-V(nodeB))
    workExpr = expandDifferentialVoltages(workExpr);

    % 2. Normalize V(0) -> (0) (and V(gnd) -> (0) if V(gnd) is not a stored trace)
    workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])V\(\s*0\s*\)', '(0)', 'ignorecase');
    if ~any(strcmpi(raw.variableNames, 'V(gnd)'))
        workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])V\(\s*gnd\s*\)', '(0)', 'ignorecase');
    end

    % 3. Bind all stored variables (longest name first, case-insensitive) into tv{k}
    %    Note: Using cell indexing tv{k} avoids creating dynamic variable names
    %    and is 100% valid MATLAB syntax (MATLAB identifiers cannot start with '_').
    varNames = raw.variableNames;
    lens = cellfun(@length, varNames);
    [~, order] = sort(lens, 'descend');

    tv = {};
    nBound = 0;

    for i = 1:numel(order)
        vIdx = order(i);
        vName = varNames{vIdx};
        escName = regexptranslate('escape', vName);
        if ~isempty(regexpi(workExpr, escName, 'once'))
            nBound = nBound + 1;
            token = sprintf('tv{%d}', nBound);
            workExpr = regexprep(workExpr, escName, token, 'ignorecase');
            tv{nBound} = double(raw.data(vIdx, idxRange)); %#ok<AGROW>
        end
    end

    % 4. Recursively resolve any referenced chained aliases (with cycle guard)
    if isfield(raw, 'aliases') && ~isempty(raw.aliases)
        aNames = {raw.aliases.name};
        aLens = cellfun(@length, aNames);
        [~, aOrd] = sort(aLens, 'descend');
        for i = 1:numel(aOrd)
            ai = aOrd(i);
            aName = aNames{ai};
            if any(strcmpi(aName, visitedAliases))
                continue;
            end
            escName = regexptranslate('escape', aName);
            if ~isempty(regexpi(workExpr, escName, 'once'))
                nBound = nBound + 1;
                token = sprintf('tv{%d}', nBound);
                workExpr = regexprep(workExpr, escName, token, 'ignorecase');
                tv{nBound} = evaluateAliasExpr( ...
                    aName, raw.aliases(ai).expr, raw, idxRange, [visitedAliases, {lower(aName)}]); %#ok<AGROW>
            end
        end
    end

    % 5. Allow referencing "time"
    if ~isempty(regexpi(workExpr, '(?<![a-zA-Z0-9_])time(?![a-zA-Z0-9_])', 'once'))
        nBound = nBound + 1;
        token = sprintf('tv{%d}', nBound);
        workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])time(?![a-zA-Z0-9_])', token, 'ignorecase');
        tv{nBound} = tVec;
    end

    % 6. Expand SPICE numbers with metric prefixes and QSPICE unit annotations
    %    (e.g. 0.001mho, 1e-3mho, 100umho, 10kohm, .027k, 1s, 1V, 1A)
    workExpr = expandSpiceNumbersAndUnits(workExpr);

    % 7. Bind header .param values (whole-word match, longest first)
    if isfield(raw, 'params') && ~isempty(raw.params)
        pNames = {raw.params.name};
        pLens = cellfun(@length, pNames);
        [~, pOrd] = sort(pLens, 'descend');
        for i = 1:numel(pOrd)
            piIdx = pOrd(i);
            pName = pNames{piIdx};
            escP = regexptranslate('escape', pName);
            pat = sprintf('(?<![a-zA-Z0-9_])%s(?![a-zA-Z0-9_])', escP);
            if ~isempty(regexpi(workExpr, pat, 'once'))
                pValStr = expandSpiceNumbersAndUnits(raw.params(piIdx).expr);
                pVal = str2double(pValStr);
                if isnan(pVal)
                    try
                        pClean = regexprep(pValStr, '[0-9eE\.\+\-\*/\^\(\)\s]', '');
                        if isempty(pClean)
                            pVal = eval(pValStr);
                        end
                    catch
                        pVal = NaN;
                    end
                end
                if ~isnan(pVal)
                    nBound = nBound + 1;
                    token = sprintf('tv{%d}', nBound);
                    workExpr = regexprep(workExpr, pat, token, 'ignorecase');
                    tv{nBound} = pVal; %#ok<AGROW>
                end
            end
        end
    end

    % 8. Bind mathematical constants pi and e (outside scientific notation)
    workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])pi(?![a-zA-Z0-9_])', ...
        '3.141592653589793', 'ignorecase');
    workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_\.])e(?![a-zA-Z0-9_\+\-])', ...
        '2.718281828459045', 'ignorecase');

    % Map SPICE ln() -> MATLAB log(), and d() -> ddt()
    workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])ln\s*\(', 'log(', 'ignorecase');
    workExpr = regexprep(workExpr, '(?<![a-zA-Z0-9_])d\s*\(', 'ddt(', 'ignorecase');

    % 9. Convert scalar operators *, /, ^ to elementwise .*, ./, .^
    workExpr = regexprep(workExpr, '(?<!\.)\*', '.*');
    workExpr = regexprep(workExpr, '(?<!\.)/', './');
    workExpr = regexprep(workExpr, '(?<!\.)\^', '.^');

    % 10. Safety validation: allow ONLY tv{\d+}, numbers, safe math funcs, ops, parens
    stripped = regexprep(workExpr, 'tv\{\d+\}', '1');
    safeFuncs = ['(?<![a-zA-Z0-9_])(abs|sqrt|sin|cos|tan|asin|acos|atan|atan2|' ...
                 'sinh|cosh|tanh|exp|log|log10|real|imag|conj|sign|min|max|floor|ceil|round|ddt)(?=\s*\()'];
    stripped = regexprep(stripped, safeFuncs, '', 'ignorecase');
    stripped = regexprep(stripped, '[0-9eE\.\+\-\*/\^\(\),\s]', '');
    if ~isempty(stripped)
        error('getSpiceTrace:UnsupportedAlias', ...
            'Cannot safely evaluate QSPICE alias "%s" = "%s" (unexpected tokens: "%s").', ...
            aliasName, expr, stripped);
    end

    % 11. Local helper for time-derivative aliases if used, then evaluate
    ddt = @(x) safeDerivative(x, tVec); %#ok<NASGU>
    try
        y = eval(workExpr);
    catch ME
        error('getSpiceTrace:AliasEvalFailed', ...
            'Failed evaluating QSPICE alias "%s"\n  Formula: %s\n  Parsed:  %s\n  Error:   %s', ...
            aliasName, expr, workExpr, ME.message);
    end

    if isscalar(y)
        y = repmat(double(y), 1, nPts);
    else
        y = double(y);
    end
end

function dx = safeDerivative(x, tVec)
% Numerical time derivative dx/dt handling duplicate timestamps safely.
    n = numel(tVec);
    if isscalar(x)
        dx = zeros(1, n);
        return;
    end
    dx = zeros(1, n);
    if n < 2
        return;
    end
    dt = diff(tVec);
    dy = diff(x);
    valid = dt ~= 0;
    slopes = zeros(1, n - 1);
    slopes(valid) = dy(valid) ./ dt(valid);
    dx(1) = slopes(1);
    dx(end) = slopes(end);
    if n > 2
        dx(2:end-1) = 0.5 * (slopes(1:end-1) + slopes(2:end));
    end
end

function out = expandDifferentialVoltages(expr)
% Convert QSPICE 2-node differential voltages V(a,b) into (V(a)-V(b)).
%   V(in,0)    -> V(in)
%   V(0,out)   -> (-V(out))
%   V(in,out)  -> (V(in)-V(out))
    out = expr;
    pat = '(?<![a-zA-Z0-9_])V\(\s*([^,\(\)]+?)\s*,\s*([^,\(\)]+?)\s*\)';
    while true
        [sIdx, eIdx, tok] = regexpi(out, pat, 'start', 'end', 'tokens', 'once');
        if isempty(sIdx)
            break;
        end
        n1 = strtrim(tok{1});
        n2 = strtrim(tok{2});
        isZero1 = strcmp(n1, '0') || strcmpi(n1, 'gnd');
        isZero2 = strcmp(n2, '0') || strcmpi(n2, 'gnd');
        if isZero1 && isZero2
            rep = '(0)';
        elseif isZero2
            rep = sprintf('V(%s)', n1);
        elseif isZero1
            rep = sprintf('(-V(%s))', n2);
        else
            rep = sprintf('(V(%s)-V(%s))', n1, n2);
        end
        out = [out(1:sIdx-1), rep, out(eIdx+1:end)];
    end
end

function out = expandSpiceNumbersAndUnits(s)
% Expand SPICE numeric literals with optional metric prefix and/or QSPICE
% physical unit suffix into pure MATLAB numeric expressions.
%
% Examples:
%   0.001mho   -> 0.001
%   1e-3mho    -> 1e-3
%   100umho    -> (100*1e-6)
%   1mmho      -> (1*1e-3)
%   10kohm     -> (10*1e3)
%   1megohm    -> (1*1e6)
%   .027k      -> (.027*1e3)
%   1s, 1V, 1A -> 1
    out = char(s);

    % Normalize Latin-1 micro (0xB5) and UTF-8 micro (0xC2 0xB5) / ohm (0xCE 0xA9)
    out = strrep(out, char([194, 181]), 'u');
    out = strrep(out, char([206, 188]), 'u');
    out = strrep(out, char([206, 169]), 'ohm');
    out = strrep(out, char(181), 'u');

    % Match any numeric literal immediately followed by an alphabetic suffix
    pat = '(?<![a-zA-Z0-9_])((?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)([a-zA-Z]+)(?![a-zA-Z0-9_])';
    [starts, ends, toks] = regexpi(out, pat, 'start', 'end', 'tokens');
    if isempty(starts)
        return;
    end

    % Replace from right to left so string indices remain valid
    for k = numel(starts):-1:1
        numStr = toks{k}{1};
        sufStr = toks{k}{2};
        [isValid, mult] = parseSpiceSuffix(sufStr);
        if ~isValid
            continue;
        end
        if isempty(mult)
            rep = numStr;
        else
            rep = sprintf('(%s*%s)', numStr, mult);
        end
        out = [out(1:starts(k)-1), rep, out(ends(k)+1:end)];
    end
end

function [isValid, mult] = parseSpiceSuffix(sufRaw)
% Parse a SPICE/QSPICE suffix consisting of an optional metric prefix and/or
% optional physical unit (e.g. 'mho', 'umho', 'kohm', 'meg', 'k', 's', 'V').
    suf = lower(strtrim(sufRaw));
    isValid = false;
    mult = '';

    % 1. Exact pure metric prefix (e.g. 'k', 'meg', 'm', 'u', 'n', 'p', 'f', 'g', 't')
    mDirect = prefixMultiplier(suf);
    if ~isempty(mDirect)
        isValid = true;
        mult = mDirect;
        return;
    end

    % 2. Strip known trailing physical unit (longest first) and validate prefix
    units = {'siemens', 'mhos', 'ohms', 'mho', 'ohm', 'rad', 'deg', 'sec', ...
             'hz', 'v', 'a', 's', 'w', 'f', 'h'};
    for i = 1:numel(units)
        u = units{i};
        nU = numel(u);
        if numel(suf) >= nU && strcmp(suf(end-nU+1:end), u)
            pref = suf(1:end-nU);
            if isempty(pref)
                isValid = true;
                mult = '';
                return;
            end
            mPref = prefixMultiplier(pref);
            if ~isempty(mPref)
                isValid = true;
                mult = mPref;
                return;
            end
        end
    end
end

function mult = prefixMultiplier(pref)
    switch pref
        case 't',   mult = '1e12';
        case 'g',   mult = '1e9';
        case 'meg', mult = '1e6';
        case 'k',   mult = '1e3';
        case 'm',   mult = '1e-3';
        case 'u',   mult = '1e-6';
        case 'n',   mult = '1e-9';
        case 'p',   mult = '1e-12';
        case 'f',   mult = '1e-15';
        otherwise,  mult = '';
    end
end

function raw = readSpiceRaw(filename, varargin)
% READSPICERAW Read LTspice (.raw) or QSPICE (.qraw) transient waveform file.
%
%   RAW = READSPICERAW(FILENAME) reads a binary or ASCII waveform file
%   produced by LTspice (IV, XVII, 24) or QSPICE into a unified MATLAB struct.
%
%   RAW = READSPICERAW(FILENAME, 'HeaderOnly', true) reads only the header
%   metadata and variable names without loading waveform data.
%
%   RAW = READSPICERAW(FILENAME, 'Decompress', true) controls whether LTspice
%   2nd-order compressed binary files (indicated by negative time stamps) are
%   decompressed using quadratic point insertion (default: true).
%
%   Supported formats:
%     - LTspice IV (ASCII/UTF-8 header) and LTspice XVII/24 (UTF-16LE header)
%     - QSPICE (.qraw) binary (all-double or mixed double/single) & ASCII
%     - Interleaved binary, FastAccess binary, and ASCII ("Values:") formats
%     - LTspice 2nd-order waveform compression
%     - Stepped (.step) transient simulations (including unequal step lengths)
%     - QSPICE Alias expressions (e.g. derived resistor currents I(R1))
%
%   Output struct RAW fields:
%     filename          - Full path / input filename
%     simulator         - Detected simulator ('LTspice', 'QSPICE', or 'SPICE')
%     encoding          - Header text encoding ('utf-8' or 'utf-16le')
%     fileFormat        - 'binary' or 'ascii'
%     tracePrecision    - 'double', 'single', or 'ascii'
%     isFastAccess      - Logical flag for FastAccess binary layout
%     title             - Title from header
%     date              - Simulation date from header
%     plotname          - Plotname (e.g. 'Transient Analysis')
%     flags             - Flags string from header
%     command           - Simulator command string (if present)
%     offset            - Axis offset (seconds)
%     isComplex         - True if complex data (e.g. AC analysis)
%     isStepped         - True if stepped simulation detected
%     numPoints         - Total number of points across all steps
%     numVariables      - Number of stored variables (excluding axis/time)
%     axisName          - Name of independent variable (e.g. 'time')
%     axisType          - Type of independent variable (e.g. 'time')
%     variableNames     - 1xN cell array of stored signal names
%     variableTypes     - 1xN cell array of stored signal types
%     aliases           - Struct array with fields .name and .expr (QSPICE)
%     allVariableNames  - Cell array of stored + alias signal names
%     time              - 1xM double vector of time values (all steps)
%     data              - NxM double matrix (rows = stored variables)
%     numSteps          - Number of detected steps (>= 1)
%     stepRanges        - Kx2 matrix of [startIdx, endIdx] for each step
%     notes             - Informational notes about parsing / decompression
%
%   See also: getSpiceTrace, compareWaveforms, spiceCompareApp

    filename = char(filename);

    % Parse optional Name-Value pairs (compatible with all MATLAB & Octave versions)
    headerOnly = false;
    doDecompress = true;
    if mod(numel(varargin), 2) ~= 0
        error('readSpiceRaw:InvalidArgs', 'Optional arguments must be Name-Value pairs.');
    end
    for k = 1:2:numel(varargin)
        key = lower(char(varargin{k}));
        val = varargin{k+1};
        switch key
            case 'headeronly'
                headerOnly = logical(val);
            case 'decompress'
                doDecompress = logical(val);
            otherwise
                error('readSpiceRaw:UnknownOption', 'Unknown option: %s', char(varargin{k}));
        end
    end

    if ~exist(filename, 'file')
        error('readSpiceRaw:FileNotFound', 'File not found: %s', filename);
    end

    fid = fopen(filename, 'rb');
    if fid == -1
        error('readSpiceRaw:OpenFailed', 'Could not open file: %s', filename);
    end
    cleanupObj = onCleanup(@() safeClose(fid)); %#ok<NASGU>

    % Determine total file size
    fseek(fid, 0, 'eof');
    fileSize = ftell(fid);
    fseek(fid, 0, 'bof');

    % Detect text encoding (UTF-16LE vs UTF-8/ASCII) and BOM
    probeLen = min(32, fileSize);
    probeBytes = fread(fid, probeLen, '*uint8');
    fseek(fid, 0, 'bof');

    isUtf16 = false;
    bomOffset = 0;
    if probeLen >= 2 && probeBytes(1) == 255 && probeBytes(2) == 254
        % UTF-16LE BOM (FF FE)
        isUtf16 = true;
        bomOffset = 2;
    elseif probeLen >= 3 && probeBytes(1) == 239 && probeBytes(2) == 187 && probeBytes(3) == 191
        % UTF-8 BOM (EF BB BF)
        isUtf16 = false;
        bomOffset = 3;
    elseif probeLen >= 4
        % LTspice XVII/24 writes UTF-16LE without BOM: ASCII char followed by 0x00
        evenBytes = probeBytes(2:2:end);
        oddBytes  = probeBytes(1:2:end);
        if mean(evenBytes == 0) > 0.75 && mean(oddBytes > 0 & oddBytes < 128) > 0.75
            isUtf16 = true;
        end
    end

    if bomOffset > 0
        fseek(fid, bomOffset, 'bof');
    end

    % Initialize metadata containers
    headerMap = struct();
    rawVarNames = {};
    rawVarTypes = {};
    aliases = struct('name', {}, 'expr', {});
    params  = struct('name', {}, 'expr', {});
    notes = {};

    inVariables = false;
    inAliases = false;
    expectedTotalVars = NaN;
    fileFormat = '';

    % Parse text header line by line until Binary: or Values:
    while ~feof(fid)
        lineStr = readHeaderLine(fid, isUtf16);
        if isnumeric(lineStr) && isequal(lineStr, -1)
            break;
        end

        trimmed = strtrim(lineStr);

        % Check for data section start
        if strcmpi(trimmed, 'Binary:')
            fileFormat = 'binary';
            break;
        elseif strcmpi(trimmed, 'Values:')
            fileFormat = 'ascii';
            break;
        end

        if isempty(trimmed)
            continue;
        end

        % Handle QSPICE standalone ".alias" directive lines
        if strncmpi(trimmed, '.alias', 6) && (numel(trimmed) == 6 || isspace(trimmed(7)))
            inVariables = false;
            inAliases = false;
            a = parseAliasString(strtrim(trimmed(7:end)));
            if ~isempty(a.name)
                aliases(end+1) = a; %#ok<AGROW>
            end
            continue;
        end

        % Handle QSPICE standalone ".param" directive lines (e.g. ".param temp=27")
        if strncmpi(trimmed, '.param', 6) && (numel(trimmed) == 6 || isspace(trimmed(7)))
            inVariables = false;
            inAliases = false;
            p = parseAliasString(strtrim(trimmed(7:end)));
            if ~isempty(p.name)
                params(end+1) = p; %#ok<AGROW>
            end
            continue;
        end

        % Handle inside Variables: block
        if inVariables
            % Variable lines start with an integer ordinal (e.g. "0  time  time")
            tokens = regexp(trimmed, '\s+', 'split');
            idxVal = str2double(tokens{1});
            if numel(tokens) >= 3 && ~isnan(idxVal) && floor(idxVal) == idxVal && idxVal >= 0
                rawVarNames{end+1} = tokens{2}; %#ok<AGROW>
                rawVarTypes{end+1} = tokens{3}; %#ok<AGROW>
                if ~isnan(expectedTotalVars) && numel(rawVarNames) >= expectedTotalVars
                    inVariables = false;
                end
                continue;
            else
                % Reached next header section (e.g., Aliases:, Alias:, Backannotation:)
                inVariables = false;
            end
        end

        % Handle inside multi-line Aliases: block (if present)
        if inAliases
            % Check if this line is a new Key: header
            colonPos = find(trimmed == ':', 1);
            if ~isempty(colonPos)
                possibleKey = strtrim(trimmed(1:colonPos-1));
                if isKnownHeaderKey(possibleKey)
                    inAliases = false;
                end
            end
            if inAliases
                a = parseAliasString(trimmed);
                if ~isempty(a.name)
                    aliases(end+1) = a; %#ok<AGROW>
                end
                continue;
            end
        end

        % Parse standard "Key: Value" header lines
        colonPos = find(trimmed == ':', 1);
        if isempty(colonPos)
            continue;
        end
        keyRaw = strtrim(trimmed(1:colonPos-1));
        valRaw = strtrim(trimmed(colonPos+1:end));
        keyNorm = lower(regexprep(keyRaw, '[^a-zA-Z0-9]', ''));

        if strcmp(keyNorm, 'variables')
            inVariables = true;
            inAliases = false;
        elseif strcmp(keyNorm, 'aliases')
            inAliases = true;
            inVariables = false;
        elseif strcmp(keyNorm, 'alias')
            a = parseAliasString(valRaw);
            if ~isempty(a.name)
                aliases(end+1) = a; %#ok<AGROW>
            end
        else
            headerMap.(keyNorm) = valRaw;
            if strcmp(keyNorm, 'novariables')
                expectedTotalVars = str2double(valRaw);
            end
        end
    end

    if isempty(fileFormat)
        error('readSpiceRaw:InvalidHeader', ...
            'Could not find "Binary:" or "Values:" marker in file: %s', filename);
    end

    dataStartPos = ftell(fid);

    % Extract standard header fields
    titleStr    = getStructField(headerMap, 'title', '');
    dateStr     = getStructField(headerMap, 'date', '');
    plotnameStr = getStructField(headerMap, 'plotname', '');
    flagsStr    = getStructField(headerMap, 'flags', '');
    commandStr  = getStructField(headerMap, 'command', '');
    offsetVal   = str2double(getStructField(headerMap, 'offset', '0'));
    if isnan(offsetVal), offsetVal = 0; end

    totalVars = str2double(getStructField(headerMap, 'novariables', num2str(numel(rawVarNames))));
    numPoints = str2double(getStructField(headerMap, 'nopoints', '0'));

    if isnan(totalVars) || totalVars < 1 || numel(rawVarNames) < 1
        error('readSpiceRaw:NoVariables', 'No variables found in header of %s', filename);
    end
    if numel(rawVarNames) ~= totalVars
        notes{end+1} = sprintf('Header declared %d variables, parsed %d.', totalVars, numel(rawVarNames));
        totalVars = numel(rawVarNames);
    end

    % Detect simulator dialect
    [~, ~, ext] = fileparts(filename);
    if strcmpi(ext, '.qraw') || ~isempty(regexpi(commandStr, 'qspice')) || ~isempty(aliases)
        simulator = 'QSPICE';
    elseif ~isempty(regexpi(commandStr, 'ltspice')) || isUtf16
        simulator = 'LTspice';
    else
        simulator = 'SPICE';
    end

    isComplex    = ~isempty(regexpi(flagsStr, '\<complex\>'));
    isFastAccess = ~isempty(regexpi(flagsStr, 'fastaccess'));
    isDoubleFlag = ~isempty(regexpi(flagsStr, '\<double\>'));
    isSteppedHdr = ~isempty(regexpi(flagsStr, '\<stepped\>'));

    % Build output struct
    raw = struct();
    raw.filename         = filename;
    raw.simulator        = simulator;
    if isUtf16
        raw.encoding     = 'utf-16le';
    else
        raw.encoding     = 'utf-8';
    end
    raw.fileFormat       = fileFormat;
    raw.tracePrecision   = '';
    raw.isFastAccess     = isFastAccess;
    raw.title            = titleStr;
    raw.date             = dateStr;
    raw.plotname         = plotnameStr;
    raw.flags            = flagsStr;
    raw.command          = commandStr;
    raw.offset           = offsetVal;
    raw.isComplex        = isComplex;
    raw.isStepped        = isSteppedHdr;
    raw.numPoints        = numPoints;
    raw.numVariables     = totalVars - 1;
    raw.axisName         = rawVarNames{1};
    raw.axisType         = rawVarTypes{1};
    raw.variableNames    = rawVarNames(2:end);
    raw.variableTypes    = rawVarTypes(2:end);
    raw.aliases          = aliases;
    raw.params           = params;
    if isempty(aliases)
        raw.allVariableNames = raw.variableNames;
    else
        aliasNames = {aliases.name};
        % Keep only aliases not already in stored variableNames
        newMask = true(size(aliasNames));
        for ai = 1:numel(aliasNames)
            if any(strcmpi(aliasNames{ai}, raw.variableNames))
                newMask(ai) = false;
            end
        end
        raw.allVariableNames = [raw.variableNames, aliasNames(newMask)];
    end
    raw.time       = [];
    raw.data       = [];
    raw.numSteps   = 1;
    raw.stepRanges = [1, numPoints];
    raw.stepLabels = {'Step 1'};
    raw.notes      = notes;

    if headerOnly
        return;
    end

    if isComplex
        error('readSpiceRaw:ComplexNotSupported', ...
            ['File "%s" contains complex data (Plotname: "%s"). ' ...
             'This tool is configured for real-valued Transient Analysis (.tran) waveforms.'], ...
            filename, plotnameStr);
    end

    nTraces = totalVars - 1;

    % =========================================================================
    % READ WAVEFORM DATA (BINARY OR ASCII)
    % =========================================================================
    if strcmp(fileFormat, 'binary')
        remBytes    = fileSize - dataStartPos;
        bytesDouble = numPoints * 8 * totalVars;
        bytesMixed  = numPoints * (8 + 4 * nTraces);

        % Auto-detect trace precision from exact byte size + flags + simulator
        if numPoints > 0 && remBytes == bytesDouble
            tracePrec = 'double';
        elseif numPoints > 0 && remBytes == bytesMixed
            tracePrec = 'single';
        elseif isDoubleFlag && remBytes >= bytesDouble
            tracePrec = 'double';
        elseif strcmp(simulator, 'QSPICE') && remBytes >= bytesDouble
            % Check if this is a multi-plot mixed file vs single-plot double file
            if remBytes > bytesMixed && looksLikeHeaderAt(fid, dataStartPos + bytesMixed, isUtf16)
                tracePrec = 'single';
            else
                tracePrec = 'double';
            end
        elseif remBytes >= bytesMixed
            tracePrec = 'single';
        else
            % Truncated file: adjust numPoints to available complete records
            if isDoubleFlag || strcmp(simulator, 'QSPICE')
                recBytes = 8 * totalVars;
                tracePrec = 'double';
            else
                recBytes = 8 + 4 * nTraces;
                tracePrec = 'single';
            end
            availPts = floor(remBytes / recBytes);
            raw.notes{end+1} = sprintf( ...
                'File shorter than header No. Points (%d); reading %d available points.', ...
                numPoints, availPts);
            numPoints = availPts;
            raw.numPoints = numPoints;
        end
        raw.tracePrecision = tracePrec;

        if numPoints == 0
            raw.time = zeros(1, 0);
            raw.data = zeros(nTraces, 0);
            raw.stepRanges = zeros(0, 2);
            return;
        end

        fseek(fid, dataStartPos, 'bof');

        if isFastAccess
            % FastAccess: variable-by-variable contiguous storage
            timeVec = fread(fid, numPoints, 'double', 0, 'ieee-le').';
            dataMat = zeros(nTraces, numPoints);
            if strcmp(tracePrec, 'double')
                for v = 1:nTraces
                    dataMat(v, :) = fread(fid, numPoints, 'double', 0, 'ieee-le').';
                end
            else
                for v = 1:nTraces
                    dataMat(v, :) = fread(fid, numPoints, 'float32=>double', 0, 'ieee-le').';
                end
            end
        else
            % Standard interleaved point-by-point storage
            if strcmp(tracePrec, 'double')
                rawMat = fread(fid, [totalVars, numPoints], 'double', 0, 'ieee-le');
                if size(rawMat, 2) ~= numPoints
                    error('readSpiceRaw:ReadError', ...
                        'Expected %d double records, got %d.', numPoints, size(rawMat, 2));
                end
                timeVec = rawMat(1, :);
                dataMat = rawMat(2:end, :);
            else
                % Mixed: 8-byte double time + nTraces * 4-byte float32 traces
                timeVec = fread(fid, numPoints, 'double', nTraces * 4, 'ieee-le').';
                if nTraces > 0
                    fseek(fid, dataStartPos + 8, 'bof');
                    precStr = sprintf('%d*float32=>double', nTraces);
                    vals = fread(fid, nTraces * numPoints, precStr, 8, 'ieee-le');
                    if numel(vals) ~= nTraces * numPoints
                        error('readSpiceRaw:ReadError', ...
                            'Expected %d float32 trace values, got %d.', ...
                            nTraces * numPoints, numel(vals));
                    end
                    dataMat = reshape(vals, nTraces, numPoints);
                else
                    dataMat = zeros(0, numPoints);
                end
            end
        end

    else
        % ASCII "Values:" format
        raw.tracePrecision = 'ascii';
        if isUtf16
            remBytes = fileSize - dataStartPos;
            txt = fread(fid, floor(remBytes / 2), 'uint16=>char', 0, 'ieee-le').';
            vals = sscanf(txt, '%g');
        else
            vals = fscanf(fid, '%g');
        end
        stride = totalVars + 1; % point_index + axis + nTraces
        actualPts = floor(numel(vals) / stride);
        if actualPts < numPoints
            raw.notes{end+1} = sprintf('ASCII data contained %d points (header: %d).', ...
                actualPts, numPoints);
            numPoints = actualPts;
            raw.numPoints = numPoints;
        end
        mat = reshape(vals(1:stride*numPoints), stride, numPoints);
        timeVec = mat(2, :);
        dataMat = mat(3:end, :);
    end

    % =========================================================================
    % DETECT STEPS & HANDLE LTSPICE 2ND-ORDER COMPRESSION
    % =========================================================================
    % Check for LTspice 2nd-order compression (negative timestamps inside a sweep)
    hasNegTime = numel(timeVec) >= 3 && any(timeVec(2:end-1) < 0);

    if hasNegTime && doDecompress && ~isSteppedHdr
        [timeVec, dataMat, noteStr] = decompressSecondOrder(timeVec, dataMat);
        if ~isempty(noteStr)
            raw.notes{end+1} = noteStr;
        end
    elseif hasNegTime
        timeVec = abs(timeVec);
        raw.notes{end+1} = 'Applied abs() to negative timestamps (2nd-order compression markers).';
    end

    % Apply header Offset
    if offsetVal ~= 0
        timeVec = timeVec + offsetVal;
    end

    % Detect stepped simulation boundaries (including QSPICE parameter columns)
    paramIdx = find(strcmpi(raw.variableTypes, 'parameter'));
    [stepRanges, stepLabels] = detectSteps(timeVec, isSteppedHdr, dataMat, raw.variableNames, paramIdx);
    numSteps = size(stepRanges, 1);

    % If stepped AND had negative timestamps, decompress each step independently
    if hasNegTime && doDecompress && isSteppedHdr
        newTimeParts = cell(1, numSteps);
        newDataParts = cell(1, numSteps);
        newRanges = zeros(numSteps, 2);
        cursor = 1;
        for s = 1:numSteps
            idx = stepRanges(s, 1):stepRanges(s, 2);
            [ts, ds, ~] = decompressSecondOrder(timeVec(idx), dataMat(:, idx));
            newTimeParts{s} = ts;
            newDataParts{s} = ds;
            nS = numel(ts);
            newRanges(s, :) = [cursor, cursor + nS - 1];
            cursor = cursor + nS;
        end
        timeVec = [newTimeParts{:}];
        dataMat = [newDataParts{:}];
        stepRanges = newRanges;
    end

    raw.time       = timeVec;
    raw.data       = dataMat;
    raw.numPoints  = numel(timeVec);
    raw.numSteps   = numSteps;
    raw.stepRanges = stepRanges;
    raw.stepLabels = stepLabels;
    if numSteps > 1
        raw.isStepped = true;
    end
end

% =============================================================================
% LOCAL HELPER FUNCTIONS
% =============================================================================

function safeClose(fid)
    if fid ~= -1
        try
            fclose(fid);
        catch
        end
    end
end

function lineStr = readHeaderLine(fid, isUtf16)
% Read one line of text from either UTF-8/ASCII or UTF-16LE file, stopping
% immediately after '\n' so ftell(fid) points right at the next line / binary data.
    if ~isUtf16
        lineStr = fgetl(fid);
        if ischar(lineStr)
            lineStr = regexprep(lineStr, '\r$', '');
        end
        return;
    end

    % UTF-16LE line reader
    chars = '';
    chunkSize = 128;
    while ~feof(fid)
        [buf, cnt] = fread(fid, chunkSize, 'uint16', 0, 'ieee-le');
        if cnt == 0
            break;
        end
        nlIdx = find(buf == 10, 1); % LF (0x000A)
        if isempty(nlIdx)
            chars = [chars, char(buf.')]; %#ok<AGROW>
        else
            if nlIdx > 1
                chars = [chars, char(buf(1:nlIdx-1).')]; %#ok<AGROW>
            end
            % Rewind bytes read past LF
            fseek(fid, -(cnt - nlIdx) * 2, 'cof');
            % Strip trailing CR (0x000D)
            if ~isempty(chars) && double(chars(end)) == 13
                chars(end) = [];
            end
            lineStr = chars;
            return;
        end
    end

    if isempty(chars)
        lineStr = -1;
    else
        if double(chars(end)) == 13
            chars(end) = [];
        end
        lineStr = chars;
    end
end

function tf = isKnownHeaderKey(keyStr)
    known = {'title', 'date', 'plotname', 'flags', 'novariables', 'nopoints', ...
             'offset', 'command', 'backannotation', 'variables', 'aliases', ...
             'alias', 'output', 'binary', 'values', 'notes', 'step'};
    kn = lower(regexprep(keyStr, '[^a-zA-Z0-9]', ''));
    tf = any(strcmp(kn, known));
end

function a = parseAliasString(str)
% Parse QSPICE alias definition:
%   "I(R1) ((V(n1)-V(n2))*1e-3)"  or  "I(R1)=((V(n1)-V(n2))/1000)"
    a = struct('name', '', 'expr', '');
    str = strtrim(str);
    if isempty(str)
        return;
    end
    % Check for whitespace or '=' delimiter after alias name
    eqPos = find(str == '=', 1);
    wsPos = regexp(str, '\s', 'once');

    if ~isempty(eqPos) && (isempty(wsPos) || eqPos < wsPos)
        a.name = strtrim(str(1:eqPos-1));
        a.expr = strtrim(str(eqPos+1:end));
    elseif ~isempty(wsPos)
        a.name = strtrim(str(1:wsPos-1));
        a.expr = strtrim(str(wsPos+1:end));
    end
end

function val = getStructField(s, fieldName, defaultVal)
    if isfield(s, fieldName)
        val = s.(fieldName);
    else
        val = defaultVal;
    end
end

function tf = looksLikeHeaderAt(fid, pos, isUtf16)
    curPos = ftell(fid);
    fseek(fid, pos, 'bof');
    if isUtf16
        b = fread(fid, 12, 'uint16=>char', 0, 'ieee-le').';
    else
        b = fread(fid, 12, '*char').';
    end
    fseek(fid, curPos, 'bof');
    tf = strncmpi(strtrim(b), 'Title:', 6);
end

function [tOut, dOut, noteStr] = decompressSecondOrder(tIn, dIn)
% Decompress LTspice 2nd-order compressed transient data using quadratic
% interpolation around negative timestamp markers.
    noteStr = '';
    nPts = numel(tIn);
    if nPts < 3
        tOut = abs(tIn);
        dOut = dIn;
        return;
    end

    % Negative timestamps strictly inside (2 .. nPts-1) mark quadratic segments
    negIdx = find(tIn < 0);
    negIdx = negIdx(negIdx > 1 & negIdx < nPts);
    tAbs = abs(tIn);

    if isempty(negIdx)
        tOut = tAbs;
        dOut = dIn;
        return;
    end

    % Guard against consecutive negative timestamps (rare) by skipping invalid triplets
    validMask = (tAbs(negIdx) > tAbs(negIdx - 1)) & (tAbs(negIdx + 1) > tAbs(negIdx));
    negIdx = negIdx(validMask);
    if isempty(negIdx)
        tOut = tAbs;
        dOut = dIn;
        return;
    end

    x1 = tAbs(negIdx - 1);
    x2 = tAbs(negIdx);
    x3 = tAbs(negIdx + 1);

    % 4 inserted time samples per compressed triplet (same as LTspice2Matlab)
    xNew = [(2*x1 + x2)/3; (x1 + 2*x2)/3; (2*x2 + x3)/3; (x2 + 2*x3)/3];

    % Assemble expanded time grid
    tBig = nan(6, nPts);
    tBig(1, :) = tAbs;
    tBig(4, negIdx) = tAbs(negIdx);
    tBig(1, negIdx) = NaN;
    tBig([2, 3, 5, 6], negIdx) = xNew;

    validLin = find(~isnan(tBig));
    tOut = tBig(validLin).';

    % Identify old vs newly inserted indices in tOut
    tBig([1, 4], :) = NaN;
    isOld = isnan(tBig(validLin));
    newPositions = find(~isOld);
    oldPositions = find(isOld);

    % Lagrange quadratic interpolation weights for the 4 inserted points
    x1sq = repmat(x1.^2, 4, 1);
    x2sq = repmat(x2.^2, 4, 1);
    x3sq = repmat(x3.^2, 4, 1);
    x1m  = repmat(x1, 4, 1);
    x2m  = repmat(x2, 4, 1);
    x3m  = repmat(x3, 4, 1);

    denom = (x1sq - x2sq).*(x2m - x3m) - (x2sq - x3sq).*(x1m - x2m);
    r1 = (xNew.^2 - x1sq) ./ denom;
    r2 = (xNew - x1m) ./ denom;
    p1 = (x2m - x3m).*r1 - (x2sq - x3sq).*r2;
    p3 = (x1m - x2m).*r1 - (x1sq - x2sq).*r2;
    p2 = -p1 - p3;
    p1 = p1 + 1;

    nTraces = size(dIn, 1);
    dOut = zeros(nTraces, numel(tOut));
    for k = 1:nTraces
        yk = dIn(k, :);
        dOut(k, oldPositions) = yk;
        yNew = repmat(yk(negIdx - 1), 4, 1).*p1 + ...
               repmat(yk(negIdx),     4, 1).*p2 + ...
               repmat(yk(negIdx + 1), 4, 1).*p3;
        dOut(k, newPositions) = yNew(:).';
    end

    noteStr = sprintf('Decompressed LTspice 2nd-order binary data: %d -> %d points.', ...
        nPts, numel(tOut));
end

function [stepRanges, stepLabels] = detectSteps(t, isSteppedHdr, dataMat, varNames, paramIdx)
% Detect step ranges in a concatenated transient time vector and build
% descriptive step labels (using QSPICE 'parameter' columns when present).
    nPts = numel(t);
    if nPts == 0
        stepRanges = zeros(0, 2);
        stepLabels = {};
        return;
    end

    % 1. Detect step transitions from strict backward time drops
    backDrops = find(diff(t) < 0) + 1;

    % 2. Also detect transitions where QSPICE 'parameter' columns change value
    paramChanges = [];
    if ~isempty(paramIdx) && size(dataMat, 2) == nPts
        pMat = dataMat(paramIdx, :);
        paramChanges = find(any(diff(pMat, 1, 2) ~= 0, 1)) + 1;
    end

    cuts = unique([backDrops(:).', paramChanges(:).']);

    if ~isempty(cuts)
        starts = [1, cuts];
        ends   = [cuts - 1, nPts];
        stepRanges = [starts(:), ends(:)];
    elseif isSteppedHdr
        % Fallback: check exact restarts at t(1) after time has progressed
        restarts = find(t(2:end) == t(1) & t(1:end-1) > t(1)) + 1;
        if ~isempty(restarts)
            starts = [1, restarts(:).'];
            ends   = [restarts(:).' - 1, nPts];
            stepRanges = [starts(:), ends(:)];
        else
            stepRanges = [1, nPts];
        end
    else
        stepRanges = [1, nPts];
    end

    % Build descriptive labels for each step
    nSteps = size(stepRanges, 1);
    stepLabels = cell(1, nSteps);
    for s = 1:nSteps
        if ~isempty(paramIdx) && size(dataMat, 2) == nPts
            sStart = stepRanges(s, 1);
            parts = cell(1, numel(paramIdx));
            for p = 1:numel(paramIdx)
                vIdx = paramIdx(p);
                parts{p} = sprintf('%s=%g', varNames{vIdx}, dataMat(vIdx, sStart));
            end
            stepLabels{s} = sprintf('Step %d (%s)', s, strjoin(parts, ', '));
        else
            stepLabels{s} = sprintf('Step %d', s);
        end
    end
end

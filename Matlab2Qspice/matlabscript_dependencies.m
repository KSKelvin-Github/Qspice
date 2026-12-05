function [deps, toolboxSummary] = matlabscript_dependencies(folderPath, includeSubfolders)
%MATLABSCRIPT_DEPENDENCIES List file and toolbox dependencies for all .m files in a folder.
%   [deps, toolboxSummary] = matlabscript_dependencies() prompts the user to
%   select a folder and choose whether to scan only the root folder or
%   include all subfolders, then returns per-file dependencies in deps and
%   an aggregated toolbox summary table in toolboxSummary.
%
%   [...] = matlabscript_dependencies(folderPath) prompts for scan scope.
%   [...] = matlabscript_dependencies(folderPath, includeSubfolders) uses the
%   specified logical flag (true = include all subfolders, false = root only).
%
%   Reference:
%   https://www.mathworks.com/help/matlab/matlab_prog/identify-dependencies.html

emptyDeps = struct('file', {}, 'fullPath', {}, 'requiredFiles', {}, 'requiredProducts', {}, 'error', {});
emptySummary = table({}, zeros(0,1), {}, 'VariableNames', {'Toolbox', 'FileCount', 'Files'});

if nargin < 1 || isempty(folderPath)
    folderPath = uigetdir(pwd, 'Select folder containing .m files');
    if isequal(folderPath, 0)
        disp('Folder selection canceled.');
        deps = emptyDeps;
        toolboxSummary = emptySummary;
        return;
    end
end

if ~isfolder(folderPath)
    error('matlabscript_dependencies:InvalidFolder', 'Folder does not exist: %s', folderPath);
end

if nargin < 2 || isempty(includeSubfolders)
    choice = questdlg('Scan only the root folder, or include all subfolders?', ...
        'Folder Scan Scope', ...
        'Root Folder Only', 'Include Subfolders', 'Include Subfolders');
    if isempty(choice)
        disp('Scan scope selection canceled.');
        deps = emptyDeps;
        toolboxSummary = emptySummary;
        return;
    end
    includeSubfolders = strcmp(choice, 'Include Subfolders');
else
    includeSubfolders = logical(includeSubfolders);
end

if includeSubfolders
    mFiles = dir(fullfile(folderPath, '**', '*.m'));
else
    mFiles = dir(fullfile(folderPath, '*.m'));
end
mFiles = mFiles(~[mFiles.isdir]);

if isempty(mFiles)
    fprintf('No .m files found in: %s\n', folderPath);
    deps = emptyDeps;
    toolboxSummary = emptySummary;
    return;
end

% Temporarily add target folder (or full subfolder tree) to path so local helpers resolve
origPath = path;
pathGuard = onCleanup(@() path(origPath));
if includeSubfolders
    addpath(genpath(folderPath));
else
    addpath(folderPath);
end

nFiles = numel(mFiles);
deps = repmat(struct('file', '', 'fullPath', '', 'requiredFiles', {{}}, 'requiredProducts', {{}}, 'error', ''), nFiles, 1);

if includeSubfolders
    scopeLabel = 'root + all subfolders';
else
    scopeLabel = 'root folder only';
end
fprintf('Analyzing %d .m file(s) (%s) in: %s\n\n', nFiles, scopeLabel, folderPath);

rootPrefix = [char(folderPath) filesep];
for k = 1:nFiles
    fullPath = fullfile(mFiles(k).folder, mFiles(k).name);
    if includeSubfolders && startsWith(fullPath, rootPrefix)
        displayName = fullPath(numel(rootPrefix)+1:end);
    else
        displayName = mFiles(k).name;
    end
    deps(k).file = displayName;
    deps(k).fullPath = fullPath;

    fprintf('=== [%d/%d] %s ===\n', k, nFiles, fullPath);
    try
        [fList, pList] = matlab.codetools.requiredFilesAndProducts(fullPath);
        deps(k).requiredFiles = fList(:);
        if isempty(pList)
            deps(k).requiredProducts = {};
        else
            deps(k).requiredProducts = {pList.Name}';
        end

        fprintf('  File dependencies (%d):\n', numel(deps(k).requiredFiles));
        for i = 1:numel(deps(k).requiredFiles)
            fprintf('    - %s\n', deps(k).requiredFiles{i});
        end

        fprintf('  Toolbox dependencies (%d):\n', numel(deps(k).requiredProducts));
        for i = 1:numel(deps(k).requiredProducts)
            fprintf('    - %s\n', deps(k).requiredProducts{i});
        end
    catch ME
        deps(k).error = ME.message;
        warning('matlabscript_dependencies:AnalysisFailed', ...
            'Failed to analyze "%s": %s', displayName, ME.message);
    end
    fprintf('\n');
end

%% Build and print aggregated toolbox summary report
allPairs = cell(0, 2);
for k = 1:nFiles
    prods = deps(k).requiredProducts;
    for i = 1:numel(prods)
        allPairs(end+1, :) = {prods{i}, deps(k).file}; %#ok<AGROW>
    end
end

fprintf('============================================================\n');
fprintf('Toolbox Dependency Summary Report (%d .m file(s), %s)\n', nFiles, scopeLabel);
fprintf('Folder: %s\n', folderPath);
fprintf('============================================================\n');

if isempty(allPairs)
    fprintf('No toolbox dependencies found.\n');
    toolboxSummary = emptySummary;
    return;
end

uniqueTools = unique(allPairs(:, 1));
nTools = numel(uniqueTools);
fileCounts = zeros(nTools, 1);
fileLists = cell(nTools, 1);

for t = 1:nTools
    mask = strcmp(allPairs(:, 1), uniqueTools{t});
    matchedFiles = unique(allPairs(mask, 2), 'stable');
    fileCounts(t) = numel(matchedFiles);
    fileLists{t} = matchedFiles;
end

% Sort by FileCount descending, then Toolbox name ascending
[~, sortIdx] = sortrows([num2cell(-fileCounts), uniqueTools], [1 2]);
uniqueTools = uniqueTools(sortIdx);
fileCounts = fileCounts(sortIdx);
fileLists = fileLists(sortIdx);

toolboxSummary = table(uniqueTools, fileCounts, fileLists, ...
    'VariableNames', {'Toolbox', 'FileCount', 'Files'});

maxNameLen = max(cellfun(@length, uniqueTools));
colW = max(maxNameLen, 12);
fprintf('%-*s  %-10s  %s\n', colW, 'Toolbox', 'FileCount', 'Required By');
fprintf('%s\n', repmat('-', 1, colW + 30));
for t = 1:nTools
    fprintf('%-*s  %-10d  %s\n', colW, uniqueTools{t}, fileCounts(t), strjoin(fileLists{t}, ', '));
end

nFailed = sum(~cellfun(@isempty, {deps.error}));
if nFailed > 0
    fprintf('\nNote: %d file(s) failed dependency analysis (see warnings above).\n', nFailed);
end
fprintf('============================================================\n');

end

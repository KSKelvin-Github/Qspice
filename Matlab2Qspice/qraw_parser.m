function [qraw]=qraw_parser(Qpathname, var_list)
%QRAW_PARSER Parse QSPICE output data file (.qraw) in binary format
%   [qraw] = qraw_parser(Qpathname) parses QSPICE output files
%   [qraw] = qraw_parser(Qpathname, var_list) also exports selected
%       expressions from var_list (e.g. {'V(o)','V(Vsd)','I(Rion)'})
%       to the base workspace as Vo, Vvsd, Irion, etc., along with etime.
%       Qpathname : full path and filename of .qraw
%       var_list  : optional cell array of expression names to export
%       [qraw] : return .qraw info and data
%           qraw.pathname : .qraw path and filename
%           qraw.info : headerlines in .qraw
%           qraw.format : binary or ascii
%           qraw.flags : data format is real or complex (r+jx)
%           qraw.value64 : raw data
%           qraw.id : expression id
%           qraw.expr : expression name
%           qraw.measure : expression measure
%           qraw.data : expression value in qraw.data(:,id)
%               if flags is real, qraw.data is directly extract
%               if flags is complex, qraw.data is extract as r+jx
%               e.g. qraw.data(:,index) : index is index of an expression
%               e.g. qraw.data(qraw.step.rng{n},index) : dataset of step n
%           qraw.step : step related info (struct)
%               qraw.step.status : .step is available of not : true / false
%               qraw.step.idxParam : index in qraw.expr/.measure/.data
%               qraw.step.TotalStep : total step number
%               qraw.step.name : param name
%               qraw.step.textstr : .step string
%               qraw.step.rng : Range for each .step in qraw.data
%               qraw.step.data : param data
%           qraw.alias : interpreted .alias expressions
%
%Github : https://github.com/KSKelvin-Github/Qspice
%last update : 4-Dec-2026

% Check Qpath format : assign Qpathname to Qpath.qraw
if ~isstruct(Qpathname)
    Qpath.qraw = Qpathname;
else
    Qpath = Qpathname;
end

% read info and value from .qraw binary format
qraw.pathname = Qpath.qraw;
fid = fopen(qraw.pathname);
if fid == -1
    error('qraw_parser:FileOpenError', 'Cannot open file: %s', qraw.pathname);
end
qraw.format = '';
idx = 1;
while true  % loop to read before headerlines in .qraw into qraw.info
    C = textscan(fid, '%s', 1 ,'delimiter','');
    % terminate if empty readback or read 'Binary:' or 'Values:'
    if isempty(C{1}) | strcmp(C{1},'Binary:') | strcmp(C{1},'Values:')
        if strcmp(C{1},'Binary:')
            qraw.format = 'binary';
        elseif strcmp(C{1},'Values:')
            qraw.format = 'ascii';
        end
        break;
    end
    qraw.info(idx) = C{1};
    idx = idx+1;
end
qraw.info = qraw.info';     % store information into qraw.info
% flags : real or complex
if sum(strncmp(qraw.info,'Flags: complex',14))>0
    qraw.flags = 'complex';
else
    qraw.flags = 'real';
end
% get all data and store into qraw.value64
if strcmp(qraw.format,'binary')
    % binary format
    dummy = fread(fid,1,'char');    % discard newline character 0x0a
    qraw.value64 = fread(fid,'*float64');   % values in float64 (8 bytes per value)
elseif strcmp(qraw.format,'ascii')
    % ascii format
    fclose(fid);
    disp('qraw_parser() : no data is read to qraw.value64, only support binary format, not ascii format');
    return;
else
    fclose(fid);
    error('qraw_parser:UnknownFormat', 'qraw_parser() : unrecognized .qraw format (missing Binary: or Values: section)');
end
fclose(fid);

% expression into qraw.id, qraw.expr and qraw.measure
n = [find(strcmp(qraw.info,'Variables:')==1)+1:1:length(qraw.info)];
for idx = 1: length(n)
    C=textscan(cell2mat(qraw.info(n(idx))),'%d\t%s\t%s');
    qraw.id(idx) = C{1}+1;      % store expression id
    qraw.expr(idx) = C{2};      % store expression name
    qraw.measure(idx) = C{3};      % store expression unit
end

% reshape qraw.value64 : qraw.value(:,id)
if strcmp(qraw.flags,'real')
    % process for data type : real (.dc|.tran)
    datacolumn = length(qraw.id);
    qraw.data = reshape(qraw.value64,datacolumn,[])';
elseif strcmp(qraw.flags,'complex')
    % process for data type : complex (.ac)
    datacolumn = length(qraw.id)*2-1;
    temp.data = reshape(qraw.value64,datacolumn,[])';
    idx = 1;
    qraw.data(:,1) = temp.data(:,1);
    for idx = 2: length(qraw.id)
        qraw.data(:,idx) = temp.data(:,(idx-1)*2) + 1j*temp.data(:,(idx-1)*2+1);
    end
else
end

% extract .step information
if ~isempty(cell2mat(strfind(qraw.info,'stepped')))     % if .qraw with flags includes 'stepped'
%if ~isempty(find(strcmp(qraw.measure,'parameter')))    % if with .step parameter
    qraw.step.status = true;
    qraw.step.idxParam = find(strcmp(qraw.measure,'parameter'));        % find index of parameter
    qraw.step.name = qraw.expr(qraw.step.idxParam);                     % .step param name
    [C,IA,~] = unique(qraw.data(:,qraw.step.idxParam),'row','stable');  % unique of corresponding param data
    qraw.step.TotalStep = length(C);                                    % total .step number = no. of unique param data
    % construct .step text string and qraw.data index range
    for n = 1: qraw.step.TotalStep
        qraw.step.textstr{n} = [];
        for m = 1: length(qraw.step.name)
            if m == 1
                qraw.step.textstr{n} = char([char(qraw.step.textstr{n}),char(qraw.step.name(m)),'=',num2str(C(n,m))]);
            else
                qraw.step.textstr{n} = char([char(qraw.step.textstr{n}),' ',char(qraw.step.name(m)),'=',num2str(C(n,m))]);
            end
        end
        % Range for each .step in qraw.data : IA is from unique index
        if n ~= qraw.step.TotalStep
            qraw.step.rng{n} = [IA(n):IA(n+1)-1];
        else
            qraw.step.rng{n} = [IA(n):length(qraw.data)];
        end
    end
    % extract .step data
    for m = 1: length(qraw.step.name)
        qraw.step.data{m} = C(:,m)';
    end
else
    qraw.step.status = false;
end

% extract .alias information and append to qraw.id, qraw.expr, qraw.measure, qraw.data
alias_idx = find(strncmp(qraw.info,'.alias',6));
qraw.alias = {};
k = 0;
matlab_builtins = {'pi','sin','cos','tan','asin','acos','atan','abs','sqrt','exp','log','log10','real','imag','angle','conj'};
for idx = 1: length(alias_idx)
    tok = regexp(qraw.info{alias_idx(idx)},'^\.alias\s+(\S+)\s+(.*)$','tokens','once');
    if ~isempty(tok)
        lhs = tok{1};
        rhs = strtrim(tok{2});
        if length(rhs) >= 2 && rhs(1) == '(' && rhs(end) == ')'
            rhs = rhs(2:end-1);
        end
        rhs = regexprep(rhs,'(\d)mho(?![A-Za-z0-9_])','$1');
        rhs = regexprep(rhs,'(\d)s(?![A-Za-z0-9_])','$1');
        rhs = regexprep(rhs,'V\(([^,()]+),([^,()]+)\)','(V($1)-V($2))');
        k = k + 1;
        qraw.alias{k} = [lhs '=' rhs];

        % evaluate alias expression and append to qraw.id, qraw.expr, qraw.measure, qraw.data
        [tok_start, tok_end, tok_match] = regexp(rhs,'(?<![0-9.A-Za-z_])[A-Za-z_][A-Za-z0-9_]*(?:\([^()]+\))?','start','end','match');
        eval_str = rhs;
        valid = true;
        for m = length(tok_match):-1:1
            vname = tok_match{m};
            vidx = find(strcmp(qraw.expr,vname),1);
            if isempty(vidx)
                vidx = find(strcmpi(qraw.expr,vname),1);
            end
            if ~isempty(vidx)
                rep = sprintf('qraw.data(:,%d)',vidx);
            elseif strcmpi(vname,'V(0)')
                rep = '0';
            elseif ismember(lower(vname),matlab_builtins)
                rep = vname;
            else
                valid = false;
                warning('qraw_parser:AliasVarNotFound', ...
                    'Skipped alias "%s": variable "%s" not found in qraw.expr.', qraw.alias{k}, vname);
                break;
            end
            eval_str = [eval_str(1:tok_start(m)-1) rep eval_str(tok_end(m)+1:end)];
        end
        if valid
            eval_str = regexprep(eval_str,'(?<!\.)([*/^])','.$1');
            val = eval(eval_str);
            if isscalar(val)
                val = repmat(val,size(qraw.data,1),1);
            end
            new_idx = length(qraw.id) + 1;
            qraw.id(new_idx) = new_idx;
            qraw.expr{new_idx} = lhs;
            qraw.measure{new_idx} = '';
            qraw.data(:,new_idx) = val;
        end
    end
end

% export requested expressions (plus etime by default) to base workspace
if nargin >= 2 && ~isempty(var_list)
    display('qraw_parser() : var_list is used, generating base workspace variables:');
    tidx = find(strcmpi(qraw.expr,'time'),1);
    if ~isempty(tidx)
        assignin('base', 'etime', qraw.data(:,tidx));
        display(sprintf('  %-20s -> %s', qraw.expr{tidx}, 'etime'));
    end
    if ischar(var_list) || isstring(var_list)
        var_list = cellstr(var_list);
    end
    for idx = 1:length(var_list)
        target = strtrim(char(var_list{idx}));
        vidx = find(strcmp(qraw.expr,target),1);
        if isempty(vidx)
            vidx = find(strcmpi(qraw.expr,target),1);
        end
        if isempty(vidx)
            warning('qraw_parser:VarNotFound', ...
                'Expression "%s" not found in qraw.expr.', target);
            continue;
        end
        tok = regexp(target,'^([A-Za-z]+)\((.+)\)$','tokens','once');
        if ~isempty(tok)
            prefix = tok{1};
            inner = regexprep(lower(tok{2}),'[^A-Za-z0-9_]','');
            varname = [prefix inner];
        else
            varname = regexprep(target,'[^A-Za-z0-9_]','');
        end
        if isempty(varname) || ~isletter(varname(1))
            varname = ['var_' varname];
        end
        assignin('base', varname, qraw.data(:,vidx));
        display(sprintf('  %-20s -> %s', target, varname));
    end
end

end

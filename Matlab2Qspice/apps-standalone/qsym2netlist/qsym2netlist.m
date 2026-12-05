% =========================================================================
% QSYM2NETLIST — Extract Embedded SPICE Netlist from QSPICE Symbol (.qsym)
% =========================================================================
% Description:
%   Reads a QSPICE schematic symbol file (.qsym), locates any embedded
%   subcircuit (.subckt) or device model (.model) definition stored in its
%   «library file: |...» tag, converts the escaped newline sequences (\n)
%   into standard multi-line SPICE netlist text, and saves the extracted
%   netlist as an ANSI-encoded (ISO-8859-1) .txt file in the current folder.
%
%   How it works:
%     1. Prompts the user to select a QSPICE symbol file (.qsym).
%     2. Reads all lines of the .qsym file into a cell array.
%     3. Searches for the '«library file: |' entry holding embedded library text.
%     4. Splits the single-line escaped text ('\n') into individual netlist lines.
%     5. Prints the extracted netlist to the Command Window and writes it to
%        '<symbol_name>.txt'.
%
% GitHub       : https://github.com/KSKelvin-Github/Qspice
% Author       : KSKelvin
% Last Updated : 05-Dec-2026
% =========================================================================

% Clear Command Window, close all open figure windows, and reset workspace
clc;
close all;
clear all;

%% 1. Prompt User to Select .qsym File and Read Raw Text Lines
[filename filepath]=uigetfile('*.qsym');
fid = fopen([filepath filename]);
C = textscan(fid, '%s', 'delimiter' ,'');
qsym.text = C{1};
fclose(fid);

%% 2. Locate and Strip the Embedded Library File Tag
% QSPICE stores embedded .subckt or .model text inside '«library file: |...»'
str = '«library file: |';
idx=find(strncmp(qsym.text,str,length(str))==1);
qsym.libraryfile = char(qsym.text(idx));
qsym.libraryfile = qsym.libraryfile(length(str)+1:end-1);   % Strip prefix tag and trailing '»' delimiter

% Abort if the symbol does not contain an embedded .subckt or .model definition
if isempty(qsym.libraryfile)
    display(['// ',filename,' : library file content is not .subckt or .model']);
    display('// No netlist is extracted, operation terminate');
    return;
end

%% 3. Split Escaped Newline Delimiters ('\n') into Multi-Line Netlist
qsym.netlist = textscan(qsym.libraryfile,'%s','delimiter',{'\\n'});
qsym.netlist = qsym.netlist{1};

%% 4. Write Extracted Netlist to an ANSI-Encoded (.txt) Output File
netlistfilename = [filename(1:end-5),'.txt'];
fileID=fopen(netlistfilename,'w','n',"ISO-8859-1"); % Open output file using ANSI (ISO-8859-1) encoding
if ~(fileID==-1)
    display(['// netlist file is created : ',netlistfilename]);
    display(char(qsym.netlist));
    % Write each netlist line to the output text file
    for n = 1: length(qsym.netlist)
        fprintf(fid,'%s\n',qsym.netlist{n});
    end
else
    display('// netlist file cannot be created! (may be write protected)');
end
fclose('all');
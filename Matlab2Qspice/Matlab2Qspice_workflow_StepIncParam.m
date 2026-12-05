% Demonstrate workflow for sweeping a circuit parameter in a QSPICE schematic (.qsch)
% and plotting its .meas result in MATLAB.
%
% How it works:
%   1. Prompts the user to select a target .qsch file (e.g., example.Class-E.qsch).
%   2. Iterates through a range of load resistance values (Rload = 10 to 500 Ohms).
%   3. Writes updated .param definitions to an external .txt file included by the schematic.
%   4. Converts .qsch to netlist (.cir), runs QSPICE simulation (.qraw), and runs QPOST (.out).
%   5. Parses the .meas result from the .out file, cleans up intermediate simulation files,
%      and plots FET power dissipation versus load resistance.
%
% Output Variables:
%   [qraw] : Simulation waveform data from .qraw (type 'help qraw_parser' for details)
%   [step] : .step parameter data from .cir (type 'help qsch2qraw' for details)
%   [out]  : .meas measurement data from .out (type 'help cir2out' for details)
%
% GitHub      : https://github.com/KSKelvin-Github/Qspice
% Last Update : 05-Dec-2026

clc;
close all;
clear all;

% Display modal instruction dialog and pause execution until the user clicks OK
msg = {
    'Demonstrates the workflow for sweeping a circuit parameter in .qsch and plotting its .meas result.', ...
    '', ...
    'Instructions:', ...    
    'In the Open file selection dialog box:', ...
    '  1. Select the "test-circuits" folder', ...
    '  2. Select "workflow.Class-E.qsch"' ...
};
uiwait(msgbox(msg, 'QSPICE FFT Instructions', 'help', 'modal'));

% Prompt user to select the target QSPICE schematic file (.qsch)
[filename filepath] = uigetfile('*.qsch');

% Define parameter sweep array for load resistance Rload (10 to 500 Ohms in 10-Ohm steps)
var = [10:10:500];

% Loop through each parameter value, run QSPICE simulation, and extract .meas results
for n = 1: length(var)
    % Define circuit parameters to be written into the external .txt include file
    lines = {
        '.param fsw=10Meg'
        '.param Coss=200p'
        '.param Ross=0.4'
        ['.param Rload=',num2str(var(n)),'']
        };
    % Overwrite the schematic's companion .txt file with the current parameter set
    writecell(lines, [filepath,filename(1:end-5),'.txt'], 'FileType', 'text', 'QuoteStrings', false);

    % Run QSPICE simulation and parse waveform (.qraw) and measurement (.out) outputs
    [Qpath,step] = qsch2qraw([filepath,filename]);  % Generate .cir netlist via QUX and simulate .qraw via QSPICE
    qraw = qraw_parser(Qpath);                      % Parse binary .qraw simulation data into MATLAB struct
    [Qpath] = cir2out(Qpath);                       % Execute .meas directives via QPOST to generate .out file
    out = out_parser(Qpath);                        % Parse .out file to extract .meas results
    
    % Remove temporary simulation files before the next sweep iteration
    delete(Qpath.cir);                              % Delete generated .cir netlist file
    delete(Qpath.out);                              % Delete generated .out measurement file
    delete(Qpath.qraw);                             % Delete generated .qraw waveform file

    % Store the first .meas result (FET power dissipation) for the current Rload step
    Pdiss(n) = out.data{1};
end

% Plot FET power dissipation against swept load resistance
plot(var,Pdiss);
xlabel('Rload (Ohms)'); ylabel('FET Dissipation (W)')
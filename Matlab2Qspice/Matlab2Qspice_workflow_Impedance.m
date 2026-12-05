% =========================================================================
% MATLAB-to-QSPICE Impedance & Reflection Coefficient (Gamma) Demo Script
% =========================================================================
% Description:
%   Demonstrates how to compute complex input impedance (Z), reflection
%   coefficient (S11 / Gamma), and equivalent series circuit parameters
%   (Rs-Cs or Rs-Ls) from a QSPICE AC analysis (.ac).
%
%   How it works:
%     1. Displays step-by-step instructions and prompts the user to select
%        a QSPICE schematic (.qsch) configured for .ac analysis.
%     2. Executes the QSPICE simulation, parses the complex .qraw waveform
%        data, and cleans up temporary .cir and .qraw files.
%     3. Prompts the user via interactive dialogs to select the voltage
%        expression, current expression, and current reference direction.
%     4. Computes Z = V/I, reflection coefficient Gamma = (Z - Zo)/(Z + Zo)
%        referenced to Zo = 50 Ohms, and equivalent series R, C, and L values.
%     5. Plots the reflection coefficient on a Smith chart, complex impedance
%        locus, R and jX versus frequency, and equivalent Rs, Cs, and Ls
%        curves across frequency.
%
% Dependencies:
%   qsch2qraw.m, qraw_parser.m
%
% GitHub       : https://github.com/KSKelvin-Github/Qspice
% Last Updated : 05-Dec-2026
% =========================================================================

% Clear Command Window, close all open figure windows, and reset workspace
clc;
close all;
clear all;

% Display instruction dialog and pause execution until the user clicks OK
str = {
    'Demonstrates how to calculate impedance and reflection coefficient (Gamma).', ...
    '', ...
    'Instructions:', ...
    '1. Load "workflow.Impedance (.ac).qsch" from the "test-circuits" folder', ...
    '2. Select V(in) as the voltage', ...
    '3. Select I(V1) as the current', ...
    '4. Select -ve for the current direction' ...
};
waitfor(msgbox(str));

% Prompt user to select a QSPICE schematic (.qsch), run simulation, and parse .qraw
%   - Simulation output is stored in the MATLAB struct 'qraw'
[filename filepath] = uigetfile('*.qsch');
Qpath = qsch2qraw([filepath,filename]);
delete(Qpath.cir);      % Remove temporary netlist file (.cir)
qraw = qraw_parser([Qpath.qraw]);
delete(qraw.pathname);  % Remove temporary waveform file (.qraw)

% Verify that the simulation output is in complex format (.ac analysis)
if ~strcmp(qraw.flags,'complex')
    display('error : this is not a .ac analysis')
    return;
end

% Prompt user to select voltage and current trace indices from parsed expressions
idxF = 1;               % Column 1 in .ac .qraw data corresponds to frequency (Hz)
[idxV,~] = listdlg('PromptString','Select Voltage expression','SelectionMode','single','ListString',qraw.expr,'InitialValue',2);
[idxI,~] = listdlg('PromptString','Select Current expression','SelectionMode','single','ListString',qraw.expr,'InitialValue',3);

% Confirm current reference polarity (+ve entering node vs. -ve out of voltage source)
ButtonName = questdlg('Current Direction?', ...
    'Question', ...
    '+ve', '-ve', '-ve');
switch ButtonName
    case '-ve'
        Isign = -1;
    case '+ve'
        Isign = +1;
end % switch

% Extract frequency vector, voltage phasor, and sign-corrected current phasor
freq = qraw.data(:,idxF);
V = qraw.data(:,idxV);
I = Isign*qraw.data(:,idxI);

% Build readable impedance expression string for plot titles
if Isign == 1
    Zexpr = [cell2mat(qraw.expr(idxV)),'/',cell2mat(qraw.expr(idxI))]
else
    Zexpr = [cell2mat(qraw.expr(idxV)),'/-',cell2mat(qraw.expr(idxI))]
end

% Calculate complex impedance (Z) and reflection coefficient (Gamma / S)
Z = V./I;
Zo = 50;                % Reference characteristic impedance (50 Ohms)
S = (Z-Zo)./(Z+Zo);

% Calculate equivalent series circuit parameters (Rs-Cs or Rs-Ls) at each frequency
Rs = real(Z);           % Equivalent series resistance (Ohms)
XC = imag(Z);           % Capacitive reactance component (Ohms)
XL = imag(Z);           % Inductive reactance component (Ohms)
Cs = -1/2/pi./freq./XC; % Equivalent series capacitance (F)
Ls = XL/2/pi./freq;     % Equivalent series inductance (H)

% Determine appropriate frequency scaling factor and axis unit label
if max(freq)/1e9 > 1
    fscale = 1e9;
    funit = 'GHz';
elseif max(freq)/1e6 > 1
    fscale = 1e6;
    funit = 'MHz';
elseif max(freq)/1e3 > 1
    fscale = 1e3;
    funit = 'kHz';
else
    fscale = 1;
    funit = 'Hz';
end

% Figure 1: Plot Smith Chart (Gamma) and Complex Impedance (Z)
hfig = figure;
set(hfig,'position',[188 142 560 560]);

% Top-left subplot: Reflection coefficient (Gamma) overlaid on a 50-Ohm Smith chart
subplot(2,2,1);
plot(real(S),imag(S),'.','MarkerSize',10); hold on;
func_smithchart;
axis([-1 1 -1 1]);
title({[filename],'S-parameter Gamma'},'interpreter','none')

% Top-right subplot: Complex impedance trajectory on the R-jX plane
subplot(2,2,2);
plot(real(Z),imag(Z),'.','MarkerSize',10);
xlabel('re(Gamma)'); ylabel('im(Gamma)');
title(['Impedance Z=',Zexpr])

% Bottom subplot: Real resistance (R) and imaginary reactance (jX) vs. frequency
subplot(2,2,[3 4]);
plot(freq/fscale,real(Z)); hold on;
plot(freq/fscale,imag(Z));
legend('R','jX','location','best');
xlabel(['Frequency (',funit,')'])
title(['Impedance Z=',Zexpr,' vs Frequency'])

% Figure 2: Plot Equivalent Series Circuit Parameters (Rs, Cs, Ls) vs. Frequency
hfig = figure;
set(hfig,'position',[750 142 460 560]);

% Top subplot: Series resistance Rs vs. frequency
ax(1)=subplot(3,1,1);
semilogx(freq/fscale,Rs);
ylabel('Rs (ohms)');
title('Rs-Cs or Rs-Ls Equivalent Circuit Parameters')

% Middle subplot: Equivalent series capacitance Cs vs. frequency
ax(2)=subplot(3,1,2);
semilogx(freq/fscale,Cs);
ylabel('Cs (F)');

% Bottom subplot: Equivalent series inductance Ls vs. frequency
ax(3)=subplot(3,1,3);
semilogx(freq/fscale,Ls);
ylabel('Ls (H)');
xlabel(['Frequency (',funit,')'])

% Synchronize x-axis zoom/pan across all three equivalent parameter subplots
linkaxes(ax,'x')

% =========================================================================
% Local Helper Function: Overlay Constant-Resistance and Constant-Reactance
% Circles on a Normalized 50-Ohm Smith Chart
% =========================================================================
function func_smithchart();
Zo = 50;
ratio = 2;

% Plot constant-resistance circles (R = 0, 25, 50, 100 Ohms)
for Zrr = Zo*[0 1/ratio 1 ratio];
    Zr = Zrr + linspace(-2000,2000,1000)*j;
    gamma_Zr = (Zr - Zo)./(Zr + Zo);
    plot(real(gamma_Zr),imag(gamma_Zr),'k:');
    hold on;
end

% Plot constant-reactance arcs (X = -100, -50, -25, 0, +25, +50, +100 Ohms)
for Zii = Zo*[-ratio -1 -1/ratio 0 1/ratio 1 ratio]
    Zi = linspace(0,2000,1000) + Zii*j;
    gamma_Zi = (Zi - Zo)./(Zi + Zo);
    plot(real(gamma_Zi),imag(gamma_Zi),'k:');
    hold on;
end

axis square;
xlabel(['Zo=',num2str(Zo),', Line: 0,',num2str(Zo/ratio),',50,',num2str(Zo*ratio),' Ohms']);
end
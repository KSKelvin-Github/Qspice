% Demonstrate workflow for reading QSPICE FFT waveform data (.fft.qraw) and plotting
% linear and decibel (dB) frequency spectra in MATLAB.
%
% How it works:
%   1. Displays setup instructions reminding the user to generate a .fft.qraw file
%      in QSPICE (Note: QSPICE deletes temporary .fft.qraw files upon closing the
%      Waveform Viewer, so the viewer must remain open during selection).
%   2. Prompts the user to select the generated .fft.qraw file.
%   3. Parses the complex frequency-domain data using qraw_parser.
%   4. Plots both linear magnitude and dB magnitude (20*log10) versus frequency
%      on logarithmic x-axes with linked zooming/panning.
%
% Data Structure (qraw):
%   qraw.data(:,1)   : Frequency vector in Hz
%   qraw.data(:,n)   : Complex FFT spectrum for the n-th trace (n >= 2)
%   qraw.expr{n}     : Signal/expression name corresponding to column n
%
% GitHub      : https://github.com/KSKelvin-Github/Qspice
% Last Update : 05-Dec-2026

clc;
close all;
clear all;

% Display modal instruction dialog and pause execution until the user clicks OK
msg = {
    'Demonstrates the workflow for reading FFT .qraw waveform data.', ...
    '', ...
    'Instructions:', ...
    '1. Go to the "test-circuits" folder', ...
    '2. Open "workflow.FFT.qsch" with QSPICE and run the simulation', ...
    '3. In the Waveform Viewer, right-click > FFT > OK', ...
    '4. Keep the Waveform Viewer open, and click OK in this message box to continue'
};
uiwait(msgbox(msg, 'QSPICE FFT Instructions', 'help', 'modal'));

% Prompt user to select the QSPICE FFT output file (.fft.qraw)
[filename filepath] = uigetfile('*.fft.qraw');

% Parse the binary .fft.qraw file into a MATLAB struct
%   - Frequency data in Hz        : qraw.data(:,1)
%   - Complex FFT spectral data   : qraw.data(:,n), where n is the n-th trace
[qraw] = qraw_parser([filepath filename]);

% Create and position figure window for dual-subplot FFT visualization
h=figure;
set(h,'position',[488,142,600 550]);

% Iterate over all FFT signal traces (column 1 is frequency, columns 2+ are signals)
for n = 2 : qraw.id(end)
    % Top subplot: Linear magnitude spectrum on a logarithmic frequency axis
    ax(1)=subplot(2,1,1);
    semilogx(qraw.data(:,1),abs(qraw.data(:,n))); hold on;
    xlabel('Frequency (Hz)'); ylabel('Magnitude')
    
    % Bottom subplot: Decibel (dB) magnitude spectrum on a logarithmic frequency axis
    ax(2)=subplot(2,1,2);
    semilogx(qraw.data(:,1),20*log10(abs(qraw.data(:,n)))); hold on;
    xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)')
end

% Add legend and file title (disable TeX interpreter to display underscores literally)
subplot(2,1,1);
legend(qraw.expr{2:end},'location','best');
title(['Filename : ',filename],'interpreter','none');

% Add legend to the bottom dB subplot
subplot(2,1,2);
legend(qraw.expr{2:end},'location','best');

% Synchronize x-axis limits across both subplots and fit frequency range tightly
linkaxes(ax,'x');
xlim tight;
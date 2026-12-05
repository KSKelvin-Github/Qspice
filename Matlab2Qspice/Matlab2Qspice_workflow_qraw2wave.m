% =========================================================================
% MATLAB-to-QSPICE Waveform-to-Audio (.wav) Export Workflow Script
% =========================================================================
% Description:
%   Demonstrates how to simulate a QSPICE schematic (.qsch), extract two
%   time-domain signals from the resulting waveform data (.qraw), resample
%   them onto a uniform audio sampling grid, and export them as a stereo
%   .wav audio file.
%
%   How it works:
%     1. Prompts the user to select a QSPICE schematic (.qsch) configured for
%        transient (.tran) analysis.
%     2. Executes the simulation via QSPICE, parses the binary .qraw file,
%        and removes temporary .cir and .qraw files from disk.
%     3. Prompts the user to choose Left and Right stereo audio channels from
%        the available simulated waveform expressions.
%     4. Linearly interpolates the non-uniform SPICE time steps to a uniform
%        sampling rate (Fs = 44.1 kHz) and normalizes the Left channel if
%        its peak amplitude exceeds +/-1.0.
%     5. Plots the original SPICE waveforms alongside the resampled audio
%        channels for visual comparison and writes the stereo .wav file to
%        the schematic's directory.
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

% Prompt user to select a QSPICE schematic (.qsch), run simulation, and parse .qraw
[filename, filepath] = uigetfile('*.qsch', 'Select a QSPICE Schematic (.qsch)');
full_qsch_path = fullfile(filepath, filename);
Qpath = qsch2qraw(full_qsch_path);      % Generate .cir and .qraw in source folder
qraw = qraw_parser(Qpath);              % Parse binary .qraw simulation data into MATLAB struct

% Safely clean up temporary simulation artifacts from disk
if isfile(Qpath.cir),  delete(Qpath.cir);  end
if isfile(Qpath.qraw), delete(Qpath.qraw); end

% Prompt user to select Left and Right stereo audio channels from parsed expressions
idxx = 1;   % Column 1 in .tran .qraw data corresponds to simulation time (s)
[idxyL,~] = listdlg('PromptString','Select LEFT channel:','SelectionMode','single','ListString',qraw.expr,'InitialValue',2);
[idxyR,~] = listdlg('PromptString','Select RIGHT channel:','SelectionMode','single','ListString',qraw.expr,'InitialValue',3);

% Resample non-uniform SPICE time steps onto a uniform audio sampling grid
Fs = 44100;     % Standard CD-quality audio sampling frequency (44.1 kHz)
eTime = [qraw.data(1,idxx):1/Fs:qraw.data(end,idxx)];
channelL = interp1(qraw.data(:,idxx),qraw.data(:,idxyL),eTime);
channelR = interp1(qraw.data(:,idxx),qraw.data(:,idxyR),eTime);

% Normalize both channels together to [-1.0, 1.0] if peak exceeds unity to prevent clipping
peakVal = max(abs([channelL, channelR]));
if peakVal > 1
    channelL = channelL / peakVal;
    channelR = channelR / peakVal;
end

% Plot original SPICE waveforms and resampled .wav channels for comparison
figure;

% Tile 1: Original Left channel signal from QSPICE
ax(1)=nexttile;
plot(qraw.data(:,idxx),qraw.data(:,idxyL));
xlabel([qraw.expr{idxx},' (',qraw.measure{idxx},')']);
ylabel([qraw.expr{idxyL},' (',qraw.measure{idxyL},')']);
title(['Qspice data file : ',filename],'interpreter','none');

% Tile 2: Original Right channel signal from QSPICE
ax(2)=nexttile;
plot(qraw.data(:,idxx),qraw.data(:,idxyR));
xlabel([qraw.expr{idxx},' (',qraw.measure{idxx},')']);
ylabel([qraw.expr{idxyR},' (',qraw.measure{idxyR},')']);
title(['Qspice data file : ',filename],'interpreter','none');

% Tile 3: Uniformly resampled Left channel ready for .wav export
ax(3)=nexttile;
plot(eTime,channelL);
xlabel('Time (s)');
ylabel(['Channel L (Fs @',num2str(Fs),'Hz)']);
title(['Re-sampled Signal for .wav file'])

% Tile 4: Uniformly resampled Right channel ready for .wav export
ax(4)=nexttile;
plot(eTime,channelR);
xlabel('Time (s)');
ylabel(['Channel R (Fs @',num2str(Fs),'Hz)']);
title(['Re-sampled Signal for .wav file'])

% Synchronize time-axis zoom and pan across all four subplots
linkaxes(ax,'x');

% Replace .qsch extension with .wav and export stereo audio file to source folder
filename = [filename(1:end-5),'.wav'];
audiowrite([filepath,filename],[channelL' channelR'],Fs);
disp(['WAV file generated: ', fullfile(filepath, filename)]);
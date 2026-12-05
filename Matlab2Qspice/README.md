# Matlab2Qspice

A MATLAB toolkit for running QSPICE circuit simulations headlessly, parsing binary waveform (`.qraw`) and measurement (`.out`) outputs, and visualizing results interactively.

## Overview

`Matlab2Qspice` bridges QSPICE and MATLAB by automating netlist generation (`QUX`), simulation execution (`QSPICE64` / `QSPICE80`), post-processing (`QPOST`), and binary data parsing directly from MATLAB scripts or an App Designer GUI.

## Repository Contents

### Core Library Functions
* **`qsch2qraw.m`** — Converts a QSPICE schematic (`.qsch`) to a netlist (`.cir`) via `QUX`, executes `QSPICE64` or `QSPICE80` (auto-detecting `fastmath=0` / `fastmath=1`), and extracts `.step` sweep metadata from the simulator console output.
* **`qraw_parser.m`** — Parses binary `.qraw` waveform files into a MATLAB struct (`qraw`), supporting real (`.tran`, `.dc`) and complex (`.ac`) data, `.step` sweep indexing, `.alias` expression evaluation, and optional base-workspace variable export.
* **`cir2out.m`** — Runs QSPICE's post-processor (`QPOST`) on a `.cir` netlist to evaluate `.meas` directives and generate a `.out` file.
* **`out_parser.m`** — Parses scalar and complex `.meas` measurement results from `.out` files into a MATLAB struct (`out`).

### Interactive Demos
* **`Matlab2Qspice_CommandLine_DEMO.m`** — End-to-end command-line workflow that prompts for a `.qsch` schematic, runs QSPICE, cleans up temporary files, and launches an interactive axis-selection dialog for 2D line plots, `.step` sweeps, Bode magnitude/phase plots, or `.step` + `.meas` contour plots.
* **`Matlab2Qspice_GUI_DEMO.mlapp`** — MATLAB App Designer graphical interface for loading QSPICE schematics/waveforms and plotting simulation signals interactively.

### Application Workflows
* **`Matlab2Qspice_workflow_Impedance.m`** — Calculates complex input impedance ($Z = V/I$), reflection coefficient ($\Gamma$ / $S_{11}$ referenced to $50\ \Omega$), and equivalent series $R_s\text{-}C_s$ / $R_s\text{-}L_s$ parameters from an `.ac` simulation, plotting results on a Smith chart and frequency curves.
* **`Matlab2Qspice_workflow_qraw2wave.m`** — Resamples two transient signals from a `.tran` simulation onto a uniform $44.1\text{ kHz}$ grid, normalizes peak amplitudes, and exports a stereo `.wav` audio file.
* **`Matlab2Qspice_workflow_ReadFFTqraw.m`** — Reads `.fft.qraw` files generated from the QSPICE Waveform Viewer and plots linear and decibel ($\text{dB}$) frequency spectra.
* **`Matlab2Qspice_workflow_StepIncParam.m`** — Sweeps circuit parameters in MATLAB by updating an external `.txt` include file (`.inc`), executing QSPICE on each step, and plotting `.meas` results across the sweep.

### Utilities
* **`matlabscript_dependencies.m`** — Scans `.m` files in a selected folder (root only or including subfolders) and generates a summary report of required file and MATLAB toolbox dependencies.

## Prerequisites

* **QSPICE** installed in `C:\Program Files\QSPICE\` or `%USERPROFILE%\QSPICE\` (requires `QUX.exe`, `QSPICE64.exe`, `QSPICE80.exe`, and `QPOST.exe`).
* **MATLAB** (with all core `.m` files added to the MATLAB path or current working folder).

## Quick Start

1. Open MATLAB and navigate to the `Matlab2Qspice` directory.
2. Run the interactive command-line demo:
   ```matlab
   Matlab2Qspice_CommandLine_DEMO
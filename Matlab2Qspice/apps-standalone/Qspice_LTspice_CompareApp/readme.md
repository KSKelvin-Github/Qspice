# LTspice vs. QSPICE Waveform Comparator

A lightweight MATLAB toolset for loading, plotting, and quantitatively comparing transient simulation waveforms between **LTspice** (`.raw`) and **QSPICE** (`.qraw`).

## Files Included

Keep the files in the same folder (or on your MATLAB path). All files except `plotWaveformComparison.m` are required for the GUI; `plotWaveformComparison.m` is an optional plotting helper for command-line scripts.

| File | Role | Required for GUI? |
| :--- | :--- | :--- |
| `spiceCompareApp.m` | Interactive GUI application (main entry point) | Yes |
| `readSpiceRaw.m` | Parser for LTspice `.raw` and QSPICE `.qraw` files (binary & ASCII) | Yes |
| `compareWaveforms.m` | Computes waveform closeness metrics | Yes |
| `getSpiceTrace.m` | Extracts time and signal vectors (including `.step` runs and aliases) | Yes |
| `batchCompareWaveforms.m` | Compares all matched signals at once and generates summary tables | Yes |
| `plotWaveformComparison.m` | Standalone 3-panel comparison plot for script/CLI use | No (Optional) |

## Quick Start (GUI)

1. Open MATLAB and `cd` to the folder containing the `.m` files (or add it to your MATLAB path).
2. Launch the app from the MATLAB Command Window:

```matlab
spiceCompareApp
```

Or open it with both files preloaded:

```matlab
spiceCompareApp('sample_data\sample_ltspice.raw', 'sample_data\sample_qspice.qraw')
```

## Using the GUI

1. **Load files**: Click **Open .raw ...** for your LTspice reference file and **Open .qraw ...** for your QSPICE file.
2. **Select signals**: Pick a signal from each list (use **Filter** to search, or keep **Auto-match signal name** checked to automatically select the matching name in File 2). If your simulation used `.step` sweeps, choose the step index from the dropdown.
3. **Adjust settings (optional)**: Set a custom **Time Start (s)** / **Time End (s)** window (click **Full** to reset), choose a **Time Grid** (`Union`, `Uniform`, `LTspice Grid`, or `QSPICE Grid`), and pick an interpolation method (`linear` or `pchip`).
4. **Compare**: Click **Compare Selected Waveforms** to view the 3-panel plot (Overlay, Signed Error, and `% Error` or `Parity Plot`) along with metrics (`RMSE`, `NRMSE %`, `MAE`, `Max |Delta|`, `Mean Offset`, `Pearson r`, `R^2`, and time lag).
5. **Batch & Export**:
   - Click **Batch Compare All Matched Signals** to evaluate every matching signal pair in a sortable table.
   - Click **Export CSV** to save batch results to a `.csv` file, or **To Workspace** to send the current comparison struct (`spiceCmpResult`) to the MATLAB workspace.

## Command-Line Usage (Optional)

You can also run comparisons and generate 3-panel plots directly in scripts without opening the GUI:

```matlab
% Load raw files
rawLT = readSpiceRaw('sample_data\sample_ltspice.raw');
rawQ  = readSpiceRaw('sample_data\sample_qspice.qraw');

% Compare a single signal pair
res = compareWaveforms(rawLT, 'V(vo)', rawQ, 'V(vo)');

% Plot 3-panel comparison (Overlay, Signed Error, % Error)
plotWaveformComparison(res);

% Or show a parity scatter plot in the 3rd panel
plotWaveformComparison(res, 'ShowParity', true);

% Batch compare all matching signals
summary = batchCompareWaveforms(rawLT, rawQ);
```
# QSPICE Command-Line Workflow Guide

## Setup

Open **Command Prompt (CMD)** in Windows 11, navigate to your working directory, and add the QSPICE installation folder to your session `PATH`:

```cmd
cd /d "D:\KSKelvinQspice\CommandLine\"
set "PATH=%PATH%;C:\Program Files\QSPICE\"
```

---

## Basic Workflow Sequence

### 1. Run Simulation via GUI
Execute a schematic (`.qsch`) directly in the QSPICE GUI:
```cmd
QUX -Run "QspiceExample.qsch"
```

### 2. Generate Netlist
Generate a SPICE netlist (`.cir`) from a schematic (`.qsch`):
```cmd
QUX -Netlist "QspiceExample.qsch"
```

### 3. Run Batch Simulation
Run the simulation from a netlist (`.cir`) and generate a binary waveform data file (`.qraw`) using either the 64-bit or 80-bit extended-precision solver:
- **Use `QSPICE64.exe` (64-bit solver):**
  ```cmd
  QSPICE64 -binary "QspiceExample.cir"
  ```
- **Use `QSPICE80.exe` (80-bit extended-precision solver):**
  ```cmd
  QSPICE80 -binary "QspiceExample.cir"
  ```

### 4. Evaluate `.meas` Statements (`QPOST`)
Post-process `.meas` directives using the netlist (`.cir`) and waveform data file (`.qraw`):

- **Save results to an output file (`.out`):**
  ```cmd
  QPOST "QspiceExample.cir" -o "QspiceExample.out"
  ```
- **Print results to the console:**
  ```cmd
  QPOST "QspiceExample.cir"
  ```

### 5. Export Waveform Data
Export trace data (`V(out)` and `I(L1)`) from a `.qraw` file to `.csv`:

- **Write directly to a `.csv` file (`QspiceExample.csv`):**
  ```cmd
  QUX -Export "QspiceExample.qraw" V(out) I(L1) ALL CSV
  ```
- **Stream to standard output (`-stdout`) and redirect to a custom `.csv` file:**
  ```cmd
  QUX -Export "QspiceExample.qraw" V(out) I(L1) ALL CSV -stdout > "QspiceExample_stdout.csv"
  ```
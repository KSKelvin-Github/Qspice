# QSPICE Symbol-to-Netlist Extractor (`qsym2netlist`)

A lightweight MATLAB utility that extracts embedded SPICE `.subckt` or `.model` definitions from QSPICE symbol files (`.qsym`) and saves them as standalone ANSI-encoded `.txt` netlist files.

## Overview

In QSPICE, self-contained symbols embed their SPICE model or subcircuit netlist inside the `«library file: |...»` field of the `.qsym` file. `qsym2netlist.m` parses this field, converts escaped newline delimiters (`\n`) into standard multi-line SPICE syntax, prints the result in the MATLAB Command Window, and exports it to a `.txt` file.

## Repository Contents

* **`qsym2netlist.m`** — Main MATLAB script to select a `.qsym` file, extract its embedded netlist, and export `<symbol_name>.txt`.
* **`ex_model_symbol.qsym`** — Example Zener diode symbol containing an embedded `.model` statement.
* **`ex_subckt_symbol.qsym`** — Example ideal comparator symbol containing an embedded `.SUBCKT` definition.

## Usage

1. Open MATLAB and navigate to the folder containing `qsym2netlist.m`.
2. Run the script in the Command Window:
   ```matlab
   qsym2netlist
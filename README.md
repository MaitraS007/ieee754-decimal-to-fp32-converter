
# IEEE-754 Binary32 Decimal-to-Floating-Point Conversion Engine

A synthesizable Verilog RTL implementation of a hardware engine that converts signed decimal fixed-point inputs into IEEE-754 single-precision (binary32) floating-point representations.

The project explores arithmetic datapath design, iterative normalization, fraction generation, floating-point rounding, RTL verification, and FPGA implementation.

## Project Overview

The input decimal value is represented as:

$$
X = S \times 10^K
$$

Where:
- `S`: Signed 32-bit decimal significand.
- `K`: Signed 8-bit decimal scale.
- Supported scale range: -9 to +9.

The design converts this input into a 32-bit IEEE-754 binary32 result.

## Architecture

The conversion engine consists of six functional stages:

| Block | Module | Description |
|---|---|---|
| A | `decimal_input_capture.v` | Sign extraction, magnitude generation and zero detection |
| B | `decimal_scaling.v` | Decimal scaling and rational numerator/denominator generation |
| C | `decimal_normalise.v` | Iterative binary normalization and exponent computation |
| D | `decimal_fraction_generate.v` | Iterative fraction generation and GRS-bit generation |
| E | `decimal_round.v` | Round to Nearest, Ties to Even (RNE) |
| F | `decimal_pack.v` | IEEE-754 binary32 field packing |

Top-level integration is performed through `decimal_to_fp32.v`.

## Key Microarchitectural Features

- Constant multiplication by 10 using shift-and-add arithmetic.
- Separate width-optimized numerator and denominator scaling datapaths.
- FSM-based iterative binary normalization.
- Registered comparison results and localized register-bank control.
- Iterative remainder-subtraction architecture for binary fraction generation.
- Segmented hierarchical borrow-lookahead arithmetic.
- Guard, Round and Sticky (GRS) generation.
- Round to Nearest, Ties to Even (RNE) precision handling.
- Modular datapath and control architecture.

## Verification

The design was validated using self-checking Verilog/SystemVerilog testbenches.

The top-level regression included 250 directed and randomized test vectors.

Test scenarios included:
- Positive and negative decimal inputs.
- Decimal scale boundary conditions.
- Invalid scale values.
- Signed 32-bit input boundaries.
- Zero input.
- Rounding corner cases.
- Back-to-back transactions.
- Reset during an active conversion.

**Final regression result: 250/250 test vectors passed.**

## FPGA Implementation

**Target device:** Spartan-7 `xc7s50fgga484-1`  
**Development tool:** AMD Xilinx Vivado 2025.2  
**Target clock frequency:** 100 MHz  
**Clock period:** 10 ns

### Post-Route Resource Utilization

| Resource | Used |
|---|---:|
| Slice LUTs | 885 |
| Slice Registers | 657 |
| CARRY4 | 95 |
| DSP blocks | 0 |
| Block RAM | 0 |

### Post-Route Timing Results

| Timing metric | Result |
|---|---:|
| Worst Negative Slack (WNS) | +2.877 ns |
| Total Negative Slack (TNS) | 0 ns |
| Worst Hold Slack (WHS) | +0.068 ns |
| Setup failing endpoints | 0 |
| Hold failing endpoints | 0 |

The final implementation met its internal constrained timing requirements at the target 100 MHz clock frequency.

**Validation note:** The project was evaluated through RTL simulation, synthesis, placement, routing, and timing analysis. Physical FPGA board validation was not performed. Not all external input and output ports had delay constraints, so these results do not represent complete external interface timing sign-off.

## Project Structure

```text
ieee754-decimal-to-fp32-converter/
│
├── README.md
├── LICENSE
│
├── rtl/
│   ├── decimal_input_capture.v
│   ├── decimal_scaling.v
│   ├── decimal_normalise.v
│   ├── decimal_fraction_generate.v
│   ├── decimal_round.v
│   ├── decimal_pack.v
│   └── decimal_to_fp32.v
│
├── testbench/
│   ├── tb_decimal_scaling.sv
│   ├── tb_decimal_normalise.sv
│   ├── tb_decimal_fraction_generate.sv
│   └── tb_decimal_to_fp32.sv
│
├── docs/
│   ├── architecture_diagram.png
│   └── microarchitecture_document.pdf
│
└── results/
    ├── postroute_timing.png
    └── resource_utilization.png
```

*The directory structure above represents the intended repository organization; files will be added as the project is uploaded.*

## Tools and Technologies

- Verilog RTL
- SystemVerilog Testbenches
- AMD Xilinx Vivado 2025.2
- Spartan-7 FPGA
- Digital Arithmetic and Datapath Design
- RTL Simulation and FPGA Timing Analysis
## Architecture Documentation

- [Datapath Architecture Diagram](docs/Decimal-to-FP32%20Conversion%20Pipeline.png)
- [Microarchitecture Design Document (PDF)](docs/IEEE.pdf)
- [Editable Microarchitecture Document (DOCX)](docs/IEEE.docx)

## FPGA Implementation Results

**Target:** Spartan-7 `xc7s50fgga484-1`  
**Tool:** AMD Xilinx Vivado 2025.2  
**Target Frequency:** 100 MHz

### Post-Route Timing Summary

<img src="results/timing_summary.png" width="800">

### Post-Route Resource Utilization

<img src="results/postrouteutilizationsummary.png" width="800">
  

## Future Scope

Potential extensions include:
- Additional floating-point special-case handling.
- Expanded IEEE-754 compliance testing.
- Additional rounding-mode support.
- Further latency and resource optimization.

## Author

**Sagnik Maitra**

Interested in RTL Design, Digital Hardware Architecture, Arithmetic Datapaths, and VLSI Design.

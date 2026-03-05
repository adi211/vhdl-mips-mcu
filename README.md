# 💾 MIPS-Based MCU — System-on-Chip on FPGA
### VHDL Design · FPGA Implementation · Hardware Verification

> **Full SoC implementation** of a MIPS-based Microcontroller — from single-cycle CPU core to a complete system with custom peripherals, interrupt controller, FIR hardware accelerator, and full-duplex UART, deployed on an Altera Cyclone FPGA at **32.09 MHz Fmax**.

**Ben-Gurion University of the Negev** | Advanced CPU Architecture & HW Accelerators Lab  
*Adi Shlomo · Yogev Ankri*

---

## 📋 Table of Contents

- [Overview](#overview)
- [System Architecture](#system-architecture)
- [Peripheral Modules](#peripheral-modules)
- [Verification & Results](#verification--results)
- [Performance](#performance)
- [Project Structure](#project-structure)
- [How to Run](#how-to-run)

---

## Overview

This project extends a single-cycle MIPS CPU core into a **complete embedded SoC**, designed in VHDL and deployed on an Altera Cyclone FPGA (DE-SoC board). The system uses a **Memory-Mapped I/O (MMIO)** scheme to interface the CPU with a suite of custom peripherals via a shared address/data bus.

| Component | Description |
|---|---|
| 🧠 **MIPS Core** | Single-cycle MIPS processor — bus master for all transactions |
| 🗺️ **Address Decoder** | Combinational block generating chip-select signals (DTCM < 0x800, peripherals 0x800–0xFFC) |
| ⏱️ **Basic Timer** | 32-bit up-counter with PWM output compare, prescaler, and interrupt |
| 🔢 **GPIO Unit** | LEDs, 7-segment displays (D-latch output), switches (tri-state input) |
| 📡 **UART** | Full-duplex serial communication, programmable baud rate & parity (bonus feature) |
| 🔢 **FIR Accelerator** | Systolic-array hardware accelerator with input FIFO and clock-domain crossing |
| 🔔 **Interrupt Controller** | Prioritized, maskable interrupt hub (IE/IFG/TYPE registers) |
| 💻 **PC GUI** | Python application for UART-based remote MCU control |

### Key Results

```
┌──────────────────────────────────────────────────────────┐
│  Operating Frequency  : 30 MHz  (Fmax = 32.09 MHz)       │
│  FPGA Target          : Altera Cyclone (DE-SoC)          │
│  MIPS Core Resources  : 1548 ALUTs · 1079 Logic Regs     │
│  Verified on hardware : SignalTap + Oscilloscope          │
│  UART Bonus           : ✅ Full-duplex, PC GUI control    │
└──────────────────────────────────────────────────────────┘
```

---

## System Architecture

### Memory Map

```
  Data Address Space (32-bit)
  ┌──────────────┐ 0x000
  │              │
  │  DTCM        │  Data memory cells
  │  (RAM)       │
  │              │
  ├──────────────┤ 0x7FC ──── 0x800
  │  SFR         │  Special Function Registers
  │  (Peripherals│  distributed among I/O devices
  │   MMIO)      │
  └──────────────┘ 0xFFC
```

### MCU Top-Level Bus Architecture

```
                     Program Memory BUS
         ┌──────────────────────────────────┐
         │            MIPS Core             │
         └──────┬───────────────────────────┘
                │      Data Memory BUS
    ┌───────────┼────────────────────────────────────────┐
    │           │                                        │
  DTCM    Address Decoder ──► CS signals                 │
  (RAM)         │                                        │
         ┌──────┴──────────────────────────────────┐     │
         │  GPIO  │  Timer  │  FIR  │  UART  │ IntC│     │
         └─────────────────────────────────────────┘     │
```

### Interrupt Architecture

The **Interrupt Controller** manages 7 interrupt sources with a prioritized, maskable scheme:

| Bit | Source | Description |
|---|---|---|
| 0 | RXIE | UART Receive |
| 1 | TXIE | UART Transmit |
| 2 | BTIE | Basic Timer overflow |
| 3–5 | KEY1–KEY3 | Push button interrupts |
| 6 | FIRIE | FIR accelerator output ready |

The CPU handshake: peripheral asserts IRQ → controller asserts `INTR` → CPU finishes instruction → asserts `INTA` → controller places ISR vector on `rdata_o` → CPU jumps to ISR.

---

## Peripheral Modules

### ⏱️ Basic Timer
- 32-bit up-counter (`BTCNT`) with selectable clock source: MCLK / MCLK÷2 / MCLK÷4 / MCLK÷8
- Two independent compare channels (`BTCCR0`, `BTCCR1`) with race-condition-safe latch transfer
- PWM output modes: Set/Reset or Reset/Set
- Hardware-verified: 1 kHz @ 50% duty cycle and 8 kHz dynamically reconfigured via UART command

### 🔢 GPIO Unit
- Output ports (LEDs, 7-segment HEX0–HEX5): D-type latches, written via `sw` instruction
- Input port (SW7–0): tri-state buffer, read via `lw` instruction
- MMIO-mapped, activated by chip-select from the Address Decoder

### 📡 UART (Bonus Feature)
- Full-duplex: independent TX/RX shift registers and buffers (`TXBUF`, `RXBUF`)
- Frame: 1 start bit + 8 data bits + optional parity + 1 stop bit
- Programmable: baud rate (9600 / 115200) and parity (odd/even/none) via `UCTL` register
- Interrupt-driven: separate `tx_irq` and `rx_irq` for non-polling operation
- End-to-end verified via PC Python GUI over virtual COM port

### 🔢 FIR Hardware Accelerator
- Systolic array of 8 MAC units with programmable coefficients
- Input FIFO with clock-domain crossing (system clock → FIR clock)
- Fixed-point arithmetic: Q24.0 samples × Q0.8 coefficients → Q24.8 output (24-bit integer extracted)
- Interrupt-driven output notification (`FIRIFG`)
- Verified via ModelSim waveform showing FIFO refill loop and MAC pipeline

### 🔔 Interrupt Controller
Three key registers: **IE** (enable mask), **IFG** (pending flags), **TYPE** (ISR vector offset).  
Global Interrupt Enable (`GIE`) from CPU gates all interrupts; automatically disabled during ISR execution to prevent nesting.

---

## Verification & Results

### Simulation (ModelSim)

| Test | Result |
|---|---|
| FIR Accelerator — FIFO, MAC pipeline, interrupt-driven refill | ✅ Pass |
| Basic Timer — PWM compare-match, `btifg` on overflow | ✅ Pass |
| UART TX/RX — full frame with start/stop/parity bits | ✅ Pass |
| Interrupt Controller — FIR IRQ → INTR → INTA → ISR vector (0x24) | ✅ Pass |

### Hardware Verification (SignalTap Logic Analyzer)

| Test | Evidence |
|---|---|
| GPIO read/write — switches read as `0Ch`, LEDs driven `06h` | ✅ SignalTap capture |
| Timer-driven 7-segment update — all HEX displays showing `19h` via BT_ISR | ✅ SignalTap capture |
| PWM @ 1 kHz, 50% duty cycle | ✅ Oscilloscope (999.68 Hz) |
| PWM dynamically reconfigured to 8 kHz via UART command | ✅ Oscilloscope (7.996 kHz) |
| UART end-to-end: PC GUI → MCU → LED update | ✅ Hardware photo |

---

## Performance

### Timing & Fmax

| Condition | Fmax | Operating Clock |
|---|---|---|
| Slow model (85°C) | **32.09 MHz** | 30 MHz (via PLL) |
| Fast model (0°C) | **32.29 MHz** | 30 MHz (via PLL) |

Critical path: ITCM register → (MIPS core) → Basic Timer register. Worst-case slack = +1.589 ns (no violations).

### Resource Utilization (Altera Cyclone)

| Module | Comb. ALUTs | Dedicated Registers |
|---|---|---|
| **MIPS Core** | 1548 | 1079 |
| FIR Accelerator | 485 | 453 |
| GPIO Unit | 105 | 182 |
| UART | 163 | 158 |
| Interrupt Controller | 47 | 66 |
| Basic Timer | 52 | 32 |
| **MCU Top (total)** | **2873** | **2714** |

---

## Project Structure

```
207339334_211619226/
│
├── DUT/                        # VHDL source files
│   ├── MCU_top.vhd             # Top-level SoC integration
│   ├── MIPS.vhd                # Single-cycle MIPS core
│   ├── IFETCH.VHD              # Instruction fetch stage
│   ├── IDECODE.VHD             # Instruction decode & register file
│   ├── EXECUTE.VHD             # ALU & execution stage
│   ├── CONTROL.VHD             # Main control unit
│   ├── DMEMORY.VHD             # Data memory (DTCM)
│   ├── ITCM.vhd                # Instruction memory
│   ├── Basic_Timer.vhd         # 32-bit timer with PWM
│   ├── GPIO_Unit.vhd           # GPIO (LEDs, switches, 7-seg)
│   ├── UART.vhd                # UART top-level
│   ├── UART_TX.vhd             # UART transmitter
│   ├── UART_RX.vhd             # UART receiver
│   ├── FIR_Accelerator.vhd     # Systolic FIR + FIFO
│   ├── interrupt_controller.vhd# Prioritized interrupt hub
│   ├── clk_synchronizer.vhd    # Clock-domain crossing
│   ├── PLL.vhd                 # PLL (50 MHz → 30 MHz)
│   ├── LCD_Decoder.vhd         # 7-segment decoder
│   ├── aux_package.vhd         # Shared utility functions
│   ├── const_package.vhd       # Global constants
│   └── cond_comilation_package.vhd
│
├── TB/
│   └── MCU_Top_tb.vhd          # Top-level testbench
│
├── SIM/
│   └── wave.do                 # ModelSim waveform script
│
├── CODE/
│   └── UART_CODE/
│       ├── code.asm            # MIPS assembly test program
│       ├── ITCM.hex            # Instruction memory initialization
│       └── DTCM.hex            # Data memory initialization
│
├── PC_side/
│   └── pc_side_updated.py      # Python GUI for UART control
│
├── Quartus/
│   ├── LAB4_ARC.sof            # Compiled FPGA bitstream
│   ├── MIPS_simple_v1.sdc      # Timing constraints
│   └── stp2.stp                # SignalTap configuration
│
└── DOC/
    └── final.pdf               # Full project report
```

---

## How to Run

> **Tools required:** Quartus Prime · ModelSim · Python 3 (for PC GUI)  
> **Target board:** Altera DE-SoC (Cyclone V)

### 1 · RTL Simulation (ModelSim)

```tcl
# Compile all VHDL sources
vcom DUT/aux_package.vhd
vcom DUT/const_package.vhd
vcom DUT/cond_comilation_package.vhd
vcom DUT/clk_synchronizer.vhd
vcom DUT/PLL.vhd
vcom DUT/IFETCH.VHD
vcom DUT/IDECODE.VHD
vcom DUT/EXECUTE.VHD
vcom DUT/CONTROL.VHD
vcom DUT/DMEMORY.VHD
vcom DUT/ITCM.vhd
vcom DUT/GPIO_Unit.vhd
vcom DUT/Basic_Timer.vhd
vcom DUT/UART_RX.vhd
vcom DUT/UART_TX.vhd
vcom DUT/UART.vhd
vcom DUT/FIR_Accelerator.vhd
vcom DUT/interrupt_controller.vhd
vcom DUT/LCD_Decoder.vhd
vcom DUT/MIPS.vhd
vcom DUT/MCU_top.vhd
vcom TB/MCU_Top_tb.vhd

# Simulate
vsim work.MCU_Top_tb
do SIM/wave.do
run -all
```

### 2 · FPGA Programming

```bash
# Program the FPGA using Quartus Programmer
# Load: Quartus/LAB4_ARC.sof → DE-SoC board via JTAG
```

### 3 · UART PC Control (Python GUI)

```bash
pip install pyserial
python PC_side/pc_side_updated.py
```

Connect via COM port at **115200 baud**. Available commands from the GUI:
- `1` — Count Up (LEDs)
- `2` — Count Down (LEDs)
- `3` — Clear LEDs
- `4` — Listen Mode (MCU sends message on KEY1 press)

---

*Ben-Gurion University of the Negev — Advanced CPU Architecture & HW Accelerators Lab*

# 8-bit CISC hexadecimal calculator

EE224 Digital Systems project, Dhairyansh Paliwal (24B1805). Instructor: Prof. Virendra Singh.

A custom 8-bit CISC processor in Verilog-2001 runs a calculator program from ROM. It adds, subtracts and multiplies hexadecimal numbers. Keys arrive by interrupt and results go to a multiplexed 4-digit seven-segment display. Flash, SRAM, keypad and display are all modelled in Verilog, so no hardware is needed.

**Status:** all six testbenches pass in Questa. The design compiles in Quartus Prime 25.1 Lite and runs at up to 97.6 MHz (50 MHz needed).

## Quick start

Extract the zip first. Questa and Quartus can't open files inside it.

### Simulate in Questa

You don't need to create a project. In the Transcript, use your own path with forward slashes:

```tcl
cd C:/path/to/hexcalc/sim
do run_all.do
do wave.do
```

- `run_all.do` runs all six testbenches. Each prints a line ending in `PASS` or `FAIL`. It takes a few minutes.
- `wave.do` runs the complete calculator and opens the waveforms.

To jump to one calculation after `wave.do`:

| Waveform | Command |
|---|---|
| Reset and startup | `wave zoom range 0ns 2500ns` |
| `1A + 26 = 40` | `wave zoom range 5us 80us` |
| `05 - 0A = -5` | `wave zoom range 288us 354us` |
| `12 x 0A = B4` | `wave zoom range 484us 549us` |
| CLR interrupt | `wave zoom range 1167us 1176us` |

### Compile in Quartus

Choose **File > Open Project**, select `quartus/hexcalc.qpf`, then **Processing > Start Compilation**. The project already lists every design file. Don't add the files in `tb/`, which are for simulation only.

The device is Cyclone V 5CSEMA5F31C6. To use another family, change it under **Assignments > Device**. No pins are assigned.

### Change the program

Edit `asm/calc.asm`, then run this from the project folder (needs Python 3):

```
python tools/asm.py asm/calc.asm rtl/flash_rom.v flash_rom
```

### Common problems

| Message | Cause and fix |
|---|---|
| `No design specified` | `vsim -do wave.do` was typed inside Questa. Type `do wave.do` there; the longer form is for Windows Command Prompt. |
| Warning `vopt-10908` | Harmless. The scripts use `+acc` so that every signal is visible. |
| Signal names hidden in the Wave window | `configure wave -namecolwidth 160 -valuecolwidth 70 -signalnamewidth 1` |
| Quartus says the device is not available | That family isn't installed. Choose another under **Assignments > Device**. |

## How the calculator behaves

| Case | Behaviour |
|---|---|
| Operands | two hex digits, 00 to FF; a third digit pushes out the oldest |
| `1A + 26 =` | `40` |
| `FF + 01 =` | `100` (carry is kept) |
| `05 - 0A =` | `-5` (minus sign and magnitude) |
| `FF x FF =` | `FE01` |
| `10 + 5 - 1 =` | chained, left to right: `14` |
| Operator after a result | continues from it if its magnitude fits in 8 bits, otherwise `Err` |
| Negative result needing all 4 digits (`-FE01`) | leftmost decimal point is the minus sign |
| CLR | clears everything, through its own interrupt |

## System

![System schematic](docs/system_schematic.png)

| Address | Device | Use |
|---|---|---|
| `000-3FF` | Flash ROM, 1K x 8 | vectors and program |
| `400-4FF` | SRAM, 256 x 8 | variables from 400 up, stack from 4FF down |
| `800` read | keypad | code of the last key |
| `801`, `802` write | display | magnitude, low and high byte |
| `803` write | display | bit 0 minus, bit 1 `Err` |
| others | none | read as `FF` |

**Why these sizes.** The firmware is 321 bytes, so a 256-byte ROM is too small and 512 bytes leaves little room; 1 KB leaves about two thirds free. The firmware has 9 bytes of variables and uses at most 8 bytes of stack (interrupt 2, saved registers 3, one more saved register 1, nested call 2), so 256 bytes is ample, and it lets X and SP be plain 8-bit registers. Both memories have registered reads. Quartus puts the SRAM in block RAM and builds the small ROM from logic.

**Bus.** `data_bus` is one shared tri-state bus. All its drivers are listed together in `calc_top.v`. Chip selects are one-hot and read and write are never active together, so only one driver can be on. Buses inside the CPU are multiplexers.

## Processor

![Datapath](docs/cpu_datapath.png)

Registers: `A`, `B`, `X` (8 bits; `X` is also the pointer), `SP` (8), `PC` (12), flags `Z N C V`, and the interrupt enable flag `IE`.

### Instruction set

Two-operand instructions are one opcode byte `oooo rr mm` plus 0, 1 or 2 operand bytes. `rr` is the destination: 0 = A, 1 = B, 2 = X.

| `mm` | Mode | Example | Bytes | Clocks |
|---|---|---|---|---|
| 0 | immediate | `ADD A, #0x26` | 2 | 7 |
| 1 | register | `ADD A, B` (source is B for A, and A for B or X) | 1 | 5 |
| 2 | direct | `ADD A, [0x402]` (address high byte first) | 3 | 13 |
| 3 | indirect | `ADD A, [X]` (address = 400 + X) | 1 | 7 |

| Opcode | Instruction | Operation | Flags |
|---|---|---|---|
| `1x` | LD | r = src | Z N |
| `2x` | ST | memory = r; modes 2 and 3 only; 11 and 5 clocks | - |
| `3x` `4x` | ADD, ADC | r + src, r + src + C | Z N C V |
| `5x` `6x` | SUB, SBB | r - src, r - src - C (C is borrow) | Z N C V |
| `7x` | CMP | flags of r - src | Z N C V |
| `8x` `9x` `Ax` | AND, OR, XOR | bitwise | Z N, C=V=0 |
| `Bx` | MUL | B:A = A x src, unsigned; A only; 9 extra clocks | Z N of the 16-bit product, C=V=1 if B is not 0 |
| `C0+4r` ... `C3+4r` | INC, DEC, SHL, SHR | 5 clocks | INC, DEC: Z N. Shifts: Z N, C = bit out, V=0 |
| `D0+4r` `D1+4r` | NOT, NEG | 5 clocks | NOT: Z N, C=V=0. NEG: Z N C V |
| `E0`-`E7` | JMP JZ JNZ JC JNC JN JP JV | 3 bytes, 10 clocks | - |
| `E8` / `0D` | CALL / RET | 13 / 9 clocks | - |
| `01+4r` / `02+4r` | PUSH / POP | 6 / 7 clocks | - |
| `08` `0C` `0E` | EI, DI, RETI | 4, 4, 9 clocks | RETI restores all |
| `00` `04` | NOP, WAI | WAI sleeps until an interrupt request | - |

Any other opcode, including blank ROM (`FF`), stops the CPU and raises `cpu_fault`.

### Control unit

![State machine](docs/control_fsm.png)

A memory read takes two states because the memories have registered outputs. MUL uses a shift-and-add multiplier: one adder, one bit per clock.

### Interrupts

| Source | Vector | Priority |
|---|---|---|
| CLR button | `008` | high |
| Keypad | `004` | low |

`interrupt_ctrl` latches both requests, so neither is lost while the other is served. The CPU checks for them only between instructions. On entry it pushes PC and flags in two bytes, clears IE and jumps to the vector; RETI undoes this. Each key is handled completely in its interrupt routine (535 clocks in a traced addition, about 11 us at 50 MHz), and CLR waits for that routine to finish, so it can't leave a half-cleared calculation.

## Timing (drawn from the simulation)

![Read](docs/timing_read.png)
![Write](docs/timing_write.png)
![Interrupt](docs/timing_interrupt.png)

In the first clock of a memory read, `data_bus` still shows the memory's previous output. The CPU captures data at the end of the second clock.

## Verification

| Testbench | Covers |
|---|---|
| `tb_alu` | 15 functions, every x, y and carry: 1,966,080 cases |
| `tb_multiplier` | all 65,536 products |
| `tb_memory` | decoder at all 4096 addresses, every SRAM byte, ROM |
| `tb_cpu` | program using every instruction and addressing mode, simultaneous interrupts, priority, WAI, illegal opcode, reset |
| `tb_keypad` | all 20 keys with bounce, long hold, glitches, two keys together |
| `tb_calc_top` | real firmware, keys in and LED pins out: 29 named cases and 300 random two-step calculations |

## Quartus results

| Item | Value |
|---|---|
| Logic | 419 ALMs |
| Registers | 307 |
| Pins | 26 |
| Block memory | 2,048 bits (the SRAM) |
| DSP blocks | 0 |
| Maximum clock | 97.6 MHz |
| Hold slack, Fast 1100mV 0C model | 0.132 ns |

## Limitations

- Operands are 8 bits, so a result above `FF` can't be used in a further calculation.
- The second operand can't be entered as a negative number.
- The design is verified by simulation and compilation only, not on a board.

## Files

`rtl/` design, `tb/` testbenches, `asm/` programs, `tools/asm.py` assembler, `quartus/` project, `sim/` Questa scripts, `docs/` figures. `rtl/flash_rom.v` and `tb/isa_test_rom.v` are generated by the assembler.

## Credits

This project started from an earlier version of the calculator. It was redesigned with the help of Claude, an AI assistant by Anthropic, which produced the revised instruction set, datapath, Verilog code, program, testbenches and figures. Dhairyansh Paliwal ran the simulations in Questa, compiled the design in Quartus and reviewed it.

Textbook: S. Brown and Z. Vranesic, *Fundamentals of Digital Logic with Verilog Design*, 3rd edition.

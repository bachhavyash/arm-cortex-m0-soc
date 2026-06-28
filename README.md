# ARM Cortex-M0 Based SoC — Mini Project Report

## 1. Project Overview

Design and simulation of an **ARM Cortex-M0 based SoC** with three peripherals — Timer, 255×32 Single-Port RAM, and GPIO/LED — all connected via an APB (Advanced Peripheral Bus) interconnect.

---

## 2. System Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      SoC TOP (soc_top.v)                    │
│                                                             │
│  ┌──────────────┐       ┌─────────────────────────────┐    │
│  │  Cortex-M0   │       │      APB Interconnect        │    │
│  │  (CPU model) │◄─────►│   (Address Decoder / Mux)   │    │
│  └──────────────┘       └────┬──────────┬──────────┬──┘    │
│         ▲ IRQ               │          │          │         │
│         │            ┌──────┘    ┌─────┘   ┌─────┘         │
│         │       ┌────▼────┐ ┌───▼───┐ ┌───▼────────┐       │
│         └───────┤  Timer  │ │ GPIO  │ │  Memory    │       │
│                 │Peripheral│ │ /LED  │ │Peripheral  │       │
│                 │(0x40000000)│(0x40001000)│(0x40002000)│    │
│                 └─────────┘ └───────┘ └────────────┘       │
└─────────────────────────────────────────────────────────────┘
```

---

## 3. Memory Map

| Base Address   | Peripheral        | Size     |
|---------------|-------------------|----------|
| 0x4000_0000   | Timer Peripheral  | 32 bytes |
| 0x4000_1000   | GPIO/LED          | 16 bytes |
| 0x4000_2000   | Memory (255×32)   | 1020 bytes|

---

## 4. Module Descriptions

### 4.1 `timer_peripheral.v`

**Purpose:** Countdown timer from `0x0F → 0x00`, generates interrupt at `0x00`.

| Register Offset | Name        | Description                          |
|----------------|-------------|--------------------------------------|
| 0x00           | TIMER_LOAD  | Load value (write start count)       |
| 0x04           | TIMER_COUNT | Current count (read-only)            |
| 0x08           | TIMER_CTRL  | Bit[0]=EN, Bit[1]=INT_EN             |
| 0x0C           | TIMER_CLR   | Write any value to clear interrupt   |
| 0x10           | TIMER_INT   | Bit[0] = interrupt flag (read-only)  |

**Operation:**
- When `EN=1`, counter decrements every clock cycle.
- When count hits `0x00`, `int_flag` is set (if `INT_EN=1`).
- Writing to `TIMER_CLR` clears `int_flag`.
- Counter auto-reloads from `TIMER_LOAD` after reaching zero.

### 4.2 `gpio_peripheral.v`

**Purpose:** 8-bit output port driving the LED bus.

| Register Offset | Name      | Description              |
|----------------|-----------|--------------------------|
| 0x00           | GPIO_OUT  | Output value (8-bit)     |
| 0x04           | GPIO_DIR  | Direction (1=output)     |

**Operation:**
- `led_out = gpio_out_reg & gpio_dir_reg`
- Default direction: all outputs (`0xFF`).
- CPU writes `0xFF` to turn all LEDs ON, `0x00` to turn OFF.

### 4.3 `memory_peripheral.v`

**Purpose:** 255 × 32-bit Single-Port RAM.

- Addressed as word-aligned locations: `paddr[9:2]` selects word 0–254.
- Synchronous write; synchronous read.
- Used to demonstrate memory write/clear on interrupt.

### 4.4 `apb_interconnect.v`

**Purpose:** Routes APB master transactions to the correct peripheral based on address.

| Address bits     | Target           |
|-----------------|------------------|
| `[31:16]=0x4000, [15:5]=0x000` | Timer  |
| `[31:16]=0x4000, [15:4]=0x100` | GPIO   |
| `[31:16]=0x4000, [15:10]=0x08` | Memory |

### 4.5 `cortex_m0_model.v`

**Purpose:** Behavioural FSM model of the Cortex-M0 CPU executing firmware.

**Firmware FSM Sequence:**

```
RESET → INIT_LOAD → INIT_CTRL → POLL_INT ──────────────────┐
                                    │ (timer_irq=1)          │
                                    ▼                         │
                               CLR_INT                        │
                                    │                         │
                                    ▼                         │
                               LED_ON (write 0xFF)           │
                                    │                         │
                                    ▼                         │
                               MEM_WRITE55 (write 0x55)      │
                                    │                         │
                                    ▼                         │
                               DELAY (16 cycles)             │
                                    │                         │
                                    ▼                         │
                               LED_OFF (write 0x00)          │
                                    │                         │
                                    ▼                         │
                               MEM_WRITE00 (write 0x00) ─────┘
```

---

## 5. APB Bus Protocol

The APB (AMBA Peripheral Bus) uses a 2-phase handshake:

```
CLK    __|‾|__|‾|__|‾|__
PSEL   ____|‾‾‾|________
PENABLE ________|‾|_____
PWRITE / PADDR / PWDATA stable during both phases
PREADY tied HIGH (zero wait-state for all peripherals)
```

Since `PREADY=1` (zero wait-state), each APB transaction completes in 2 clock cycles (SETUP + ACCESS).

---

## 6. Simulation Results — All 11 Tests PASS

```
=== SoC Reset Released @ t=26 ns ===
[PASS]  1. TIMER_LOAD = 0x0F
[PASS]  2. Timer ENABLE set
[PASS]  3. Timer INT_ENABLE set
[INFO]  Interrupt raised @ t=255 ns, count=f
[PASS]  4. Timer IRQ raised
[PASS]  5. LED = 0xFF on interrupt
[PASS]  6. MEM[0] = 0x55 on IRQ
[PASS]  7. Interrupt cleared (CLR)
[PASS]  8. LED cleared to 0x00
[PASS]  9. MEM[0] cleared to 0x00
[PASS] 10. Second IRQ raised
[PASS] 11. LED=0xFF on 2nd IRQ

=========== TEST SUMMARY ===========
  TOTAL : 11     PASS : 11     FAIL : 0
=====================================
```

---

## 7. File List

| File                   | Description                              |
|-----------------------|------------------------------------------|
| `soc_top.v`           | Top-level integration module             |
| `cortex_m0_model.v`   | CPU FSM (firmware behavioural model)     |
| `apb_interconnect.v`  | APB bus decoder and read-data mux        |
| `timer_peripheral.v`  | Countdown timer + interrupt controller   |
| `gpio_peripheral.v`   | 8-bit GPIO/LED peripheral                |
| `memory_peripheral.v` | 255×32 single-port RAM peripheral        |
| `tb_soc_top.v`        | Self-checking testbench (11 checks)      |

---

## 8. How to Simulate

```bash
# Compile
iverilog -g2012 -o soc_sim \
  soc_top.v cortex_m0_model.v apb_interconnect.v \
  timer_peripheral.v gpio_peripheral.v memory_peripheral.v \
  tb_soc_top.v

# Run simulation
vvp soc_sim

# View waveform (after simulation creates soc_sim.vcd)
gtkwave soc_sim.vcd
```

---

## 9. FPGA Targeting Notes

For actual FPGA implementation (e.g., Xilinx/Vivado):
- Replace `cortex_m0_model.v` with the **ARM Cortex-M0 DesignStart** IP.
- Replace `memory_peripheral.v` instantiation with Xilinx **Block RAM (BRAM)** primitive.
- Connect BRAM also as **Program Memory** for the CPU's instruction fetch port.
- The `soc_top.v` and all peripheral files remain unchanged.

# RV32I RISC-V SoC with UART-FIFO & SPI Master (Verilog)

A complete, synthesizable single-cycle **RV32I RISC-V System-on-Chip (SoC)** integrating a custom CPU core, 64-word Data RAM, a **FIFO-buffered 8N1 UART peripheral**, and a **parameterized SPI Mode 0 Master** behind a memory-mapped I/O (MMIO) bus.

## Memory Map
| Address | Peripheral / Register | Access | Function |
| :--- | :--- | :--- | :--- |
| `0x0000_0000 – 0x0000_00FF` | Data RAM (64 words) | R/W | General-purpose SRAM |
| `0x1000_0000` | `UART_TX` | W | Write byte `[7:0]` into TX FIFO |
| `0x1000_0004` | `UART_STATUS` | R | `{tx_full, tx_empty, rx_full, rx_empty, rx_overflow}` |
| `0x1000_0008` | `SPI_TX` | W | Write byte `[7:0]` & pulse `spi_start` |
| `0x1000_000C` | `SPI_STATUS_RX` | R | `{spi_busy, 23'd0, spi_rx_data[7:0]}` |

## Architecture
- **CPU Core:** Single-cycle RV32I (`rv32i_top`, `rv32i_alu`, `rv32i_regfile`, `rv32i_immgen`, `rv32i_control`)
- **UART Peripheral:** FIFO-buffered 8N1 transceiver (`uart_fifo_top`, `fifo_buffer`, `uart_tx`, `uart_rx`)
- **SPI Peripheral:** Full-duplex Mode 0 master (`spi_master`)
- **SoC Top-Level:** `rtl/rv32i_soc.v` with MMIO address decoding and readback mux
- **Verification:** `tb/tb_rv32i_soc.v` runs RV32I firmware from ROM that exercises RAM `sw`/`lw`, transmits `0x41` (`'A'`) over UART loopback, and transfers `0xA5` over SPI loopback.

## How to Run
    verilator --lint-only -Wall --top-module rv32i_soc rtl/*.v
    iverilog -o rv32i_soc.vvp rtl/*.v tb/tb_rv32i_soc.v
    vvp rv32i_soc.vvp
    gtkwave rv32i_soc.vcd &

## Simulation Waveform
End-to-end RV32I SoC verification showing firmware execution, Data RAM readback (`0x000000A5`), SPI Mode 0 loopback (`0xA5`), and UART 8N1 loopback (`0x41`) with `errors = 0`.

![RV32I SoC GTKWave Waveform](docs/rv32i_soc_waveform.png)

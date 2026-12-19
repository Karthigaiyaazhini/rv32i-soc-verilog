`timescale 1ns/1ps

module tb_rv32i_soc;
    localparam CLKS_PER_BIT = 8;
    localparam FIFO_DEPTH   = 4;
    localparam SPI_CLK_DIV  = 4;

    reg         clk;
    reg         rst_n;
    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;

    wire        uart_line;
    wire        spi_sclk;
    wire        spi_line;
    wire        spi_cs_n;

    reg [31:0] rom [0:15];
    integer    errors = 0;

    assign imem_rdata = rom[imem_addr[5:2]];

    // Loopback UART (tx -> rx) and SPI (mosi -> miso)
    rv32i_soc #(
        .CLKS_PER_BIT (CLKS_PER_BIT),
        .FIFO_DEPTH   (FIFO_DEPTH),
        .SPI_CLK_DIV  (SPI_CLK_DIV)
    ) dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .imem_addr   (imem_addr),
        .imem_rdata  (imem_rdata),
        .uart_rx_in  (uart_line),
        .uart_tx_out (uart_line),
        .spi_sclk    (spi_sclk),
        .spi_mosi    (spi_line),
        .spi_miso    (spi_line),
        .spi_cs_n    (spi_cs_n)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("rv32i_soc.vcd");
        $dumpvars(0, tb_rv32i_soc);

        // RV32I Firmware:
        // 0x00: lui  x1, 0x10000      -> x1 = 0x1000_0000 (MMIO base)
        // 0x04: addi x2, x0, 0x41     -> x2 = 0x41 ('A')
        // 0x08: sw   x2, 0(x1)        -> UART_TX = 0x41
        // 0x0C: addi x3, x0, 0xA5     -> x3 = 0xA5
        // 0x10: sw   x3, 8(x1)        -> SPI_TX  = 0xA5 (starts SPI)
        // 0x14: sw   x3, 0(x0)        -> RAM[0]  = 0xA5
        // 0x18: lw   x4, 0(x0)        -> x4      = 0xA5
        // 0x1C: jal  x0, 0            -> halt loop
        rom[0] = 32'h100000B7; // lui  x1, 0x10000
        rom[1] = 32'h04100113; // addi x2, x0, 0x41
        rom[2] = 32'h0020A023; // sw   x2, 0(x1)
        rom[3] = 32'h0A500193; // addi x3, x0, 0xA5
        rom[4] = 32'h0030A423; // sw   x3, 8(x1)
        rom[5] = 32'h00302023; // sw   x3, 0(x0)
        rom[6] = 32'h00002203; // lw   x4, 0(x0)
        rom[7] = 32'h0000006F; // jal  x0, 0

        rst_n = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;

        // Wait enough cycles for both UART (8*10 cycles) and SPI (4*16 cycles) to finish
        repeat (200) @(posedge clk);

        // Check RAM & CPU register writeback
        if (dut.u_cpu.u_rf.regs[4] !== 32'h000000A5) begin
            $display("FAIL: RAM/LW check x4 = 32'h%08h (expected 0xA5)", dut.u_cpu.u_rf.regs[4]);
            errors = errors + 1;
        end else begin
            $display("PASS: CPU RAM SW/LW check x4 = 0x%02h", dut.u_cpu.u_rf.regs[4][7:0]);
        end

        // Check UART RX FIFO received 'A' (0x41)
        if (dut.u_uart.rx_empty) begin
            $display("FAIL: UART RX FIFO is empty!");
            errors = errors + 1;
        end else if (dut.u_uart.rx_data !== 8'h41) begin
            $display("FAIL: UART RX got 8'h%02h (expected 0x41)", dut.u_uart.rx_data);
            errors = errors + 1;
        end else begin
            $display("PASS: UART loopback RX = 8'h%02h ('A')", dut.u_uart.rx_data);
        end

        // Check SPI Master received 0xA5
        if (dut.u_spi.rx_data !== 8'hA5) begin
            $display("FAIL: SPI RX got 8'h%02h (expected 0xA5)", dut.u_spi.rx_data);
            errors = errors + 1;
        end else begin
            $display("PASS: SPI loopback RX  = 8'h%02h", dut.u_spi.rx_data);
        end

        if (errors == 0)
            $display("\n=== ALL RV32I SoC INTEGRATION TESTS PASSED (0 errors) ===");
        else
            $display("\n=== RV32I SoC TESTS FAILED (%0d errors) ===", errors);
        $finish;
    end
endmodule

module rv32i_soc #(
    parameter CLKS_PER_BIT = 8,
    parameter FIFO_DEPTH   = 4,
    parameter SPI_CLK_DIV  = 4
) (
    input  wire        clk,
    input  wire        rst_n,

    // Instruction memory interface (driven by testbench ROM)
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,

    // UART physical pins
    input  wire        uart_rx_in,
    output wire        uart_tx_out,

    // SPI physical pins
    output wire        spi_sclk,
    output wire        spi_mosi,
    input  wire        spi_miso,
    output wire        spi_cs_n
);
    // RV32I core buses
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire        dmem_we;
    reg  [31:0] dmem_rdata;

    rv32i_top u_cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .pc         (imem_addr),
        .instr      (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_rdata (dmem_rdata)
    );

    // Address decoding
    wire sel_ram        = (dmem_addr[31:8] == 24'h0000_00);
    wire sel_uart_tx    = (dmem_addr == 32'h1000_0000);
    wire sel_uart_stat  = (dmem_addr == 32'h1000_0004);
    wire sel_spi_tx     = (dmem_addr == 32'h1000_0008);
    wire sel_spi_stat   = (dmem_addr == 32'h1000_000C);

    // 64-word Data RAM
    reg [31:0] ram [0:63];
    always @(posedge clk) begin
        if (dmem_we && sel_ram)
            ram[dmem_addr[7:2]] <= dmem_wdata;
    end

    // FIFO-Buffered UART Peripheral
    wire uart_tx_full, uart_tx_empty;
    wire uart_rx_full, uart_rx_empty, uart_rx_overflow;
    wire [7:0] uart_rx_data_unused;

    uart_fifo_top #(
        .CLKS_PER_BIT (CLKS_PER_BIT),
        .FIFO_DEPTH   (FIFO_DEPTH)
    ) u_uart (
        .clk         (clk),
        .rst_n       (rst_n),
        .tx_wr_en    (dmem_we && sel_uart_tx),
        .tx_wr_data  (dmem_wdata[7:0]),
        .tx_full     (uart_tx_full),
        .tx_empty    (uart_tx_empty),
        .rx_rd_en    (1'b0),
        .rx_rd_data  (uart_rx_data_unused),
        .rx_full     (uart_rx_full),
        .rx_empty    (uart_rx_empty),
        .rx_overflow (uart_rx_overflow),
        .rx_in       (uart_rx_in),
        .tx_out      (uart_tx_out)
    );

    // SPI Mode 0 Master Peripheral
    wire [7:0] spi_rx_data;
    wire       spi_busy;
    wire       spi_done_unused;

    spi_master #(
        .CLK_DIV (SPI_CLK_DIV)
    ) u_spi (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (dmem_we && sel_spi_tx),
        .tx_data (dmem_wdata[7:0]),
        .rx_data (spi_rx_data),
        .busy    (spi_busy),
        .done    (spi_done_unused),
        .sclk    (spi_sclk),
        .mosi    (spi_mosi),
        .miso    (spi_miso),
        .cs_n    (spi_cs_n)
    );

    // Read data mux back to CPU
    always @(*) begin
        if (sel_ram)
            dmem_rdata = ram[dmem_addr[7:2]];
        else if (sel_uart_stat)
            dmem_rdata = {27'd0, uart_tx_full, uart_tx_empty, uart_rx_full, uart_rx_empty, uart_rx_overflow};
        else if (sel_spi_stat)
            dmem_rdata = {spi_busy, 23'd0, spi_rx_data};
        else
            dmem_rdata = 32'd0;
    end
endmodule

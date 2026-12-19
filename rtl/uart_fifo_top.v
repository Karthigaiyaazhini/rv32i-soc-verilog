module uart_fifo_top #(
    parameter CLKS_PER_BIT = 87,
    parameter FIFO_DEPTH   = 16
) (
    input  wire       clk,
    input  wire       rst_n,

    // Host TX FIFO write interface
    input  wire       tx_wr_en,
    input  wire [7:0] tx_wr_data,
    output wire       tx_full,
    output wire       tx_empty,

    // Host RX FIFO read interface
    input  wire       rx_rd_en,
    output wire [7:0] rx_rd_data,
    output wire       rx_full,
    output wire       rx_empty,
    output reg        rx_overflow,

    // Serial UART pins
    input  wire       rx_in,
    output wire       tx_out
);
    // Internal TX FIFO signals
    reg        tx_rd_en;
    wire [7:0] tx_fifo_dout;

    // Internal UART TX signals
    reg        tx_start;
    wire       tx_busy;
    wire       tx_done;

    // Internal UART RX signals
    wire [7:0] rx_data;
    wire       rx_valid;

    // Instantiate TX FIFO
    fifo_buffer #(
        .WIDTH (8),
        .DEPTH (FIFO_DEPTH)
    ) u_tx_fifo (
        .clk   (clk),
        .rst_n (rst_n),
        .wr_en (tx_wr_en),
        .rd_en (tx_rd_en),
        .din   (tx_wr_data),
        .dout  (tx_fifo_dout),
        .full  (tx_full),
        .empty (tx_empty)
    );

    // Instantiate UART Transmitter
    uart_tx #(
        .CLKS_PER_BIT (CLKS_PER_BIT)
    ) u_uart_tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .tx_start (tx_start),
        .tx_data  (tx_fifo_dout),
        .tx_out   (tx_out),
        .tx_busy  (tx_busy),
        .tx_done  (tx_done)
    );

    // TX drain FSM: accounts for 1-cycle registered dout latency in fifo_buffer
    localparam [1:0] TX_IDLE   = 2'b00,
                     TX_LAUNCH = 2'b01,
                     TX_WAIT   = 2'b10;

    reg [1:0] tx_fsm;
    always @(posedge clk) begin
        if (!rst_n) begin
            tx_fsm   <= TX_IDLE;
            tx_rd_en <= 1'b0;
            tx_start <= 1'b0;
        end else begin
            tx_rd_en <= 1'b0;
            tx_start <= 1'b0;

            case (tx_fsm)
                TX_IDLE: begin
                    if (!tx_empty && !tx_busy) begin
                        tx_rd_en <= 1'b1;      // Request next byte from TX FIFO
                        tx_fsm   <= TX_LAUNCH;
                    end
                end

                TX_LAUNCH: begin
                    // tx_fifo_dout now holds the popped byte
                    tx_start <= 1'b1;
                    tx_fsm   <= TX_WAIT;
                end

                TX_WAIT: begin
                    // Wait until uart_tx asserts tx_busy, then finishes
                    if (tx_done)
                        tx_fsm <= TX_IDLE;
                end

                default: tx_fsm <= TX_IDLE;
            endcase
        end
    end

    // Instantiate UART Receiver
    uart_rx #(
        .CLKS_PER_BIT (CLKS_PER_BIT)
    ) u_uart_rx (
        .clk      (clk),
        .rst_n    (rst_n),
        .rx_in    (rx_in),
        .rx_data  (rx_data),
        .rx_valid (rx_valid)
    );

    // Instantiate RX FIFO
    fifo_buffer #(
        .WIDTH (8),
        .DEPTH (FIFO_DEPTH)
    ) u_rx_fifo (
        .clk   (clk),
        .rst_n (rst_n),
        .wr_en (rx_valid && !rx_full),
        .rd_en (rx_rd_en),
        .din   (rx_data),
        .dout  (rx_rd_data),
        .full  (rx_full),
        .empty (rx_empty)
    );

    // Sticky overflow flag (clears on reset)
    always @(posedge clk) begin
        if (!rst_n)
            rx_overflow <= 1'b0;
        else if (rx_valid && rx_full)
            rx_overflow <= 1'b1;
    end
endmodule

module spi_master #(
    parameter CLK_DIV = 4  // System clock cycles per half SCLK period (must be >= 1)
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [7:0] tx_data,
    output reg  [7:0] rx_data,
    output reg        busy,
    output reg        done,

    // SPI physical pins
    output reg        sclk,
    output reg        mosi,
    input  wire       miso,
    output reg        cs_n
);
    localparam [1:0] IDLE     = 2'b00,
                     TRANSFER = 2'b01,
                     FINISH   = 2'b10;

    localparam DIV_W = (CLK_DIV > 1) ? $clog2(CLK_DIV) : 1;

    reg [1:0]       state;
    reg [DIV_W-1:0] clk_cnt;
    reg [2:0]       bit_cnt;
    reg [7:0]       tx_shift;
    reg [7:0]       rx_shift;

    always @(posedge clk) begin
        if (!rst_n) begin
            state    <= IDLE;
            clk_cnt  <= {DIV_W{1'b0}};
            bit_cnt  <= 3'd0;
            tx_shift <= 8'd0;
            rx_shift <= 8'd0;
            rx_data  <= 8'd0;
            busy     <= 1'b0;
            done     <= 1'b0;
            sclk     <= 1'b0;
            mosi     <= 1'b0;
            cs_n     <= 1'b1;
        end else begin
            done <= 1'b0;

            case (state)
                IDLE: begin
                    sclk    <= 1'b0;
                    cs_n    <= 1'b1;
                    busy    <= 1'b0;
                    clk_cnt <= {DIV_W{1'b0}};
                    bit_cnt <= 3'd7;

                    if (start) begin
                        tx_shift <= tx_data;
                        mosi     <= tx_data[7]; // Drive MSB before first rising edge
                        cs_n     <= 1'b0;
                        busy     <= 1'b1;
                        state    <= TRANSFER;
                    end
                end

                TRANSFER: begin
                    if (clk_cnt == CLK_DIV[DIV_W-1:0] - 1'b1) begin
                        clk_cnt <= {DIV_W{1'b0}};
                        sclk    <= ~sclk;

                        if (!sclk) begin
                            // Rising edge of SCLK: sample MISO (Mode 0)
                            rx_shift <= {rx_shift[6:0], miso};
                        end else begin
                            // Falling edge of SCLK: shift out next MOSI bit
                            if (bit_cnt == 3'd0) begin
                                state <= FINISH;
                            end else begin
                                bit_cnt  <= bit_cnt - 3'd1;
                                mosi     <= tx_shift[bit_cnt - 3'd1];
                            end
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                FINISH: begin
                    sclk    <= 1'b0;
                    cs_n    <= 1'b1;
                    busy    <= 1'b0;
                    done    <= 1'b1;
                    rx_data <= rx_shift;
                    state   <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule

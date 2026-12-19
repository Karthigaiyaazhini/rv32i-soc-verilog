module fifo_buffer #(parameter WIDTH = 8, DEPTH = 16) (
    input wire clk, rst_n, wr_en, rd_en,
    input wire [WIDTH-1:0] din,
    output reg [WIDTH-1:0] dout,
    output wire full, empty
);
    localparam AW = $clog2(DEPTH);
    reg [WIDTH-1:0] mem [0:DEPTH-1];
    reg [AW:0] wp, rp;

    assign empty = (wp == rp);
    assign full  = (wp[AW] != rp[AW]) && (wp[AW-1:0] == rp[AW-1:0]);

    // Write & Read Clocked Logic
    always @(posedge clk) begin
        if (!rst_n) begin
            wp   <= {(AW+1){1'b0}};
            rp   <= {(AW+1){1'b0}};
            dout <= {WIDTH{1'b0}};
        end else begin
            // Write Operation
            if (wr_en && !full) begin
                mem[wp[AW-1:0]] <= din;
                wp              <= wp + 1'b1;
            end

            // Read Operation
            if (rd_en && !empty) begin
                dout <= mem[rp[AW-1:0]];
                rp   <= rp + 1'b1;
            end
        end
    end
endmodule

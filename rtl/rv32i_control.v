module rv32i_control (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire       funct7_5,
    output reg        reg_write,
    output reg        alu_src,
    output reg        mem_write,
    output reg  [1:0] wb_sel,    // 00: ALU, 01: Mem, 10: PC+4
    output reg        branch,
    output reg        branch_ne,
    output reg        jump,
    output reg  [3:0] alu_ctrl
);
    localparam [3:0] ALU_ADD = 4'b0000,
                     ALU_SUB = 4'b0001,
                     ALU_AND = 4'b0010,
                     ALU_OR  = 4'b0011,
                     ALU_XOR = 4'b0100,
                     ALU_SLL = 4'b0101,
                     ALU_SRL = 4'b0110,
                     ALU_SRA = 4'b0111,
                     ALU_SLT = 4'b1000,
                     ALU_LUI = 4'b1001;

    always @(*) begin
        // Safe defaults
        reg_write = 1'b0;
        alu_src   = 1'b0;
        mem_write = 1'b0;
        wb_sel    = 2'b00;
        branch    = 1'b0;
        branch_ne = 1'b0;
        jump      = 1'b0;
        alu_ctrl  = ALU_ADD;

        case (opcode)
            7'b0110011: begin // R-type
                reg_write = 1'b1;
                case (funct3)
                    3'b000: alu_ctrl = funct7_5 ? ALU_SUB : ALU_ADD;
                    3'b001: alu_ctrl = ALU_SLL;
                    3'b010: alu_ctrl = ALU_SLT;
                    3'b100: alu_ctrl = ALU_XOR;
                    3'b101: alu_ctrl = funct7_5 ? ALU_SRA : ALU_SRL;
                    3'b110: alu_ctrl = ALU_OR;
                    3'b111: alu_ctrl = ALU_AND;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end

            7'b0010011: begin // I-type ALU (ADDI, ANDI, ORI, XORI, SLTI)
                reg_write = 1'b1;
                alu_src   = 1'b1;
                case (funct3)
                    3'b000: alu_ctrl = ALU_ADD;
                    3'b010: alu_ctrl = ALU_SLT;
                    3'b100: alu_ctrl = ALU_XOR;
                    3'b110: alu_ctrl = ALU_OR;
                    3'b111: alu_ctrl = ALU_AND;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end

            7'b0000011: begin // LW
                reg_write = 1'b1;
                alu_src   = 1'b1;
                wb_sel    = 2'b01;
                alu_ctrl  = ALU_ADD;
            end

            7'b0100011: begin // SW
                alu_src   = 1'b1;
                mem_write = 1'b1;
                alu_ctrl  = ALU_ADD;
            end

            7'b1100011: begin // B-type (BEQ, BNE)
                branch    = 1'b1;
                branch_ne = (funct3 == 3'b001);
                alu_ctrl  = ALU_SUB;
            end

            7'b0110111: begin // LUI
                reg_write = 1'b1;
                alu_src   = 1'b1;
                alu_ctrl  = ALU_LUI;
            end

            7'b1101111: begin // JAL
                reg_write = 1'b1;
                wb_sel    = 2'b10;
                jump      = 1'b1;
            end

            default: ;
        endcase
    end
endmodule

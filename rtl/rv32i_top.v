module rv32i_top (
    input  wire        clk,
    input  wire        rst_n,
    output reg  [31:0] pc,
    input  wire [31:0] instr,
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    input  wire [31:0] dmem_rdata
);
    wire [6:0] opcode   = instr[6:0];
    wire [4:0] rd       = instr[11:7];
    wire [2:0] funct3   = instr[14:12];
    wire [4:0] rs1      = instr[19:15];
    wire [4:0] rs2      = instr[24:20];
    wire       funct7_5 = instr[30];

    wire        reg_write, alu_src, mem_write, branch, branch_ne, jump;
    wire [1:0]  wb_sel;
    wire [3:0]  alu_ctrl;

    wire [31:0] rd1, rd2, imm, alu_result, wb_data;
    wire        alu_zero;

    rv32i_control u_ctrl (
        .opcode    (opcode),
        .funct3    (funct3),
        .funct7_5  (funct7_5),
        .reg_write (reg_write),
        .alu_src   (alu_src),
        .mem_write (mem_write),
        .wb_sel    (wb_sel),
        .branch    (branch),
        .branch_ne (branch_ne),
        .jump      (jump),
        .alu_ctrl  (alu_ctrl)
    );

    rv32i_immgen u_immgen (
        .instr (instr),
        .imm   (imm)
    );

    rv32i_regfile u_rf (
        .clk (clk),
        .we  (reg_write),
        .rs1 (rs1),
        .rs2 (rs2),
        .rd  (rd),
        .wd  (wb_data),
        .rd1 (rd1),
        .rd2 (rd2)
    );

    wire [31:0] alu_b = alu_src ? imm : rd2;

    rv32i_alu u_alu (
        .a        (rd1),
        .b        (alu_b),
        .alu_ctrl (alu_ctrl),
        .result   (alu_result),
        .zero     (alu_zero)
    );

    wire [31:0] pc_plus4  = pc + 32'd4;
    wire [31:0] pc_target = pc + imm;
    wire        take_br   = branch && (branch_ne ? !alu_zero : alu_zero);
    wire [31:0] next_pc   = (take_br || jump) ? pc_target : pc_plus4;

    assign wb_data    = (wb_sel == 2'b01) ? dmem_rdata :
                        (wb_sel == 2'b10) ? pc_plus4   : alu_result;

    assign dmem_addr  = alu_result;
    assign dmem_wdata = rd2;
    assign dmem_we    = mem_write;

    always @(posedge clk) begin
        if (!rst_n)
            pc <= 32'd0;
        else
            pc <= next_pc;
    end
endmodule

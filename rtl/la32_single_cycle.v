`include "la32_defs.vh"

// Five-instruction reference core. The external memories must provide
// combinational reads and sample data stores on the rising edge.
module la32_single_cycle #(
    parameter [31:0] RESET_PC = 32'h1c000000
) (
    input         clk,
    input         rst,
    output [31:0] imem_addr,
    input  [31:0] imem_instr,
    output [31:0] dmem_addr,
    input  [31:0] dmem_rdata,
    output        dmem_we,
    output [31:0] dmem_wdata,
    output [3:0]  dmem_wstrb,
    output        retire_valid,
    output [31:0] retire_pc,
    output [31:0] retire_instr,
    output [31:0] retire_next_pc,
    output        retire_gpr_we,
    output [4:0]  retire_rd,
    output [31:0] retire_gpr_data,
    output        retire_store,
    output [31:0] retire_store_addr,
    output [31:0] retire_store_data,
    output [3:0]  retire_store_mask
);
    reg [31:0] pc;

    wire legal;
    wire [4:0] ra, rb, rd;
    wire [31:0] register_a, register_b, imm;
    wire [3:0] alu_op, branch_op;
    wire [3:0] mem_op;
    wire alu_a_pc, alu_b_imm, gpr_we;
    wire [31:0] alu_result, next_pc;

    la32_decoder #(.ISA_LEVEL(5)) decoder (
        .instr(imem_instr),
        .legal(legal),
        .use_a(),
        .use_b(),
        .ra(ra),
        .rb(rb),
        .rd(rd),
        .gpr_we(gpr_we),
        .imm(imm),
        .alu_op(alu_op),
        .alu_a_pc(alu_a_pc),
        .alu_b_imm(alu_b_imm),
        .branch_op(branch_op),
        .mem_op(mem_op), .sys_op(),
        .mdu_en(),
        .mdu_op()
    );

    la32_regfile registers (
        .clk(clk),
        .we(retire_gpr_we),
        .wa(rd),
        .wd(retire_gpr_data),
        .ra(ra),
        .rb(rb),
        .qa(register_a),
        .qb(register_b)
    );

    la32_alu alu (
        .op(alu_op),
        .a(alu_a_pc ? pc : register_a),
        .b(alu_b_imm ? imm : register_b),
        .result(alu_result)
    );

    la32_branch branch_unit (
        .op(branch_op),
        .pc(pc),
        .a(register_a),
        .b(register_b),
        .offset(imm),
        .taken(),
        .target(),
        .next_pc(next_pc),
        .link_value()
    );

    wire address_aligned = (pc[1:0] == 2'b00) &&
                           ((mem_op == `LA32_MEM_NONE) ||
                            (alu_result[1:0] == 2'b00));

    assign imem_addr = pc;
    assign dmem_addr = alu_result;
    assign dmem_we = retire_store;
    assign dmem_wdata = register_b;
    assign dmem_wstrb = retire_store_mask;

    assign retire_valid = !rst && legal && address_aligned;
    assign retire_pc = pc;
    assign retire_instr = imem_instr;
    assign retire_next_pc = next_pc;
    assign retire_gpr_we = retire_valid && gpr_we && (rd != 5'd0);
    assign retire_rd = rd;
    assign retire_gpr_data = (mem_op == `LA32_MEM_LOAD) ? dmem_rdata : alu_result;
    assign retire_store = retire_valid && (mem_op == `LA32_MEM_STORE);
    assign retire_store_addr = dmem_addr;
    assign retire_store_data = dmem_wdata;
    assign retire_store_mask = retire_store ? 4'b1111 : 4'b0000;

    always @(posedge clk) begin
        if (rst)
            pc <= RESET_PC;
        else if (retire_valid)
            pc <= next_pc;
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst && (retire_valid !== 1'b1))
            $fatal(1, "Single-cycle illegal instruction or address: pc=%h instr=%h data_addr=%h",
                   pc, imem_instr, dmem_addr);
    end
`endif
endmodule

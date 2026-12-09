`include "la32_defs.vh"
`include "la32_pipeline.vh"

module la32_id_stage #(
    parameter integer ISA_LEVEL = 56,
    parameter integer FORWARD_EN = 1
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        redirect,
    input  wire        if_pop,
    input  wire [31:0] if_pc,
    input  wire [31:0] if_instr,
    input  wire        ex_allowin,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] ex_prod,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] mem_prod,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] wb_prod,
    input  wire [31:0] gpr_a,
    input  wire [31:0] gpr_b,
    output wire [4:0]  ra,
    output wire [4:0]  rb,
    output wire        id_allowin,
    output wire        id_fire,
    output wire [`LA32_ID_EX_WIDTH-1:0] id_payload,
    output wire        raw_wait,
    output wire        raw_stall,
    output wire        raw_load,
    output wire        raw_mdu
);
    reg        valid;
    reg [31:0] pc;
    reg [31:0] instr;

    wire legal;
    wire use_a, use_b;
    wire [4:0] rd;
    wire gpr_we;
    wire [31:0] imm;
    wire [3:0] alu_op, branch_op;
    wire alu_a_pc, alu_b_imm;
    wire [3:0] mem_op, sys_op;
    wire [3:0] issue_sys = (ISA_LEVEL < 56) ? sys_op :
                          (pc[1:0] != 0) ? `LA32_SYS_ADEF : !legal ? `LA32_SYS_INE : sys_op;
    wire mdu_en;
    wire [2:0] mdu_op;

    wire [31:0] source_a, source_b;
    wire ready_a, ready_b;
    wire load_a, load_b, mdu_a, mdu_b;
    wire ready_go = ready_a && ready_b;

    la32_decoder #(.ISA_LEVEL(ISA_LEVEL)) decoder (
        .instr(instr), .legal(legal), .use_a(use_a), .use_b(use_b),
        .ra(ra), .rb(rb), .rd(rd), .gpr_we(gpr_we), .imm(imm),
        .alu_op(alu_op), .alu_a_pc(alu_a_pc), .alu_b_imm(alu_b_imm),
        .branch_op(branch_op), .mem_op(mem_op), .sys_op(sys_op), .mdu_en(mdu_en), .mdu_op(mdu_op)
    );

    la32_forward #(.FORWARD_EN(FORWARD_EN)) forward_a (
        .reg_index(ra), .use_reg(use_a), .reg_value(gpr_a),
        .ex_prod(ex_prod), .mem_prod(mem_prod), .wb_prod(wb_prod),
        .value(source_a), .ready(ready_a), .wait_load(load_a), .wait_mdu(mdu_a)
    );

    la32_forward #(.FORWARD_EN(FORWARD_EN)) forward_b (
        .reg_index(rb), .use_reg(use_b), .reg_value(gpr_b),
        .ex_prod(ex_prod), .mem_prod(mem_prod), .wb_prod(wb_prod),
        .value(source_b), .ready(ready_b), .wait_load(load_b), .wait_mdu(mdu_b)
    );

    assign id_allowin = !valid || (ready_go && ex_allowin);
    assign id_fire = !rst && !redirect && valid && ready_go && ex_allowin;
    assign id_payload = {pc, instr, source_a, source_b, imm, rd, gpr_we && legal,
                         alu_op, alu_a_pc, alu_b_imm,
                         branch_op, mem_op, mdu_en && legal, mdu_op, issue_sys};

    assign raw_wait = !rst && !redirect && valid && !ready_go;
    assign raw_stall = raw_wait && ex_allowin;
    assign raw_load = raw_stall && (load_a || load_b);
    assign raw_mdu = raw_stall && !raw_load && (mdu_a || mdu_b);

    always @(posedge clk) begin
        if (rst || redirect) begin
            valid <= 1'b0;
        end else if (id_allowin) begin
            valid <= if_pop;
            if (if_pop) begin
                pc <= if_pc;
                instr <= if_instr;
            end
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        // Illegal placeholders from speculative, flushed fetches are harmless.
        if (ISA_LEVEL < 56 && id_fire && (legal !== 1'b1))
            $fatal(1, "Illegal LA32 instruction %08x at PC %08x (ISA_LEVEL=%0d)",
                   instr, pc, ISA_LEVEL);
    end
`endif
endmodule

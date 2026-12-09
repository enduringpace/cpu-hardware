`include "la32_defs.vh"
`include "la32_pipeline.vh"

module la32_ex_stage #(
    parameter integer ISA_LEVEL = 56,
    parameter [31:0] EXCEPTION_PC = 32'h1c000800,
    parameter [31:0] COUNTER_ID = 32'd0
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        id_fire,
    input  wire [`LA32_ID_EX_WIDTH-1:0] id_payload,
    input  wire        mem_allowin,
    output wire        ex_allowin,
    output wire        ex_fire,
    output wire [`LA32_EX_MEM_WIDTH-1:0] ex_payload,
    output wire [`LA32_PRODUCER_WIDTH-1:0] ex_prod,
    output wire        redirect,
    output wire [31:0] target_pc,
    output wire        mdu_stall,
    output wire        mdu_busy,
    output wire        mdu_wait
);
    reg        valid;
    reg [`LA32_ID_EX_WIDTH-1:0] payload;
    reg        mdu_issued;

    wire [31:0] pc, instr, a, b, imm;
    wire [4:0]  rd;
    wire        gpr_we, alu_a_pc, alu_b_imm, mdu_en;
    wire [3:0]  alu_op, branch_op, mem_op, sys_op;
    wire [2:0]  mdu_op;
    assign {pc, instr, a, b, imm, rd, gpr_we, alu_op, alu_a_pc, alu_b_imm,
            branch_op, mem_op, mdu_en, mdu_op, sys_op} = payload;

    wire [31:0] alu_result, link_value, branch_target, branch_next_pc;
    wire        taken;
    wire        is_link = (branch_op == `LA32_BR_BL) || (branch_op == `LA32_BR_JIRL);
    wire        conditional_taken = taken && !is_link && (branch_op != `LA32_BR_B);
    wire        is_load = `LA32_IS_LOAD(mem_op);
    wire        is_sc = mem_op == `LA32_MEM_SC;
    wire        half_access = (mem_op == `LA32_MEM_LDH) || (mem_op == `LA32_MEM_LDHU) ||
                              (mem_op == `LA32_MEM_STH);
    wire        word_access = (mem_op == `LA32_MEM_LOAD) || (mem_op == `LA32_MEM_STORE) ||
                              (mem_op == `LA32_MEM_LL) || is_sc;
    wire        misaligned = (half_access && alu_result[0]) || (word_access && |alu_result[1:0]);
    reg [5:0] exception_code;

    always @* begin
        case (sys_op)
            `LA32_SYS_ADEF: exception_code = `LA32_ECODE_ADEF;
            `LA32_SYS_INE:  exception_code = `LA32_ECODE_INE;
            `LA32_SYS_SYS:  exception_code = `LA32_ECODE_SYS;
            `LA32_SYS_BRK:  exception_code = `LA32_ECODE_BRK;
            default: exception_code = (ISA_LEVEL >= 56 && misaligned) ? `LA32_ECODE_ALE : `LA32_ECODE_NONE;
        endcase
    end

    wire trapping = exception_code != `LA32_ECODE_NONE;
    wire ibar = sys_op == `LA32_SYS_IBAR;
    wire [31:0] next_pc = trapping ? EXCEPTION_PC : branch_next_pc;
    reg [63:0] stable_counter;
    always @(posedge clk) begin
        if (rst)
            stable_counter <= 64'd0;
        else if (ISA_LEVEL >= 56)
            stable_counter <= stable_counter + 64'd1;
    end

    la32_alu alu (
        .op(alu_op), .a(alu_a_pc ? pc : a), .b(alu_b_imm ? imm : b),
        .result(alu_result)
    );

    la32_branch branch (
        .op(branch_op), .pc(pc), .a(a), .b(b), .offset(imm),
        .taken(taken), .target(branch_target), .next_pc(branch_next_pc), .link_value(link_value)
    );

    wire        select_mul = mdu_op <= `LA32_MDU_MULHU;
    wire        mul_req_ready, div_req_ready;
    wire        mul_rsp_valid, div_rsp_valid;
    wire [31:0] mul_result, div_result;
    wire        mul_busy, div_busy;

    wire        req_valid = !rst && valid && mdu_en && !mdu_issued && !trapping;
    wire        req_fire = req_valid && (select_mul ? mul_req_ready : div_req_ready);
    wire        rsp_valid = select_mul ? mul_rsp_valid : div_rsp_valid;
    wire        rsp_ready = !rst && valid && mdu_en && mdu_issued && mem_allowin && !trapping;

    la32_mul_unit multiplier (
        .clk(clk), .rst(rst),
        .req_valid(req_valid && select_mul), .req_ready(mul_req_ready),
        .req_a(a), .req_b(b), .req_op(mdu_op),
        .rsp_valid(mul_rsp_valid), .rsp_ready(rsp_ready && select_mul),
        .rsp_data(mul_result), .busy(mul_busy)
    );

    la32_div_unit divider (
        .clk(clk), .rst(rst),
        .req_valid(req_valid && !select_mul), .req_ready(div_req_ready),
        .req_a(a), .req_b(b), .req_op(mdu_op),
        .rsp_valid(div_rsp_valid), .rsp_ready(rsp_ready && !select_mul),
        .rsp_data(div_result), .busy(div_busy)
    );

    wire        ready_go = trapping || !mdu_en || (mdu_issued && rsp_valid);
    reg [31:0] result;
    always @* begin
        case (sys_op)
            `LA32_SYS_ADEF:   result = pc;
            `LA32_SYS_CNT_LO: result = stable_counter[31:0];
            `LA32_SYS_CNT_HI: result = stable_counter[63:32];
            `LA32_SYS_CNT_ID: result = COUNTER_ID;
            default: result = mdu_en ? (select_mul ? mul_result : div_result) :
                              is_link ? link_value : alu_result;
        endcase
    end

    assign ex_allowin = !valid || (ready_go && mem_allowin);
    assign ex_fire = !rst && valid && ready_go && mem_allowin;
    assign redirect = ex_fire && (trapping || ibar || taken);
    assign target_pc = trapping ? EXCEPTION_PC : ibar ? link_value : branch_target;
    assign ex_payload = {pc, instr, next_pc, result, b, rd, gpr_we && !trapping,
                         trapping ? `LA32_MEM_NONE : mem_op, mdu_en && !trapping,
                         conditional_taken && !trapping, exception_code};
    assign ex_prod = {valid, gpr_we && !trapping, ready_go && !is_load && !is_sc,
                      is_load || is_sc, mdu_en, rd, result};

    assign mdu_stall = !rst && valid && mdu_en && !ready_go;
    assign mdu_busy = mul_busy || div_busy;
    assign mdu_wait = !rst && valid && mdu_en && ready_go && !mem_allowin;

    always @(posedge clk) begin
        if (rst) begin
            valid <= 1'b0;
            mdu_issued <= 1'b0;
        end else if (ex_allowin) begin
            valid <= id_fire;
            mdu_issued <= 1'b0;
            if (id_fire)
                payload <= id_payload;
        end else if (req_fire) begin
            mdu_issued <= 1'b1;
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst && valid && mdu_en && !trapping) begin
            if (ex_fire !== (rsp_valid && rsp_ready))
                $fatal(1, "MDU response and EX transfer must coincide");
        end
    end
`endif
endmodule

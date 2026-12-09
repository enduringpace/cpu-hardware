`include "la32_pipeline.vh"

module la32_core #(
    parameter integer ISA_LEVEL = 56,
    parameter integer FORWARD_EN = 1,
    parameter [31:0] RESET_PC = 32'h1c00_0000,
    parameter [31:0] SIGNATURE_ADDR = 32'h0000_0ffc,
    parameter [31:0] EXCEPTION_PC = RESET_PC + 32'h800,
    parameter [31:0] COUNTER_ID = 32'd0
) (
    input  wire        clk,
    input  wire        rst,

    output wire        i_req_valid,
    input  wire        i_req_ready,
    output wire [31:0] i_req_addr,
    input  wire        i_rsp_valid,
    input  wire [31:0] i_rsp_instr,

    output wire        d_req_valid,
    input  wire        d_req_ready,
    output wire        d_req_we,
    output wire [31:0] d_req_addr,
    output wire [31:0] d_req_wdata,
    output wire [3:0]  d_req_wstrb,
    input  wire        d_rsp_valid,
    output wire        d_rsp_ready,
    input  wire [31:0] d_rsp_rdata,

    output wire        retire_valid,
    output wire [31:0] retire_pc,
    output wire [31:0] retire_instr,
    output wire [31:0] retire_next_pc,
    output wire        retire_gpr_we,
    output wire [4:0]  retire_rd,
    output wire [31:0] retire_gpr_data,
    output wire        retire_store_we,
    output wire [31:0] retire_store_addr,
    output wire [31:0] retire_store_wdata,
    output wire [3:0]  retire_store_wstrb,

    output wire [63:0] perf_cycles,
    output wire [63:0] perf_instret,
    output wire [63:0] perf_redirects,
    output wire [63:0] perf_stall_cycles,
    output wire [63:0] perf_raw_stalls,
    output wire [63:0] perf_raw_load_stalls,
    output wire [63:0] perf_raw_mdu_stalls,
    output wire [63:0] perf_raw_other_stalls,
    output wire [63:0] perf_mdu_busy_cycles,
    output wire [63:0] perf_mdu_wait_cycles,
    output wire [63:0] perf_mem_req_stalls,
    output wire [63:0] perf_mem_rsp_stalls,
    output wire [63:0] perf_if_empty_cycles,
    output wire [63:0] perf_if_full_cycles,
    output wire [63:0] perf_dropped_fetches,
    output wire [63:0] perf_branch_taken,
    output wire        trap_valid,
    output wire [5:0]  trap_ecode,
    output wire [31:0] exception_era,
    output wire [5:0]  exception_ecode,
    output wire [31:0] exception_badv
);
    wire        redirect;
    wire [31:0] target_pc;
    wire        id_allowin, ex_allowin, mem_allowin;
    wire        if_pop, id_fire, ex_fire, mem_fire;

    wire [31:0] if_pc, if_instr;
    wire [4:0]  ra, rb;
    wire [31:0] gpr_a, gpr_b;
    wire [`LA32_ID_EX_WIDTH-1:0] id_payload;
    wire [`LA32_EX_MEM_WIDTH-1:0] ex_payload;
    wire [`LA32_MEM_WB_WIDTH-1:0] mem_payload;
    wire [`LA32_PRODUCER_WIDTH-1:0] ex_prod, mem_prod, wb_prod;

    wire if_empty_wait, if_full_wait;
    wire [2:0] dropped_fetches;
    wire raw_wait, raw_stall, raw_load, raw_mdu;
    wire mdu_stall, mdu_busy, mdu_wait;
    wire mem_stall, mem_req_stall, mem_rsp_stall;
    wire retire_branch_taken;

    la32_if_stage #(.RESET_PC(RESET_PC)) fetch (
        .clk(clk), .rst(rst), .redirect(redirect), .target_pc(target_pc),
        .id_allowin(id_allowin), .if_pop(if_pop), .if_pc(if_pc), .if_instr(if_instr),
        .if_empty_wait(if_empty_wait), .if_full_wait(if_full_wait),
        .dropped_fetches(dropped_fetches),
        .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid), .i_rsp_instr(i_rsp_instr)
    );

    la32_regfile gpr (
        .clk(clk), .we(retire_gpr_we), .wa(retire_rd), .wd(retire_gpr_data),
        .ra(ra), .rb(rb), .qa(gpr_a), .qb(gpr_b)
    );

    la32_id_stage #(.ISA_LEVEL(ISA_LEVEL), .FORWARD_EN(FORWARD_EN)) decode (
        .clk(clk), .rst(rst), .redirect(redirect),
        .if_pop(if_pop), .if_pc(if_pc), .if_instr(if_instr), .ex_allowin(ex_allowin),
        .ex_prod(ex_prod), .mem_prod(mem_prod), .wb_prod(wb_prod),
        .gpr_a(gpr_a), .gpr_b(gpr_b), .ra(ra), .rb(rb), .id_allowin(id_allowin),
        .id_fire(id_fire), .id_payload(id_payload), .raw_wait(raw_wait),
        .raw_stall(raw_stall), .raw_load(raw_load), .raw_mdu(raw_mdu)
    );

    la32_ex_stage #(.ISA_LEVEL(ISA_LEVEL), .EXCEPTION_PC(EXCEPTION_PC), .COUNTER_ID(COUNTER_ID)) execute (
        .clk(clk), .rst(rst), .id_fire(id_fire), .id_payload(id_payload),
        .mem_allowin(mem_allowin), .ex_allowin(ex_allowin), .ex_fire(ex_fire),
        .ex_payload(ex_payload), .ex_prod(ex_prod), .redirect(redirect),
        .target_pc(target_pc), .mdu_stall(mdu_stall), .mdu_busy(mdu_busy),
        .mdu_wait(mdu_wait)
    );

    la32_mem_stage #(.ISA_LEVEL(ISA_LEVEL)) memory (
        .clk(clk), .rst(rst), .ex_fire(ex_fire), .ex_payload(ex_payload),
        .mem_allowin(mem_allowin), .mem_fire(mem_fire), .mem_payload(mem_payload),
        .mem_prod(mem_prod),
        .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_we(d_req_we),
        .d_req_addr(d_req_addr), .d_req_wdata(d_req_wdata), .d_req_wstrb(d_req_wstrb),
        .d_rsp_valid(d_rsp_valid), .d_rsp_ready(d_rsp_ready), .d_rsp_rdata(d_rsp_rdata),
        .mem_stall(mem_stall), .req_stall(mem_req_stall), .rsp_stall(mem_rsp_stall)
    );

    la32_wb_stage writeback (
        .clk(clk), .rst(rst), .mem_fire(mem_fire), .mem_payload(mem_payload),
        .wb_prod(wb_prod),
        .retire_valid(retire_valid), .retire_pc(retire_pc), .retire_instr(retire_instr),
        .retire_next_pc(retire_next_pc), .retire_gpr_we(retire_gpr_we),
        .retire_rd(retire_rd), .retire_gpr_data(retire_gpr_data),
        .retire_store_we(retire_store_we), .retire_store_addr(retire_store_addr),
        .retire_store_wdata(retire_store_wdata), .retire_store_wstrb(retire_store_wstrb),
        .retire_branch_taken(retire_branch_taken), .trap_valid(trap_valid), .trap_ecode(trap_ecode),
        .exception_era(exception_era), .exception_ecode(exception_ecode), .exception_badv(exception_badv)
    );

    la32_perf_counters perf (
        .clk(clk), .rst(rst),
        .stop(retire_store_we && (&retire_store_wstrb) && retire_store_addr == SIGNATURE_ADDR),
        .retire_valid(retire_valid), .redirect(redirect),
        .stall_cycle(mem_stall || mdu_stall || raw_wait || if_empty_wait || if_full_wait),
        .raw_stall(raw_stall), .raw_load(raw_load), .raw_mdu(raw_mdu),
        .mdu_busy(mdu_busy), .mdu_wait(mdu_wait), .mem_req_stall(mem_req_stall),
        .mem_rsp_stall(mem_rsp_stall), .if_empty_wait(if_empty_wait),
        .if_full_wait(if_full_wait), .dropped_fetches(dropped_fetches),
        .retire_branch_taken(retire_branch_taken),
        .perf_cycles(perf_cycles),
        .perf_instret(perf_instret),
        .perf_redirects(perf_redirects),
        .perf_stall_cycles(perf_stall_cycles),
        .perf_raw_stalls(perf_raw_stalls),
        .perf_raw_load_stalls(perf_raw_load_stalls),
        .perf_raw_mdu_stalls(perf_raw_mdu_stalls),
        .perf_raw_other_stalls(perf_raw_other_stalls),
        .perf_mdu_busy_cycles(perf_mdu_busy_cycles),
        .perf_mdu_wait_cycles(perf_mdu_wait_cycles),
        .perf_mem_req_stalls(perf_mem_req_stalls),
        .perf_mem_rsp_stalls(perf_mem_rsp_stalls),
        .perf_if_empty_cycles(perf_if_empty_cycles),
        .perf_if_full_cycles(perf_if_full_cycles),
        .perf_dropped_fetches(perf_dropped_fetches),
        .perf_branch_taken(perf_branch_taken)
    );
endmodule

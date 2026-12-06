module la32_soc #(
    parameter integer ISA_LEVEL = 40,
    parameter integer FORWARD_EN = 1,
    parameter [31:0] RESET_PC = 32'h1c000000,
    parameter [31:0] IMEM_BASE_ADDR = RESET_PC,
    parameter integer IMEM_WORDS = 1024,
    parameter IMEM_INIT_FILE = "",
    parameter [31:0] DMEM_BASE_ADDR = 32'h00000000,
    parameter integer DMEM_WORDS = 1024,
    parameter DMEM_INIT_FILE = "",
    parameter [31:0] SIGNATURE_ADDR = 32'h00000ffc
) (
    input  wire        clk,
    input  wire        rst,
    output reg         signature_valid,
    output reg  [31:0] signature_value,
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
    output wire [63:0] perf_branch_taken
);
    wire i_req_valid;
    wire i_req_ready;
    wire [31:0] i_req_addr;
    wire i_rsp_valid;
    wire [31:0] i_rsp_instr;

    wire d_req_valid;
    wire d_req_ready;
    wire d_req_we;
    wire [31:0] d_req_addr;
    wire [31:0] d_req_wdata;
    wire [3:0] d_req_wstrb;
    wire d_rsp_valid;
    wire d_rsp_ready;
    wire [31:0] d_rsp_rdata;

    la32_core #(
        .ISA_LEVEL(ISA_LEVEL),
        .FORWARD_EN(FORWARD_EN),
        .RESET_PC(RESET_PC),
        .SIGNATURE_ADDR(SIGNATURE_ADDR)
    ) core (
        .clk(clk),
        .rst(rst),
        .i_req_valid(i_req_valid),
        .i_req_ready(i_req_ready),
        .i_req_addr(i_req_addr),
        .i_rsp_valid(i_rsp_valid),
        .i_rsp_instr(i_rsp_instr),
        .d_req_valid(d_req_valid),
        .d_req_ready(d_req_ready),
        .d_req_we(d_req_we),
        .d_req_addr(d_req_addr),
        .d_req_wdata(d_req_wdata),
        .d_req_wstrb(d_req_wstrb),
        .d_rsp_valid(d_rsp_valid),
        .d_rsp_ready(d_rsp_ready),
        .d_rsp_rdata(d_rsp_rdata),
        .retire_valid(retire_valid),
        .retire_pc(retire_pc),
        .retire_instr(retire_instr),
        .retire_next_pc(retire_next_pc),
        .retire_gpr_we(retire_gpr_we),
        .retire_rd(retire_rd),
        .retire_gpr_data(retire_gpr_data),
        .retire_store_we(retire_store_we),
        .retire_store_addr(retire_store_addr),
        .retire_store_wdata(retire_store_wdata),
        .retire_store_wstrb(retire_store_wstrb),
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

    la32_imem #(
        .BASE_ADDR(IMEM_BASE_ADDR),
        .WORDS(IMEM_WORDS),
        .INIT_FILE(IMEM_INIT_FILE)
    ) imem (
        .clk(clk),
        .rst(rst),
        .req_valid(i_req_valid),
        .req_ready(i_req_ready),
        .req_addr(i_req_addr),
        .rsp_valid(i_rsp_valid),
        .rsp_instr(i_rsp_instr)
    );

    la32_dmem #(
        .BASE_ADDR(DMEM_BASE_ADDR),
        .WORDS(DMEM_WORDS),
        .INIT_FILE(DMEM_INIT_FILE)
    ) dmem (
        .clk(clk),
        .rst(rst),
        .req_valid(d_req_valid),
        .req_ready(d_req_ready),
        .req_we(d_req_we),
        .req_addr(d_req_addr),
        .req_wdata(d_req_wdata),
        .req_wstrb(d_req_wstrb),
        .rsp_valid(d_rsp_valid),
        .rsp_ready(d_rsp_ready),
        .rsp_rdata(d_rsp_rdata)
    );

    // Keep the first retired signature stable even if the CPU continues.
    always @(posedge clk) begin
        if (rst) begin
            signature_valid <= 1'b0;
            signature_value <= 32'b0;
        end else if (!signature_valid && retire_valid && retire_store_we &&
                     (retire_store_addr == SIGNATURE_ADDR)) begin
            signature_valid <= 1'b1;
            signature_value <= retire_store_wdata;
        end
    end
endmodule

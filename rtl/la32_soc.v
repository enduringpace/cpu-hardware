module la32_soc #(
    parameter integer ISA_LEVEL = 56,
    parameter integer FORWARD_EN = 1,
    parameter [31:0] RESET_PC = 32'h1c000000,
    parameter [31:0] IMEM_BASE_ADDR = RESET_PC,
    parameter integer IMEM_WORDS = 1024,
    parameter IMEM_INIT_FILE = "",
    parameter [31:0] DMEM_BASE_ADDR = 32'h00000000,
    parameter integer DMEM_WORDS = 1024,
    parameter DMEM_INIT_FILE = "",
    parameter [31:0] SIGNATURE_ADDR = 32'h00000ffc,
    parameter [31:0] EXCEPTION_PC = RESET_PC + 32'h800,
    parameter [31:0] COUNTER_ID = 32'd0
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
    output wire [63:0] perf_branch_taken,
    output wire        trap_valid,
    output wire [5:0]  trap_ecode,
    output wire [31:0] exception_era,
    output wire [5:0]  exception_ecode,
    output wire [31:0] exception_badv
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

    wire [31:0] code_offset = d_req_addr - IMEM_BASE_ADDR;
    wire code_access = (ISA_LEVEL >= 56) && (d_req_addr >= IMEM_BASE_ADDR) &&
                       (code_offset[31:2] < IMEM_WORDS);
    wire code_ready, code_rsp_valid, data_ready, data_rsp_valid;
    wire [31:0] code_rdata, data_rdata;

    assign d_req_ready = code_access ? code_ready : data_ready;
    assign d_rsp_valid = code_rsp_valid || data_rsp_valid;
    assign d_rsp_rdata = code_rsp_valid ? code_rdata : data_rdata;

    la32_core #(
        .ISA_LEVEL(ISA_LEVEL),
        .FORWARD_EN(FORWARD_EN),
        .RESET_PC(RESET_PC),
        .SIGNATURE_ADDR(SIGNATURE_ADDR), .EXCEPTION_PC(EXCEPTION_PC), .COUNTER_ID(COUNTER_ID)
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
        .perf_branch_taken(perf_branch_taken), .trap_valid(trap_valid), .trap_ecode(trap_ecode),
        .exception_era(exception_era), .exception_ecode(exception_ecode), .exception_badv(exception_badv)
    );

    generate
        if (ISA_LEVEL >= 56) begin : gen_executable_ram
            // Both ports see the same array. IBAR discards any older prefetched words.
            la32_dmem #(.BASE_ADDR(IMEM_BASE_ADDR), .WORDS(IMEM_WORDS),
                        .INIT_FILE(IMEM_INIT_FILE), .FETCH_PORT(1)) imem (
                .clk(clk), .rst(rst), .req_valid(d_req_valid && code_access),
                .req_ready(code_ready), .req_we(d_req_we), .req_addr(d_req_addr),
                .req_wdata(d_req_wdata), .req_wstrb(d_req_wstrb), .rsp_valid(code_rsp_valid),
                .rsp_ready(d_rsp_ready), .rsp_rdata(code_rdata),
                .fetch_valid(i_req_valid), .fetch_addr(i_req_addr), .fetch_ready(i_req_ready),
                .fetch_rsp_valid(i_rsp_valid), .fetch_instr(i_rsp_instr)
            );
        end else begin : gen_instruction_rom
            assign code_ready = 1'b0;
            assign code_rsp_valid = 1'b0;
            assign code_rdata = 32'd0;
            la32_imem #(.BASE_ADDR(IMEM_BASE_ADDR), .WORDS(IMEM_WORDS), .INIT_FILE(IMEM_INIT_FILE)) imem (
                .clk(clk), .rst(rst), .req_valid(i_req_valid), .req_ready(i_req_ready),
                .req_addr(i_req_addr), .rsp_valid(i_rsp_valid), .rsp_instr(i_rsp_instr)
            );
        end
    endgenerate

    la32_dmem #(
        .BASE_ADDR(DMEM_BASE_ADDR),
        .WORDS(DMEM_WORDS),
        .INIT_FILE(DMEM_INIT_FILE)
    ) dmem (
        .clk(clk),
        .rst(rst),
        .req_valid(d_req_valid && !code_access),
        .req_ready(data_ready),
        .req_we(d_req_we),
        .req_addr(d_req_addr),
        .req_wdata(d_req_wdata),
        .req_wstrb(d_req_wstrb),
        .rsp_valid(data_rsp_valid),
        .rsp_ready(d_rsp_ready),
        .rsp_rdata(data_rdata),
        .fetch_valid(1'b0), .fetch_addr(32'd0), .fetch_ready(), .fetch_rsp_valid(), .fetch_instr()
    );

    // Keep the first retired signature stable even if the CPU continues.
    always @(posedge clk) begin
        if (rst) begin
            signature_valid <= 1'b0;
            signature_value <= 32'b0;
        end else if (!signature_valid && retire_valid && retire_store_we && (&retire_store_wstrb) &&
                     (retire_store_addr == SIGNATURE_ADDR)) begin
            signature_valid <= 1'b1;
            signature_value <= retire_store_wdata;
        end
    end

    // synthesis translate_off
    initial begin
        if (ISA_LEVEL >= 56 &&
            ({1'b0, IMEM_BASE_ADDR} < ({1'b0, DMEM_BASE_ADDR} + 33'd4 * DMEM_WORDS)) &&
            ({1'b0, DMEM_BASE_ADDR} < ({1'b0, IMEM_BASE_ADDR} + 33'd4 * IMEM_WORDS)))
            $fatal(1, "Executable RAM and data RAM windows must be disjoint");
    end
    // synthesis translate_on
endmodule

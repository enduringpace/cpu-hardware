module la32_perf_counters (
    input  wire        clk,
    input  wire        rst,
    input  wire        stop,
    input  wire        retire_valid,
    input  wire        redirect,
    input  wire        stall_cycle,
    input  wire        raw_stall,
    input  wire        raw_load,
    input  wire        raw_mdu,
    input  wire        mdu_busy,
    input  wire        mdu_wait,
    input  wire        mem_req_stall,
    input  wire        mem_rsp_stall,
    input  wire        if_empty_wait,
    input  wire        if_full_wait,
    input  wire [2:0]  dropped_fetches,
    input  wire        retire_branch_taken,
    output reg  [63:0] perf_cycles,
    output reg  [63:0] perf_instret,
    output reg  [63:0] perf_redirects,
    output reg  [63:0] perf_stall_cycles,
    output reg  [63:0] perf_raw_stalls,
    output reg  [63:0] perf_raw_load_stalls,
    output reg  [63:0] perf_raw_mdu_stalls,
    output reg  [63:0] perf_raw_other_stalls,
    output reg  [63:0] perf_mdu_busy_cycles,
    output reg  [63:0] perf_mdu_wait_cycles,
    output reg  [63:0] perf_mem_req_stalls,
    output reg  [63:0] perf_mem_rsp_stalls,
    output reg  [63:0] perf_if_empty_cycles,
    output reg  [63:0] perf_if_full_cycles,
    output reg  [63:0] perf_dropped_fetches,
    output reg  [63:0] perf_branch_taken
);
    reg counting;

    always @(posedge clk) begin
        if (rst) begin
            counting <= 1'b1;
            perf_cycles <= 64'd0;
            perf_instret <= 64'd0;
            perf_redirects <= 64'd0;
            perf_stall_cycles <= 64'd0;
            perf_raw_stalls <= 64'd0;
            perf_raw_load_stalls <= 64'd0;
            perf_raw_mdu_stalls <= 64'd0;
            perf_raw_other_stalls <= 64'd0;
            perf_mdu_busy_cycles <= 64'd0;
            perf_mdu_wait_cycles <= 64'd0;
            perf_mem_req_stalls <= 64'd0;
            perf_mem_rsp_stalls <= 64'd0;
            perf_if_empty_cycles <= 64'd0;
            perf_if_full_cycles <= 64'd0;
            perf_dropped_fetches <= 64'd0;
            perf_branch_taken <= 64'd0;
        end else if (counting) begin
            // Include the signature's own retirement edge in the window.
            if (stop)
                counting <= 1'b0;
            perf_cycles <= perf_cycles + 64'd1;
            if (retire_valid)
                perf_instret <= perf_instret + 64'd1;
            if (redirect)
                perf_redirects <= perf_redirects + 64'd1;
            if (stall_cycle)
                perf_stall_cycles <= perf_stall_cycles + 64'd1;
            if (raw_stall)
                perf_raw_stalls <= perf_raw_stalls + 64'd1;
            if (raw_load)
                perf_raw_load_stalls <= perf_raw_load_stalls + 64'd1;
            if (raw_mdu)
                perf_raw_mdu_stalls <= perf_raw_mdu_stalls + 64'd1;
            if (raw_stall && !raw_load && !raw_mdu)
                perf_raw_other_stalls <= perf_raw_other_stalls + 64'd1;
            if (mdu_busy)
                perf_mdu_busy_cycles <= perf_mdu_busy_cycles + 64'd1;
            if (mdu_wait)
                perf_mdu_wait_cycles <= perf_mdu_wait_cycles + 64'd1;
            if (mem_req_stall)
                perf_mem_req_stalls <= perf_mem_req_stalls + 64'd1;
            if (mem_rsp_stall)
                perf_mem_rsp_stalls <= perf_mem_rsp_stalls + 64'd1;
            if (if_empty_wait)
                perf_if_empty_cycles <= perf_if_empty_cycles + 64'd1;
            if (if_full_wait)
                perf_if_full_cycles <= perf_if_full_cycles + 64'd1;
            if (dropped_fetches != 0)
                perf_dropped_fetches <= perf_dropped_fetches + {61'd0, dropped_fetches};
            if (retire_branch_taken)
                perf_branch_taken <= perf_branch_taken + 64'd1;
        end
    end
endmodule

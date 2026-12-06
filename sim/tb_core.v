`timescale 1ns/1ps

module tb_core #(
    parameter ISA_LEVEL = 40,
    parameter FORWARD_EN = 1,
    parameter SINGLE_CYCLE = 0
);
    localparam [31:0] IMEM_BASE = 32'h1c000000;
    localparam [31:0] SIGNATURE_ADDR = 32'h00000ffc;
    localparam [31:0] LONG_READ_ADDR = 32'h00000080;
    localparam WORDS = 1024;

    reg clk = 0;
    reg rst = 1;
    reg [31:0] imem [0:WORDS-1];
    reg [31:0] dmem [0:WORDS-1];
    always #5 clk = ~clk;

    wire retire_valid;
    wire [31:0] retire_pc, retire_instr, retire_next_pc;
    wire retire_gpr_we;
    wire [4:0] retire_rd;
    wire [31:0] retire_gpr_data;
    wire retire_store_we;
    wire [31:0] retire_store_addr, retire_store_wdata;
    wire [3:0] retire_store_wstrb;

    wire physical_store;
    wire [31:0] d_addr, d_wdata;
    wire [3:0] d_wstrb;
    wire [63:0] perf_cycles, perf_instret, perf_redirects, perf_stall_cycles;
    wire [63:0] perf_raw_stalls, perf_raw_load_stalls, perf_raw_mdu_stalls, perf_raw_other_stalls;
    wire [63:0] perf_mdu_busy_cycles, perf_mdu_wait_cycles, perf_mem_req_stalls;
    wire [63:0] perf_mem_rsp_stalls, perf_if_empty_cycles, perf_if_full_cycles;
    wire [63:0] perf_dropped_fetches, perf_branch_taken;

    integer delay_mode, expected_retired, expected_signature, seed;
    integer cycle = 0;
    integer retired = 0;
    integer signature_retired = 0;
    integer store_count = 0;
    integer trace_file, store_file, n;
    reg done = 0;
    reg [31:0] e_pc, e_instr, e_next_pc, e_we, e_rd, e_data;
    reg [31:0] e_store, e_addr, e_wdata, e_wstrb;
    reg [31:0] s_addr, s_data, s_mask;

    function [31:0] fetch;
        input [31:0] address;
        begin
            if (address < IMEM_BASE || address >= IMEM_BASE + WORDS * 4 || address[1:0] != 0)
                fetch = 32'h02800000; // Harmless speculative fill (addi.w r0,r0,0).
            else
                fetch = imem[(address - IMEM_BASE) >> 2];
        end
    endfunction

    initial begin
        if (!$value$plusargs("RETIRED=%d", expected_retired) ||
            !$value$plusargs("SIGNATURE=%d", expected_signature))
            $fatal(1, "set RETIRED and SIGNATURE test plusargs using tests/run_sim.py");
        if (!$value$plusargs("DELAY_MODE=%d", delay_mode))
            delay_mode = 0;
        if (!$value$plusargs("SEED=%d", seed) || seed == 0)
            seed = 1;
        $readmemh("imem.hex", imem);
        $readmemh("dmem.hex", dmem);
        trace_file = $fopen("retire.txt", "r");
        store_file = $fopen("stores.txt", "r");
        if (!trace_file || !store_file)
            $fatal(1, "missing reference trace files");
        repeat (4) @(negedge clk);
        rst = 0;
    end

    generate
        if (SINGLE_CYCLE) begin : gen_single
            wire [31:0] i_addr;
            wire [31:0] i_data = fetch(i_addr);
            wire [31:0] d_rdata = d_addr < WORDS * 4 ? dmem[d_addr >> 2] : 32'b0;
            la32_single_cycle #(.RESET_PC(IMEM_BASE)) dut (
                .clk(clk), .rst(rst),
                .imem_addr(i_addr), .imem_instr(i_data),
                .dmem_addr(d_addr), .dmem_rdata(d_rdata), .dmem_we(physical_store),
                .dmem_wdata(d_wdata), .dmem_wstrb(d_wstrb),
                .retire_valid(retire_valid), .retire_pc(retire_pc),
                .retire_instr(retire_instr), .retire_next_pc(retire_next_pc),
                .retire_gpr_we(retire_gpr_we), .retire_rd(retire_rd),
                .retire_gpr_data(retire_gpr_data), .retire_store(retire_store_we),
                .retire_store_addr(retire_store_addr), .retire_store_data(retire_store_wdata),
                .retire_store_mask(retire_store_wstrb)
            );
        end else begin : gen_pipeline
            wire i_req_valid, i_req_ready;
            wire [31:0] i_req_addr;
            reg i_rsp_valid = 0;
            reg [31:0] i_rsp_instr = 0;

            wire d_req_valid, d_req_ready, d_req_we, d_rsp_ready;
            reg d_rsp_valid = 0;
            reg [31:0] d_rsp_rdata = 0;
            reg [31:0] lfsr = 1;
            reg d_pending = 0;
            reg [31:0] pending_data = 0;
            integer remaining = 0;
            reg req_stalled = 0;
            reg [68:0] stalled_payload = 0;
            wire [68:0] req_payload = {d_req_we, d_addr, d_wdata, d_wstrb};

            assign i_req_ready = !rst && (delay_mode != 1 || lfsr[3:2] != 0);
            assign d_req_ready = !rst && !d_pending && !d_rsp_valid &&
                                 (delay_mode == 0 || lfsr[1:0] != 0);
            assign physical_store = d_req_valid && d_req_ready && d_req_we;

            la32_core #(
                .ISA_LEVEL(ISA_LEVEL), .FORWARD_EN(FORWARD_EN),
                .RESET_PC(IMEM_BASE), .SIGNATURE_ADDR(SIGNATURE_ADDR)
            ) dut (
                .clk(clk), .rst(rst),
                .i_req_valid(i_req_valid), .i_req_ready(i_req_ready), .i_req_addr(i_req_addr),
                .i_rsp_valid(i_rsp_valid), .i_rsp_instr(i_rsp_instr),
                .d_req_valid(d_req_valid), .d_req_ready(d_req_ready), .d_req_we(d_req_we),
                .d_req_addr(d_addr), .d_req_wdata(d_wdata), .d_req_wstrb(d_wstrb),
                .d_rsp_valid(d_rsp_valid), .d_rsp_ready(d_rsp_ready), .d_rsp_rdata(d_rsp_rdata),
                .retire_valid(retire_valid), .retire_pc(retire_pc),
                .retire_instr(retire_instr), .retire_next_pc(retire_next_pc),
                .retire_gpr_we(retire_gpr_we), .retire_rd(retire_rd),
                .retire_gpr_data(retire_gpr_data), .retire_store_we(retire_store_we),
                .retire_store_addr(retire_store_addr), .retire_store_wdata(retire_store_wdata),
                .retire_store_wstrb(retire_store_wstrb),
                .perf_cycles(perf_cycles), .perf_instret(perf_instret),
                .perf_redirects(perf_redirects), .perf_stall_cycles(perf_stall_cycles),
                .perf_raw_stalls(perf_raw_stalls), .perf_raw_load_stalls(perf_raw_load_stalls),
                .perf_raw_mdu_stalls(perf_raw_mdu_stalls), .perf_raw_other_stalls(perf_raw_other_stalls),
                .perf_mdu_busy_cycles(perf_mdu_busy_cycles), .perf_mdu_wait_cycles(perf_mdu_wait_cycles),
                .perf_mem_req_stalls(perf_mem_req_stalls), .perf_mem_rsp_stalls(perf_mem_rsp_stalls),
                .perf_if_empty_cycles(perf_if_empty_cycles), .perf_if_full_cycles(perf_if_full_cycles),
                .perf_dropped_fetches(perf_dropped_fetches), .perf_branch_taken(perf_branch_taken)
            );

            always @(posedge clk) begin
                if (rst) begin
                    lfsr <= seed;
                    i_rsp_valid <= 0;
                    d_rsp_valid <= 0;
                    d_pending <= 0;
                    req_stalled <= 0;
                end else begin
                    lfsr <= {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
                    i_rsp_valid <= i_req_valid && i_req_ready;
                    if (i_req_valid && i_req_ready)
                        i_rsp_instr <= fetch(i_req_addr);

                    req_stalled <= d_req_valid && !d_req_ready;
                    if (d_req_valid && !d_req_ready)
                        stalled_payload <= req_payload;
                    if (req_stalled && (!d_req_valid || req_payload !== stalled_payload))
                        $fatal(1, "DMEM request changed while stalled at cycle %0d", cycle);
                    if (d_rsp_valid && d_rsp_ready)
                        d_rsp_valid <= 0;
                    if (d_pending) begin
                        if (remaining == 1) begin
                            d_rsp_valid <= 1;
                            d_rsp_rdata <= pending_data;
                            d_pending <= 0;
                        end else begin
                            remaining <= remaining - 1;
                        end
                    end
                    if (d_req_valid && d_req_ready && !d_req_we) begin
                        if (d_addr >= WORDS * 4 || d_addr[1:0] != 0)
                            $fatal(1, "invalid DMEM load address %08x", d_addr);
                        if (delay_mode == 0) begin
                            d_rsp_valid <= 1;
                            d_rsp_rdata <= dmem[d_addr >> 2];
                        end else begin
                            pending_data <= dmem[d_addr >> 2];
                            d_pending <= 1;
                            remaining <= (delay_mode == 2 && d_addr == LONG_READ_ADDR) ?
                                         48 : 1 + {29'b0, lfsr[6:4]};
                        end
                    end
                end
            end
        end
    endgenerate

    always @(posedge clk) begin
        if (!rst) begin
            cycle = cycle + 1;
            if (cycle > 30000)
                $fatal(1, "timeout after %0d retirements", retired);
            if (physical_store) begin
                n = $fscanf(store_file, "%h %h %h", s_addr, s_data, s_mask);
                if (n != 3 || d_addr !== s_addr || d_wdata !== s_data || d_wstrb !== s_mask[3:0])
                    $fatal(1, "physical store %0d mismatch: got %h %h %h, expected %h %h %h",
                           store_count, d_addr, d_wdata, d_wstrb, s_addr, s_data, s_mask);
                if (d_addr >= WORDS * 4 || d_addr[1:0] != 0 || d_wstrb !== 4'hf)
                    $fatal(1, "invalid DMEM store address or mask");
                dmem[d_addr >> 2] <= d_wdata;
                store_count = store_count + 1;
            end
            if (retire_valid) begin
                n = $fscanf(trace_file, "%h %h %h %h %h %h %h %h %h %h",
                            e_pc, e_instr, e_next_pc, e_we, e_rd, e_data,
                            e_store, e_addr, e_wdata, e_wstrb);
                if (n != 10 || retire_pc !== e_pc || retire_instr !== e_instr ||
                    retire_next_pc !== e_next_pc || retire_gpr_we !== e_we[0] ||
                    retire_store_we !== e_store[0])
                    $fatal(1, "retire %0d mismatch: got %h/%h next=%h gpr=%b store=%b, expected %h/%h next=%h gpr=%h store=%h",
                           retired, retire_pc, retire_instr, retire_next_pc,
                           retire_gpr_we, retire_store_we, e_pc, e_instr, e_next_pc, e_we, e_store);
                if (e_we != 0 && (retire_rd !== e_rd[4:0] || retire_gpr_data !== e_data))
                    $fatal(1, "retire %0d GPR mismatch at %h: got r%0d=%h, expected r%0d=%h",
                           retired, retire_pc, retire_rd, retire_gpr_data, e_rd, e_data);
                if (e_store != 0 && (retire_store_addr !== e_addr ||
                                      retire_store_wdata !== e_wdata || retire_store_wstrb !== e_wstrb[3:0]))
                    $fatal(1, "retire %0d store metadata mismatch at %h", retired, retire_pc);
                retired = retired + 1;
                if (retire_store_we && retire_store_addr == SIGNATURE_ADDR)
                    signature_retired = retired;
                if (retired == expected_retired)
                    done <= 1;
            end
        end
    end

    initial begin
        wait (done);
        @(negedge clk);
        n = $fscanf(store_file, "%h %h %h", s_addr, s_data, s_mask);
        if (n == 3 || signature_retired != expected_signature)
            $fatal(1, "unconsumed store or signature retirement mismatch");
        if (dmem[SIGNATURE_ADDR >> 2] !== 32'h0000600d)
            $fatal(1, "memory signature mismatch: %h", dmem[SIGNATURE_ADDR >> 2]);
        if (!SINGLE_CYCLE && (perf_instret !== {32'b0, expected_signature} ||
                              perf_raw_stalls !== (perf_raw_load_stalls +
                                                    perf_raw_mdu_stalls + perf_raw_other_stalls)))
            $fatal(1, "invalid retirement or RAW counter totals");
        if (!SINGLE_CYCLE && delay_mode == 2 && perf_mdu_wait_cycles == 0)
            $fatal(1, "directed pattern did not complete an MDU operation under MEM backpressure");
        if (SINGLE_CYCLE)
            $display("TB_PASS retired=%0d stores=%0d", retired, store_count);
        else begin
            $display("TB_PASS retired=%0d stores=%0d cycles=%0d instret=%0d raw=%0d redirects=%0d mdu_busy=%0d mdu_wait=%0d mem_req=%0d mem_rsp=%0d",
                     retired, store_count, perf_cycles, perf_instret, perf_raw_stalls, perf_redirects,
                     perf_mdu_busy_cycles, perf_mdu_wait_cycles, perf_mem_req_stalls, perf_mem_rsp_stalls);
            $display("PERF stalls=%0d raw_load=%0d raw_mdu=%0d raw_other=%0d if_empty=%0d if_full=%0d dropped=%0d branch_taken=%0d",
                     perf_stall_cycles, perf_raw_load_stalls, perf_raw_mdu_stalls, perf_raw_other_stalls,
                     perf_if_empty_cycles, perf_if_full_cycles, perf_dropped_fetches, perf_branch_taken);
        end
        $fclose(trace_file);
        $fclose(store_file);
        $finish;
    end
endmodule

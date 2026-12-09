`timescale 1ns/1ps

// Exercises the actual synchronous memories and board-independent signature
// latch, alongside the external-memory checks performed by tb_core.
module tb_soc #(
    parameter ISA_LEVEL = 5,
    parameter FORWARD_EN = 0
);
    localparam [31:0] PASS_VALUE = 32'h0000_600d;

    reg clk = 1'b0;
    reg rst = 1'b1;
    always #5 clk = !clk;

    wire signature_valid;
    wire [31:0] signature_value;
    wire [63:0] perf_cycles, perf_instret;
    wire [31:0] exception_era, exception_badv;
    wire [5:0] exception_ecode;

    la32_soc #(
        .ISA_LEVEL(ISA_LEVEL), .FORWARD_EN(FORWARD_EN),
        .IMEM_INIT_FILE("imem.hex"), .DMEM_INIT_FILE("dmem.hex"), .COUNTER_ID(32'h5a)
    ) dut (
        .clk(clk), .rst(rst),
        .signature_valid(signature_valid), .signature_value(signature_value),
        .perf_cycles(perf_cycles), .perf_instret(perf_instret), .exception_era(exception_era),
        .exception_ecode(exception_ecode), .exception_badv(exception_badv)
    );

    reg [63:0] signature_cycles;
    integer expected_instret;

    initial begin
        if (!$value$plusargs("SIGNATURE=%d", expected_instret))
            $fatal(1, "Run tb_soc with tests/run_sim.py to supply the images and signature index");

        repeat (3) @(negedge clk);
        rst = 1'b0;
        wait (signature_valid);
        @(negedge clk);
        if (signature_value !== PASS_VALUE || perf_instret !== {32'd0, expected_instret})
            $fatal(1, "SoC signature mismatch: value=%08x instret=%0d",
                   signature_value, perf_instret);
        if (ISA_LEVEL >= 56 && (exception_ecode !== 6'h08 || exception_era !== exception_badv ||
                               exception_era[1:0] != 2'b01))
            $fatal(1, "SoC lost the final instruction alignment exception state");

        signature_cycles = perf_cycles;
        repeat (12) @(negedge clk);
        if (!signature_valid || signature_value !== PASS_VALUE ||
            perf_cycles !== signature_cycles || perf_instret !== {32'd0, expected_instret})
            $fatal(1, "SoC signature or performance window changed after completion");

        $display("TB_PASS cycles=%0d instret=%0d", perf_cycles, perf_instret);
        $finish;
    end

    initial begin
        repeat (30000) @(posedge clk);
        $fatal(1, "SoC never retired a signature store");
    end
endmodule

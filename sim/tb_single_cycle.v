`timescale 1ns/1ps
module tb_single_cycle;
    tb_core #(.ISA_LEVEL(5), .SINGLE_CYCLE(1)) harness();
endmodule

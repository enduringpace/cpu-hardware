`include "la32_pipeline.vh"

module la32_forward #(
    parameter integer FORWARD_EN = 1
) (
    input  wire [4:0] reg_index,
    input  wire use_reg,
    input  wire [31:0] reg_value,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] ex_prod,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] mem_prod,
    input  wire [`LA32_PRODUCER_WIDTH-1:0] wb_prod,
    output reg  [31:0] value,
    output reg  ready,
    output reg  wait_load,
    output reg  wait_mdu
);
    wire ex_match = ex_prod[41] && ex_prod[40] && ex_prod[36:32] == reg_index;
    wire mem_match = mem_prod[41] && mem_prod[40] && mem_prod[36:32] == reg_index;
    wire wb_match = wb_prod[41] && wb_prod[40] && wb_prod[36:32] == reg_index;

    always @* begin
        value = reg_value;
        ready = 1'b1;
        wait_load = 1'b0;
        wait_mdu = 1'b0;
        if (!use_reg || reg_index == 0) begin
            value = 32'd0;
        end else if (ex_match) begin
            ready = (FORWARD_EN != 0) && ex_prod[39];
            value = ex_prod[31:0];
            wait_load = !ready && ex_prod[38];
            wait_mdu = !ready && ex_prod[37];
        end else if (mem_match) begin
            ready = (FORWARD_EN != 0) && mem_prod[39];
            value = mem_prod[31:0];
            wait_load = !ready && mem_prod[38];
            wait_mdu = !ready && mem_prod[37];
        end else if (wb_match) begin
            // Both versions bypass a write on the same edge as ID reads.
            value = wb_prod[31:0];
        end
    end
endmodule

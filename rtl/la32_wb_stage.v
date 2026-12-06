`include "la32_pipeline.vh"

module la32_wb_stage (
    input  wire        clk,
    input  wire        rst,
    input  wire        mem_fire,
    input  wire [`LA32_MEM_WB_WIDTH-1:0] mem_payload,
    output wire [`LA32_PRODUCER_WIDTH-1:0] wb_prod,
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
    output wire        retire_branch_taken
);
    reg        valid;
    reg [`LA32_MEM_WB_WIDTH-1:0] payload;

    wire gpr_we, is_store, conditional_taken;
    assign {retire_pc, retire_instr, retire_next_pc, retire_gpr_data,
            retire_store_addr, retire_store_wdata, retire_rd, gpr_we,
            is_store, conditional_taken} = payload;

    assign retire_valid = !rst && valid;
    assign retire_gpr_we = retire_valid && gpr_we && retire_rd != 0;
    assign retire_store_we = retire_valid && is_store;
    assign retire_store_wstrb = retire_store_we ? 4'hf : 4'h0;
    assign retire_branch_taken = retire_valid && conditional_taken;
    assign wb_prod = {valid, retire_gpr_we, 1'b1, 1'b0, 1'b0, retire_rd, retire_gpr_data};

    always @(posedge clk) begin
        if (rst)
            valid <= 1'b0;
        else begin
            valid <= mem_fire;
            if (mem_fire)
                payload <= mem_payload;
        end
    end
endmodule

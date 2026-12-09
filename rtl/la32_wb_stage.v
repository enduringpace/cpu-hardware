`include "la32_pipeline.vh"
`include "la32_defs.vh"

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
    output wire        retire_branch_taken,
    output wire        trap_valid,
    output wire [5:0]  trap_ecode,
    output reg  [31:0] exception_era,
    output reg  [5:0]  exception_ecode,
    output reg  [31:0] exception_badv
);
    reg        valid;
    reg [`LA32_MEM_WB_WIDTH-1:0] payload;

    wire gpr_we, conditional_taken;
    wire [3:0] store_mask;
    assign {retire_pc, retire_instr, retire_next_pc, retire_gpr_data,
            retire_store_addr, retire_store_wdata, retire_rd, gpr_we,
            store_mask, conditional_taken, trap_ecode} = payload;

    assign trap_valid = !rst && valid && trap_ecode != `LA32_ECODE_NONE;
    assign retire_valid = !rst && valid && trap_ecode == `LA32_ECODE_NONE;
    assign retire_gpr_we = retire_valid && gpr_we && retire_rd != 0;
    assign retire_store_we = retire_valid && |store_mask;
    assign retire_store_wstrb = retire_valid ? store_mask : 4'h0;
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

    always @(posedge clk) begin
        if (rst) begin
            exception_era <= 32'd0;
            exception_ecode <= `LA32_ECODE_NONE;
            exception_badv <= 32'd0;
        end else if (trap_valid) begin
            exception_era <= retire_pc;
            exception_ecode <= trap_ecode;
            if (trap_ecode == `LA32_ECODE_ADEF || trap_ecode == `LA32_ECODE_ALE)
                exception_badv <= retire_store_addr;
        end
    end
endmodule

`include "la32_defs.vh"
`include "la32_pipeline.vh"

module la32_mem_stage (
    input  wire        clk,
    input  wire        rst,
    input  wire        ex_fire,
    input  wire [`LA32_EX_MEM_WIDTH-1:0] ex_payload,
    output wire        mem_allowin,
    output wire        mem_fire,
    output wire [`LA32_MEM_WB_WIDTH-1:0] mem_payload,
    output wire [`LA32_PRODUCER_WIDTH-1:0] mem_prod,

    output wire        d_req_valid,
    input  wire        d_req_ready,
    output wire        d_req_we,
    output wire [31:0] d_req_addr,
    output wire [31:0] d_req_wdata,
    output wire [3:0]  d_req_wstrb,
    input  wire        d_rsp_valid,
    output wire        d_rsp_ready,
    input  wire [31:0] d_rsp_rdata,

    output wire        mem_stall,
    output wire        req_stall,
    output wire        rsp_stall
);
    reg        valid;
    reg [`LA32_EX_MEM_WIDTH-1:0] payload;
    reg        load_pending;

    wire [31:0] pc, instr, next_pc, result, store_data;
    wire [4:0]  rd;
    wire        gpr_we, is_mdu, conditional_taken;
    wire [1:0]  mem_op;
    assign {pc, instr, next_pc, result, store_data, rd, gpr_we, mem_op,
            is_mdu, conditional_taken} = payload;

    wire        is_load = mem_op == `LA32_MEM_LOAD;
    wire        is_store = mem_op == `LA32_MEM_STORE;
    wire        req_fire = d_req_valid && d_req_ready;
    wire        load_complete = load_pending && d_rsp_valid;
    wire        ready_go = is_load ? load_complete : (is_store ? req_fire : 1'b1);
    wire [31:0] wb_data = is_load ? d_rsp_rdata : result;

    assign d_req_valid = !rst && valid && (is_store || (is_load && !load_pending));
    assign d_req_we = !rst && valid && is_store;
    assign d_req_addr = result;
    assign d_req_wdata = store_data;
    assign d_req_wstrb = d_req_we ? 4'hf : 4'h0;
    assign d_rsp_ready = !rst && valid && is_load && load_pending;

    // WB always accepts. A store leaves MEM on the same edge it writes.
    assign mem_allowin = !valid || ready_go;
    assign mem_fire = !rst && valid && ready_go;
    assign mem_payload = {pc, instr, next_pc, wb_data, result, store_data, rd, gpr_we,
                          is_store, conditional_taken};
    assign mem_prod = {valid, gpr_we, !is_load || load_complete, is_load,
                       is_mdu, rd, wb_data};

    assign mem_stall = !rst && valid && !ready_go;
    assign req_stall = d_req_valid && !d_req_ready;
    assign rsp_stall = d_rsp_ready && !d_rsp_valid;

    always @(posedge clk) begin
        if (rst) begin
            valid <= 1'b0;
            load_pending <= 1'b0;
        end else if (mem_allowin) begin
            valid <= ex_fire;
            load_pending <= 1'b0;
            if (ex_fire)
                payload <= ex_payload;
        end else if (is_load && req_fire) begin
            load_pending <= 1'b1;
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst) begin
            if (d_rsp_valid && !d_rsp_ready)
                $fatal(1, "Unexpected DMEM response");
            if (mem_fire && is_store && !req_fire)
                $fatal(1, "Store retired from MEM without a write");
        end
    end
`endif
endmodule

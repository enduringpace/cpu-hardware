`include "la32_defs.vh"
`include "la32_pipeline.vh"

module la32_mem_stage #(
    parameter integer ISA_LEVEL = 56
) (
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
    reg        reservation_valid;
    reg [29:0] reserved_word;

    wire [31:0] pc, instr, next_pc, result, store_data;
    wire [4:0]  rd;
    wire        gpr_we, is_mdu, conditional_taken;
    wire [3:0]  mem_op;
    wire [5:0]  exception_code;
    assign {pc, instr, next_pc, result, store_data, rd, gpr_we, mem_op,
            is_mdu, conditional_taken, exception_code} = payload;

    wire        is_load = `LA32_IS_LOAD(mem_op);
    wire        is_sc = mem_op == `LA32_MEM_SC;
    wire        byte_store = mem_op == `LA32_MEM_STB;
    wire        half_store = mem_op == `LA32_MEM_STH;
    wire        sc_success = reservation_valid && reserved_word == result[31:2];
    wire        writes_memory = (mem_op == `LA32_MEM_STORE) || byte_store || half_store ||
                               (is_sc && sc_success);
    wire        req_fire = d_req_valid && d_req_ready;
    wire        load_complete = load_pending && d_rsp_valid;
    wire        ready_go = is_load ? load_complete : (writes_memory ? req_fire : 1'b1);
    wire [4:0]  lane_shift = {result[1:0], 3'b0};
    wire [31:0] shifted_read = d_rsp_rdata >> lane_shift;
    reg  [31:0] wb_data;
    always @* begin
        case (mem_op)
            `LA32_MEM_LDB:  wb_data = {{24{shifted_read[7]}}, shifted_read[7:0]};
            `LA32_MEM_LDBU: wb_data = {24'd0, shifted_read[7:0]};
            `LA32_MEM_LDH:  wb_data = {{16{shifted_read[15]}}, shifted_read[15:0]};
            `LA32_MEM_LDHU: wb_data = {16'd0, shifted_read[15:0]};
            `LA32_MEM_LOAD, `LA32_MEM_LL: wb_data = d_rsp_rdata;
            `LA32_MEM_SC: wb_data = {31'd0, sc_success};
            default: wb_data = result;
        endcase
    end

    assign d_req_valid = !rst && valid && (writes_memory || (is_load && !load_pending));
    assign d_req_we = !rst && valid && writes_memory;
    // The bus addresses a word; result keeps the original byte address for trace.
    assign d_req_addr = (ISA_LEVEL >= 56) ? {result[31:2], 2'b00} : result;
    assign d_req_wdata = byte_store ? ({24'd0, store_data[7:0]} << lane_shift) :
                         half_store ? ({16'd0, store_data[15:0]} << lane_shift) : store_data;
    assign d_req_wstrb = !d_req_we ? 4'h0 : byte_store ? (4'h1 << result[1:0]) :
                         half_store ? (4'h3 << result[1:0]) : 4'hf;
    assign d_rsp_ready = !rst && valid && is_load && load_pending;

    // WB always accepts. A store leaves MEM on the same edge it writes.
    assign mem_allowin = !valid || ready_go;
    assign mem_fire = !rst && valid && ready_go;
    assign mem_payload = {pc, instr, next_pc, wb_data, result, d_req_wdata, rd, gpr_we,
                          d_req_wstrb, conditional_taken, exception_code};
    assign mem_prod = {valid, gpr_we, ready_go, is_load || is_sc,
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

    always @(posedge clk) begin
        if (rst) begin
            reservation_valid <= 1'b0;
        end else if (mem_fire) begin
            if (mem_op == `LA32_MEM_LL) begin
                reserved_word <= result[31:2];
                reservation_valid <= 1'b1;
            end else if (is_sc || exception_code != `LA32_ECODE_NONE ||
                         (writes_memory && reserved_word == result[31:2])) begin
                reservation_valid <= 1'b0;
            end
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst) begin
            if (d_rsp_valid && !d_rsp_ready)
                $fatal(1, "Unexpected DMEM response");
            if (mem_fire && writes_memory && !req_fire)
                $fatal(1, "Store retired from MEM without a write");
        end
    end
`endif
endmodule

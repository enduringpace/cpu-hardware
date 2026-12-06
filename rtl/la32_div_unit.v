`include "la32_defs.vh"

module la32_div_unit (
    input  wire        clk,
    input  wire        rst,
    input  wire        req_valid,
    output wire        req_ready,
    input  wire [2:0]  req_op,
    input  wire [31:0] req_a,
    input  wire [31:0] req_b,
    output wire        rsp_valid,
    input  wire        rsp_ready,
    output reg  [31:0] rsp_data,
    output wire        busy
);
    localparam [1:0] IDLE = 2'd0, RUN = 2'd1, DONE = 2'd2;

    reg [1:0] state;
    reg [4:0] iteration;
    reg [31:0] divisor;
    reg [31:0] dividend;
    reg [31:0] remainder;
    reg [31:0] quotient;
    reg negate_q;
    reg negate_r;
    reg divide_by_zero;
    reg select_remainder;

    wire signed_request = (req_op == `LA32_MDU_DIV) || (req_op == `LA32_MDU_MOD);
    wire negative_a = signed_request && req_a[31];
    wire negative_b = signed_request && req_b[31];
    wire [32:0] trial = {remainder, dividend[31]};
    // The extra bit detects borrow on the 33-bit unsigned trial subtraction.
    wire [33:0] difference = {1'b0, trial} - {2'b0, divisor};
    wire take = !difference[33];
    wire [31:0] remainder_next = take ? difference[31:0] : trial[31:0];
    wire [31:0] quotient_next = {quotient[30:0], take};
    wire [31:0] signed_q = negate_q ? -quotient_next : quotient_next;
    wire [31:0] signed_r = negate_r ? -remainder_next : remainder_next;

    assign req_ready = !rst && (state == IDLE);
    assign rsp_valid = !rst && (state == DONE);
    assign busy = !rst && (state == RUN);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            case (state)
                IDLE: if (req_valid && req_ready) begin
                    divisor <= negative_b ? -req_b : req_b;
                    dividend <= negative_a ? -req_a : req_a;
                    remainder <= 32'b0;
                    quotient <= 32'b0;
                    negate_q <= negative_a ^ negative_b;
                    negate_r <= negative_a;
                    divide_by_zero <= (req_b == 32'b0);
                    select_remainder <= (req_op == `LA32_MDU_MOD) ||
                                        (req_op == `LA32_MDU_MODU);
                    iteration <= 5'b0;
                    state <= RUN;
                end
                RUN: begin
                    dividend <= {dividend[30:0], 1'b0};
                    remainder <= remainder_next;
                    quotient <= quotient_next;
                    iteration <= iteration + 5'd1;
                    if (iteration == 5'd31) begin
                        // The project fixes both zero-divisor results to zero.
                        rsp_data <= divide_by_zero ? 32'b0 :
                                    (select_remainder ? signed_r : signed_q);
                        state <= DONE;
                    end
                end
                DONE: if (rsp_ready) state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule

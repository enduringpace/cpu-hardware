`include "la32_defs.vh"

module la32_mul_unit (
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
    reg [63:0] accumulator;
    reg [63:0] multiplicand;
    reg [31:0] multiplier;
    reg signed_mode;
    reg select_high;

    // In a two's-complement multiplier, only bit 31 has negative weight.
    wire subtract = multiplier[0] && signed_mode && (iteration == 5'd31);
    wire [63:0] partial = multiplier[0] ? multiplicand : 64'b0;
    wire [63:0] accumulator_next = accumulator +
                                   (partial ^ {64{subtract}}) +
                                   {63'b0, subtract};

    assign req_ready = !rst && (state == IDLE);
    assign rsp_valid = !rst && (state == DONE);
    assign busy = !rst && (state == RUN);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            case (state)
                IDLE: if (req_valid && req_ready) begin
                    accumulator <= 64'b0;
                    multiplicand <= (req_op == `LA32_MDU_MULHU) ? {32'b0, req_a} :
                                    {{32{req_a[31]}}, req_a};
                    multiplier <= req_b;
                    signed_mode <= (req_op != `LA32_MDU_MULHU);
                    select_high <= (req_op != `LA32_MDU_MUL);
                    iteration <= 5'b0;
                    state <= RUN;
                end
                RUN: begin
                    accumulator <= accumulator_next;
                    multiplicand <= {multiplicand[62:0], 1'b0};
                    multiplier <= {1'b0, multiplier[31:1]};
                    iteration <= iteration + 5'd1;
                    if (iteration == 5'd31) begin
                        rsp_data <= select_high ? accumulator_next[63:32] :
                                    accumulator_next[31:0];
                        state <= DONE;
                    end
                end
                DONE: if (rsp_ready) state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule

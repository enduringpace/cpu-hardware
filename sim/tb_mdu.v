`timescale 1ns/1ps

module tb_mdu;
    reg clk = 1'b0;
    reg rst = 1'b1;
    always #5 clk = !clk;

    reg [1:0] req_valid = 2'b0;
    wire [1:0] req_ready;
    reg [2:0] req_op = 3'b0;
    reg [31:0] req_a = 32'b0;
    reg [31:0] req_b = 32'b0;
    wire [1:0] rsp_valid;
    reg [1:0] rsp_ready = 2'b0;
    wire [31:0] mul_rsp_data;
    wire [31:0] div_rsp_data;
    wire [1:0] busy;
    integer cases = 0;
    integer seed = 32'h3c9d7214;
    integer i;
    integer op;
    reg [31:0] random_a;
    reg [31:0] random_b;

    la32_mul_unit mul (
        .clk(clk), .rst(rst), .req_valid(req_valid[0]), .req_ready(req_ready[0]),
        .req_op(req_op), .req_a(req_a), .req_b(req_b),
        .rsp_valid(rsp_valid[0]), .rsp_ready(rsp_ready[0]), .rsp_data(mul_rsp_data),
        .busy(busy[0])
    );

    la32_div_unit div (
        .clk(clk), .rst(rst), .req_valid(req_valid[1]), .req_ready(req_ready[1]),
        .req_op(req_op), .req_a(req_a), .req_b(req_b),
        .rsp_valid(rsp_valid[1]), .rsp_ready(rsp_ready[1]), .rsp_data(div_rsp_data),
        .busy(busy[1])
    );

    function [31:0] expected_result;
        input [2:0] cmd;
        input [31:0] a;
        input [31:0] b;
        reg signed [63:0] signed_a;
        reg signed [63:0] signed_b;
        reg signed [63:0] signed_result;
        reg [63:0] unsigned_a;
        reg [63:0] unsigned_b;
        reg [63:0] unsigned_result;
        begin
            signed_a = {{32{a[31]}}, a};
            signed_b = {{32{b[31]}}, b};
            unsigned_a = {32'b0, a};
            unsigned_b = {32'b0, b};
            case (cmd)
                3'd0: begin
                    signed_result = signed_a * signed_b;
                    expected_result = signed_result[31:0];
                end
                3'd1: begin
                    signed_result = signed_a * signed_b;
                    expected_result = signed_result[63:32];
                end
                3'd2: begin
                    unsigned_result = unsigned_a * unsigned_b;
                    expected_result = unsigned_result[63:32];
                end
                3'd3: begin
                    signed_result = b == 0 ? 64'sd0 : signed_a / signed_b;
                    expected_result = signed_result[31:0];
                end
                3'd4: begin
                    signed_result = b == 0 ? 64'sd0 : signed_a % signed_b;
                    expected_result = signed_result[31:0];
                end
                3'd5: begin
                    unsigned_result = b == 0 ? 64'd0 : unsigned_a / unsigned_b;
                    expected_result = unsigned_result[31:0];
                end
                3'd6: begin
                    unsigned_result = b == 0 ? 64'd0 : unsigned_a % unsigned_b;
                    expected_result = unsigned_result[31:0];
                end
                default: expected_result = 32'hxxxxxxxx;
            endcase
        end
    endfunction

    task start_request;
        input [2:0] cmd;
        input [31:0] a;
        input [31:0] b;
        input integer unit_id;
        begin
            @(negedge clk);
            if (req_ready[unit_id] !== 1'b1)
                $fatal(1, "MDU not ready at start of op %0d", cmd);
            req_op = cmd;
            req_a = a;
            req_b = b;
            req_valid[unit_id] = 1'b1;
            @(posedge clk);
            #1;
            if (busy[unit_id] !== 1'b1 || rsp_valid[unit_id] !== 1'b0 ||
                req_ready[unit_id] !== 1'b0)
                $fatal(1, "MDU did not enter RUN for op %0d", cmd);
            @(negedge clk);
            req_valid[unit_id] = 1'b0;
            req_a = ~a;
            req_b = ~b;
        end
    endtask

    task exercise;
        input [2:0] cmd;
        input [31:0] a;
        input [31:0] b;
        input integer hold_cycles;
        integer unit_id;
        integer step;
        reg [31:0] result;
        reg [31:0] expected;
        begin
            unit_id = cmd >= 3'd3 ? 1 : 0;
            expected = expected_result(cmd, a, b);
            start_request(cmd, a, b, unit_id);
            for (step = 1; step <= 32; step = step + 1) begin
                @(posedge clk);
                #1;
                if (req_ready[unit_id] !== 1'b0 ||
                    busy[unit_id] !== (step < 32) ||
                    rsp_valid[unit_id] !== (step == 32))
                    $fatal(1, "Incorrect MDU timing: op=%0d iteration=%0d", cmd, step);
            end
            result = unit_id == 1 ? div_rsp_data : mul_rsp_data;
            if (result !== expected)
                $fatal(1, "op=%0d A=%08h B=%08h expected=%08h got=%08h",
                       cmd, a, b, expected, result);

            repeat (hold_cycles) begin
                @(posedge clk);
                #1;
                result = unit_id == 1 ? div_rsp_data : mul_rsp_data;
                if (req_ready[unit_id] !== 1'b0 || rsp_valid[unit_id] !== 1'b1 ||
                    busy[unit_id] !== 1'b0 || result !== expected)
                    $fatal(1, "MDU response changed under backpressure for op %0d", cmd);
            end
            @(negedge clk);
            req_valid[unit_id] = 1'b0;
            rsp_ready[unit_id] = 1'b1;
            @(posedge clk);
            #1;
            if (req_ready[unit_id] !== 1'b1 || rsp_valid[unit_id] !== 1'b0)
                $fatal(1, "MDU did not release completed op %0d", cmd);
            rsp_ready[unit_id] = 1'b0;
            cases = cases + 1;
        end
    endtask

    task reset_in_flight;
        input [2:0] cmd;
        input integer steps;
        integer unit_id;
        begin
            unit_id = cmd >= 3'd3 ? 1 : 0;
            start_request(cmd, 32'h80000000, 32'hffffffff, unit_id);
            repeat (steps) @(negedge clk);
            rst = 1'b1;
            #1;
            if (rsp_valid !== 2'b0 || req_ready !== 2'b0 || busy !== 2'b0)
                $fatal(1, "MDU handshake remained active during reset");
            @(negedge clk);
            rst = 1'b0;
            #1;
            if (rsp_valid !== 2'b0 || req_ready !== 2'b11 || busy !== 2'b0)
                $fatal(1, "MDU did not return to IDLE after reset");
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 1'b0;

        reset_in_flight(3'd0, 1);
        reset_in_flight(3'd3, 32);
        exercise(3'd0, 32'h80000000, 32'hffffffff, 0);
        exercise(3'd1, 32'h80000000, 32'hffffffff, 0);
        exercise(3'd1, 32'hffffffff, 32'h00000002, 4);
        exercise(3'd1, 32'h80000000, 32'h80000000, 0);
        exercise(3'd2, 32'hffffffff, 32'hffffffff, 3);
        exercise(3'd3, 32'h80000000, 32'hffffffff, 0);
        exercise(3'd4, 32'h80000000, 32'hffffffff, 0);
        exercise(3'd3, -32'd7, -32'd3, 0);
        exercise(3'd4, -32'd7, 32'd3, 4);
        exercise(3'd3, 32'd7, -32'd3, 0);
        exercise(3'd4, 32'd7, -32'd3, 0);
        exercise(3'd5, 32'hffffffff, 32'h80000000, 0);
        exercise(3'd6, 32'hffffffff, 32'h80000000, 0);

        for (op = 0; op < 7; op = op + 1) begin
            exercise(op[2:0], 32'hffffffff, 32'b0, 0);
            exercise(op[2:0], 32'b0, 32'hffffffff, 0);
            for (i = 0; i < 48; i = i + 1) begin
                random_a = $random(seed);
                random_b = $random(seed);
                exercise(op[2:0], random_a, random_b, i % 4);
            end
        end

        $display("PASS tb_mdu: %0d arithmetic vectors and reset/handshake checks", cases);
        $finish;
    end
endmodule

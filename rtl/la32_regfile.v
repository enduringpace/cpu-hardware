module la32_regfile (
    input         clk,
    input         we,
    input  [4:0]  wa,
    input  [31:0] wd,
    input  [4:0]  ra,
    input  [4:0]  rb,
    output [31:0] qa,
    output [31:0] qb
);
    reg [31:0] words [1:31];

    assign qa = (ra == 5'd0) ? 32'b0 : words[ra];
    assign qb = (rb == 5'd0) ? 32'b0 : words[rb];

    always @(posedge clk) begin
        if (we && (wa != 5'd0))
            words[wa] <= wd;
    end
endmodule

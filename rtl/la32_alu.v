`include "la32_defs.vh"

module la32_alu (
    input      [3:0]  op,
    input      [31:0] a,
    input      [31:0] b,
    output reg [31:0] result
);
    always @* begin
        case (op)
            `LA32_ALU_ADD:    result = a + b;
            `LA32_ALU_SUB:    result = a - b;
            `LA32_ALU_NOR:    result = ~(a | b);
            `LA32_ALU_AND:    result = a & b;
            `LA32_ALU_OR:     result = a | b;
            `LA32_ALU_XOR:    result = a ^ b;
            `LA32_ALU_SLT:    result = {31'b0, $signed(a) < $signed(b)};
            `LA32_ALU_SLTU:   result = {31'b0, a < b};
            `LA32_ALU_SLL:    result = a << b[4:0];
            `LA32_ALU_SRL:    result = a >> b[4:0];
            `LA32_ALU_SRA:    result = $signed(a) >>> b[4:0];
            `LA32_ALU_PASS_B: result = b;
            default:         result = 32'b0;
        endcase
    end
endmodule

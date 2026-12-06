`include "la32_defs.vh"

module la32_branch (
    input      [3:0]  op,
    input      [31:0] pc,
    input      [31:0] a,
    input      [31:0] b,
    input      [31:0] offset,
    output reg        taken,
    output     [31:0] target,
    output     [31:0] next_pc,
    output     [31:0] link_value
);
    assign target = ((op == `LA32_BR_JIRL) ? a : pc) + offset;
    assign link_value = pc + 32'd4;
    assign next_pc = taken ? target : link_value;

    always @* begin
        case (op)
            `LA32_BR_BEQ:  taken = (a == b);
            `LA32_BR_BNE:  taken = (a != b);
            `LA32_BR_BLT:  taken = ($signed(a) < $signed(b));
            `LA32_BR_BGE:  taken = ($signed(a) >= $signed(b));
            `LA32_BR_BLTU: taken = (a < b);
            `LA32_BR_BGEU: taken = (a >= b);
            `LA32_BR_B, `LA32_BR_BL, `LA32_BR_JIRL:
                          taken = 1'b1;
            default:     taken = 1'b0;
        endcase
    end
endmodule

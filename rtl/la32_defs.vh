`ifndef LA32_DEFS_VH
`define LA32_DEFS_VH

`define LA32_ALU_ADD    4'd0
`define LA32_ALU_SUB    4'd1
`define LA32_ALU_NOR    4'd2
`define LA32_ALU_AND    4'd3
`define LA32_ALU_OR     4'd4
`define LA32_ALU_XOR    4'd5
`define LA32_ALU_SLT    4'd6
`define LA32_ALU_SLTU   4'd7
`define LA32_ALU_SLL    4'd8
`define LA32_ALU_SRL    4'd9
`define LA32_ALU_SRA    4'd10
`define LA32_ALU_PASS_B 4'd11

`define LA32_BR_NONE 4'd0
`define LA32_BR_BEQ  4'd1
`define LA32_BR_BNE  4'd2
`define LA32_BR_BLT  4'd3
`define LA32_BR_BGE  4'd4
`define LA32_BR_BLTU 4'd5
`define LA32_BR_BGEU 4'd6
`define LA32_BR_B    4'd7
`define LA32_BR_BL   4'd8
`define LA32_BR_JIRL 4'd9

`define LA32_MEM_NONE  2'd0
`define LA32_MEM_LOAD  2'd1
`define LA32_MEM_STORE 2'd2

`define LA32_MDU_MUL   3'd0
`define LA32_MDU_MULH  3'd1
`define LA32_MDU_MULHU 3'd2
`define LA32_MDU_DIV   3'd3
`define LA32_MDU_MOD   3'd4
`define LA32_MDU_DIVU  3'd5
`define LA32_MDU_MODU  3'd6

`endif

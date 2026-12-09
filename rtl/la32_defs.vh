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

`define LA32_MEM_NONE  4'd0
`define LA32_MEM_LOAD  4'd1
`define LA32_MEM_STORE 4'd2
`define LA32_MEM_LDB   4'd3
`define LA32_MEM_LDBU  4'd4
`define LA32_MEM_LDH   4'd5
`define LA32_MEM_LDHU  4'd6
`define LA32_MEM_STB   4'd7
`define LA32_MEM_STH   4'd8
`define LA32_MEM_LL    4'd9
`define LA32_MEM_SC    4'd10
`define LA32_IS_LOAD(op) ((op) == `LA32_MEM_LOAD || (op) == `LA32_MEM_LL || \
                         ((op) >= `LA32_MEM_LDB && (op) <= `LA32_MEM_LDHU))

`define LA32_SYS_NONE   4'd0
`define LA32_SYS_CNT_LO 4'd1
`define LA32_SYS_CNT_HI 4'd2
`define LA32_SYS_CNT_ID 4'd3
`define LA32_SYS_IBAR   4'd4
`define LA32_SYS_SYS    4'd5
`define LA32_SYS_BRK    4'd6
`define LA32_SYS_INE    4'd7
`define LA32_SYS_ADEF   4'd8

`define LA32_ECODE_NONE 6'h00
`define LA32_ECODE_ADEF 6'h08
`define LA32_ECODE_ALE  6'h09
`define LA32_ECODE_SYS  6'h0b
`define LA32_ECODE_BRK  6'h0c
`define LA32_ECODE_INE  6'h0d

`define LA32_MDU_MUL   3'd0
`define LA32_MDU_MULH  3'd1
`define LA32_MDU_MULHU 3'd2
`define LA32_MDU_DIV   3'd3
`define LA32_MDU_MOD   3'd4
`define LA32_MDU_DIVU  3'd5
`define LA32_MDU_MODU  3'd6

`endif

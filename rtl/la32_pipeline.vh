// Packed stage buses are ordered identically at their producer and consumer.
`ifndef LA32_PIPELINE_VH
`define LA32_PIPELINE_VH
`define LA32_ID_EX_WIDTH   188
`define LA32_EX_MEM_WIDTH  178
`define LA32_MEM_WB_WIDTH  209

// Producer: {valid, gpr_we, ready, is_load, is_mdu, rd[4:0], data[31:0]}.
`define LA32_PRODUCER_WIDTH 42
`endif

`include "la32_defs.vh"

module la32_decoder #(
    parameter integer ISA_LEVEL = 56
) (
    input      [31:0] instr,
    output reg        legal,
    output reg        use_a,
    output reg        use_b,
    output reg [4:0]  ra,
    output reg [4:0]  rb,
    output reg [4:0]  rd,
    output reg        gpr_we,
    output reg [31:0] imm,
    output reg [3:0]  alu_op,
    output reg        alu_a_pc,
    output reg        alu_b_imm,
    output reg [3:0]  branch_op,
    output reg [3:0]  mem_op,
    output reg [3:0]  sys_op,
    output reg        mdu_en,
    output reg [2:0]  mdu_op
);
    localparam [3:0] FORM_INVALID = 4'd0,
                     FORM_RR      = 4'd1,
                     FORM_I5      = 4'd2,
                     FORM_S12     = 4'd3,
                     FORM_U12     = 4'd4,
                     FORM_LU20    = 4'd5,
                     FORM_PC20    = 4'd6,
                     FORM_MDU     = 4'd7,
                     FORM_MEM     = 4'd8,
                     FORM_BR16    = 4'd9,
                     FORM_JIRL    = 4'd10,
                     FORM_JUMP    = 4'd11,
                     FORM_ATOMIC  = 4'd12,
                     FORM_SYSTEM  = 4'd13;

    wire [31:0] immediate_s12 = {{20{instr[21]}}, instr[21:10]};
    wire [31:0] immediate_i20 = {instr[24:5], 12'b0};
    wire [31:0] offset_16 = {{14{instr[25]}}, instr[25:10], 2'b0};
    wire [31:0] offset_26 = {{4{instr[9]}}, instr[9:0], instr[25:10], 2'b0};

    reg [3:0] form;
    reg [3:0] operation;
    reg [5:0] minimum;

    always @* begin
        form = FORM_INVALID;
        operation = 4'b0;
        minimum = 6'd40;

        // The format-specific opcode patterns are disjoint. Minimum selects
        // the first enabled instruction profile: 5, 30, 40, or 56.
        case (instr[31:15])
            17'h00020:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_ADD,             6'd5}; // add.w
            17'h00022:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SUB,            6'd30}; // sub.w
            17'h00024:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SLT,            6'd30}; // slt
            17'h00025:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SLTU,           6'd30}; // sltu
            17'h00028:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_NOR,            6'd30}; // nor
            17'h00029:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_AND,            6'd30}; // and
            17'h0002a:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_OR,             6'd30}; // or
            17'h0002b:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_XOR,            6'd30}; // xor
            17'h0002e:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SLL,            6'd30}; // sll.w
            17'h0002f:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SRL,            6'd30}; // srl.w
            17'h00030:  {form, operation, minimum} = {FORM_RR,    `LA32_ALU_SRA,            6'd30}; // sra.w
            17'h00038:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_MUL,      6'd30}; // mul.w
            17'h00039:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_MULH,     6'd30}; // mulh.w
            17'h0003a:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_MULHU,    6'd30}; // mulh.wu
            17'h00040:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_DIV,      6'd30}; // div.w
            17'h00041:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_MOD,      6'd30}; // mod.w
            17'h00042:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_DIVU,     6'd30}; // div.wu
            17'h00043:  {form, operation, minimum} = {FORM_MDU,   1'b0, `LA32_MDU_MODU,     6'd30}; // mod.wu
            17'h00054:  {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_BRK,          6'd56}; // break
            17'h00056:  {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_SYS,          6'd56}; // syscall
            17'h070e4:  {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_NONE,         6'd56}; // dbar
            17'h070e5:  {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_IBAR,         6'd56}; // ibar
            17'h00081:  {form, operation, minimum} = {FORM_I5,    `LA32_ALU_SLL,            6'd30}; // slli.w
            17'h00089:  {form, operation, minimum} = {FORM_I5,    `LA32_ALU_SRL,            6'd40}; // srli.w
            17'h00091:  {form, operation, minimum} = {FORM_I5,    `LA32_ALU_SRA,            6'd40}; // srai.w
            default: begin end
        endcase

        case (instr[31:22])
            10'h008:    {form, operation, minimum} = {FORM_S12,   `LA32_ALU_SLT,            6'd40}; // slti
            10'h009:    {form, operation, minimum} = {FORM_S12,   `LA32_ALU_SLTU,           6'd40}; // sltui
            10'h00a:    {form, operation, minimum} = {FORM_S12,   `LA32_ALU_ADD,             6'd5}; // addi.w
            10'h00d:    {form, operation, minimum} = {FORM_U12,   `LA32_ALU_AND,            6'd30}; // andi
            10'h00e:    {form, operation, minimum} = {FORM_U12,   `LA32_ALU_OR,             6'd30}; // ori
            10'h00f:    {form, operation, minimum} = {FORM_U12,   `LA32_ALU_XOR,            6'd40}; // xori
            10'h0a0:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_LDB,            6'd56}; // ld.b
            10'h0a1:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_LDH,            6'd56}; // ld.h
            10'h0a2:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_LOAD,            6'd5}; // ld.w
            10'h0a4:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_STB,            6'd56}; // st.b
            10'h0a5:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_STH,            6'd56}; // st.h
            10'h0a6:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_STORE,           6'd5}; // st.w
            10'h0a8:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_LDBU,           6'd56}; // ld.bu
            10'h0a9:    {form, operation, minimum} = {FORM_MEM,   `LA32_MEM_LDHU,           6'd56}; // ld.hu
            10'h0ab:    {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_NONE,         6'd56}; // preld
            default: begin end
        endcase

        case (instr[31:24])
            8'h20:      {form, operation, minimum} = {FORM_ATOMIC, `LA32_MEM_LL,           6'd56}; // ll.w
            8'h21:      {form, operation, minimum} = {FORM_ATOMIC, `LA32_MEM_SC,           6'd56}; // sc.w
            default: begin end
        endcase

        // RDCNTID.W and RDCNTVL.W share the all-zero destination encoding.
        if (instr[31:10] == 22'h18 && instr[9:5] == 0)
            {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_CNT_LO, 6'd56};
        if (instr[31:10] == 22'h18 && instr[4:0] == 0 && instr[9:5] != 0)
            {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_CNT_ID, 6'd56};
        if (instr[31:10] == 22'h19 && instr[9:5] == 0)
            {form, operation, minimum} = {FORM_SYSTEM, `LA32_SYS_CNT_HI, 6'd56};

        case (instr[31:25])
            7'h0a:      {form, operation, minimum} = {FORM_LU20,  `LA32_ALU_PASS_B,         6'd30}; // lu12i.w
            7'h0e:      {form, operation, minimum} = {FORM_PC20,  `LA32_ALU_ADD,            6'd40}; // pcaddu12i
            default: begin end
        endcase

        case (instr[31:26])
            6'h13:      {form, operation, minimum} = {FORM_JIRL,  `LA32_BR_JIRL,            6'd30}; // jirl
            6'h14:      {form, operation, minimum} = {FORM_JUMP,  `LA32_BR_B,               6'd30}; // b
            6'h15:      {form, operation, minimum} = {FORM_JUMP,  `LA32_BR_BL,              6'd30}; // bl
            6'h16:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BEQ,             6'd30}; // beq
            6'h17:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BNE,              6'd5}; // bne
            6'h18:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BLT,             6'd40}; // blt
            6'h19:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BGE,             6'd40}; // bge
            6'h1a:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BLTU,            6'd40}; // bltu
            6'h1b:      {form, operation, minimum} = {FORM_BR16,  `LA32_BR_BGEU,            6'd40}; // bgeu
            default: begin end
        endcase
    end

    always @* begin
        legal = (form != FORM_INVALID) && (minimum <= ISA_LEVEL);
        use_a = 1'b0;
        use_b = 1'b0;
        ra = 5'b0;
        rb = 5'b0;
        rd = 5'b0;
        gpr_we = 1'b0;
        imm = 32'b0;
        alu_op = `LA32_ALU_ADD;
        alu_a_pc = 1'b0;
        alu_b_imm = 1'b0;
        branch_op = `LA32_BR_NONE;
        mem_op = `LA32_MEM_NONE;
        sys_op = `LA32_SYS_NONE;
        mdu_en = 1'b0;
        mdu_op = `LA32_MDU_MUL;

        if (legal) begin
            ra = instr[9:5];
            rb = instr[14:10];
            rd = instr[4:0];

            case (form)
                FORM_RR: begin
                    use_a = 1'b1;
                    use_b = 1'b1;
                    gpr_we = 1'b1;
                    alu_op = operation;
                end
                FORM_I5, FORM_S12, FORM_U12: begin
                    use_a = 1'b1;
                    gpr_we = 1'b1;
                    alu_op = operation;
                    alu_b_imm = 1'b1;
                    case (form)
                        FORM_I5: imm = {27'b0, instr[14:10]};
                        FORM_U12: imm = {20'b0, instr[21:10]};
                        default: imm = immediate_s12;
                    endcase
                end
                FORM_LU20, FORM_PC20: begin
                    gpr_we = 1'b1;
                    alu_op = operation;
                    alu_a_pc = (form == FORM_PC20);
                    alu_b_imm = 1'b1;
                    imm = immediate_i20;
                end
                FORM_MDU: begin
                    use_a = 1'b1;
                    use_b = 1'b1;
                    gpr_we = 1'b1;
                    mdu_en = 1'b1;
                    mdu_op = operation[2:0];
                end
                FORM_MEM, FORM_ATOMIC: begin
                    use_a = 1'b1;
                    use_b = !`LA32_IS_LOAD(operation);
                    rb = instr[4:0];
                    gpr_we = `LA32_IS_LOAD(operation) || operation == `LA32_MEM_SC;
                    alu_b_imm = 1'b1;
                    imm = (form == FORM_ATOMIC) ? {{16{instr[23]}}, instr[23:10], 2'b0} : immediate_s12;
                    mem_op = operation;
                end
                FORM_SYSTEM: begin
                    sys_op = operation;
                    gpr_we = (operation == `LA32_SYS_CNT_LO) || (operation == `LA32_SYS_CNT_HI) ||
                             (operation == `LA32_SYS_CNT_ID);
                    if (operation == `LA32_SYS_CNT_ID)
                        rd = instr[9:5];
                end
                FORM_BR16: begin
                    use_a = 1'b1;
                    use_b = 1'b1;
                    rb = instr[4:0];
                    branch_op = operation;
                    imm = offset_16;
                end
                FORM_JIRL: begin
                    use_a = 1'b1;
                    gpr_we = 1'b1;
                    branch_op = operation;
                    imm = offset_16;
                end
                FORM_JUMP: begin
                    gpr_we = (operation == `LA32_BR_BL);
                    rd = gpr_we ? 5'd1 : 5'd0;
                    branch_op = operation;
                    imm = offset_26;
                end
                default: begin end
            endcase
        end
    end
endmodule

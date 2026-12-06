module la32_imem #(
    parameter [31:0] BASE_ADDR = 32'h1c000000,
    parameter integer WORDS = 1024,
    parameter INIT_FILE = ""
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        req_valid,
    output wire        req_ready,
    input  wire [31:0] req_addr,
    output wire        rsp_valid,
    output wire [31:0] rsp_instr
);
    function integer address_width;
        input integer depth;
        integer last;
        begin
            address_width = 1;
            last = depth - 1;
            while (last > 1) begin
                last = last >> 1;
                address_width = address_width + 1;
            end
        end
    endfunction

    localparam integer INDEX_WIDTH = address_width(WORDS);
    (* ram_style = "block" *) reg [31:0] words [0:WORDS-1];
    reg [31:0] read_word;
    reg response_pending;
    reg response_in_range;
    wire [31:0] offset = req_addr - BASE_ADDR;
    wire [29:0] word_index = offset[31:2];
    wire [INDEX_WIDTH-1:0] index = word_index[INDEX_WIDTH-1:0];
    wire in_range = (req_addr >= BASE_ADDR) && (req_addr[1:0] == 2'b00) &&
                    (word_index < WORDS);
    wire req_fire = req_valid && req_ready;

    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, words);
    end

    assign req_ready = !rst;
    assign rsp_valid = !rst && response_pending;
    // Keep fixed response timing for discarded speculative addresses as well.
    assign rsp_instr = response_in_range ? read_word : 32'b0;

    always @(posedge clk) begin
        response_pending <= req_fire;
        if (req_fire)
            response_in_range <= in_range;
    end

    always @(posedge clk) begin
        if (req_fire && in_range)
            read_word <= words[index];
    end

    // synthesis translate_off
    initial begin
        if (BASE_ADDR[1:0] != 2'b00 || WORDS < 1)
            $fatal(1, "IMEM requires a word-aligned base and at least one word");
    end
    // synthesis translate_on
endmodule

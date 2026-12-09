module la32_dmem #(
    parameter [31:0] BASE_ADDR = 32'h00000000,
    parameter integer WORDS = 1024,
    parameter INIT_FILE = "",
    parameter integer FETCH_PORT = 0
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        req_valid,
    output wire        req_ready,
    input  wire        req_we,
    input  wire [31:0] req_addr,
    input  wire [31:0] req_wdata,
    input  wire [3:0]  req_wstrb,
    output wire        rsp_valid,
    input  wire        rsp_ready,
    output wire [31:0] rsp_rdata,
    input  wire        fetch_valid,
    input  wire [31:0] fetch_addr,
    output wire        fetch_ready,
    output wire        fetch_rsp_valid,
    output wire [31:0] fetch_instr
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
    reg read_pending;
    reg response_in_range;
    wire [31:0] offset = req_addr - BASE_ADDR;
    wire [29:0] word_index = offset[31:2];
    wire [INDEX_WIDTH-1:0] index = word_index[INDEX_WIDTH-1:0];
    wire in_range = (req_addr >= BASE_ADDR) && (req_addr[1:0] == 2'b00) &&
                    (word_index < WORDS);
    wire req_fire = req_valid && req_ready;
    wire read_fire = req_fire && !req_we;
    wire write_fire = req_fire && req_we && in_range;

    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, words);
    end

    assign req_ready = !rst && !read_pending;
    assign rsp_valid = !rst && read_pending;
    assign rsp_rdata = response_in_range ? read_word : 32'b0;

    always @(posedge clk) begin
        if (rst)
            read_pending <= 1'b0;
        else if (read_fire)
            read_pending <= 1'b1;
        else if (rsp_valid && rsp_ready)
            read_pending <= 1'b0;

        if (read_fire)
            response_in_range <= in_range;
    end

    generate
        if (FETCH_PORT) begin : gen_fetch
            wire [31:0] fetch_offset = fetch_addr - BASE_ADDR;
            wire [29:0] fetch_word = fetch_offset[31:2];
            wire fetch_in_range = (fetch_addr >= BASE_ADDR) && (fetch_addr[1:0] == 2'b00) &&
                                  (fetch_word < WORDS);
            wire fetch_fire = fetch_valid && fetch_ready;
            reg fetch_pending;
            reg fetch_hit;
            reg [31:0] fetched_word;

            assign fetch_ready = !rst;
            assign fetch_rsp_valid = !rst && fetch_pending;
            assign fetch_instr = fetch_hit ? fetched_word : 32'd0;

            always @(posedge clk) begin
                fetch_pending <= fetch_fire;
                if (fetch_fire) begin
                    fetch_hit <= fetch_in_range;
                    if (fetch_in_range)
                        fetched_word <= words[fetch_word[INDEX_WIDTH-1:0]];
                end
            end
        end else begin : gen_data_only
            assign fetch_ready = 1'b0;
            assign fetch_rsp_valid = 1'b0;
            assign fetch_instr = 32'd0;
        end
    endgenerate

    always @(posedge clk) begin
        if (read_fire && in_range)
            read_word <= words[index];
        if (write_fire) begin
            if (req_wstrb[0]) words[index][7:0]   <= req_wdata[7:0];
            if (req_wstrb[1]) words[index][15:8]  <= req_wdata[15:8];
            if (req_wstrb[2]) words[index][23:16] <= req_wdata[23:16];
            if (req_wstrb[3]) words[index][31:24] <= req_wdata[31:24];
        end
    end

    // synthesis translate_off
    initial begin
        if (BASE_ADDR[1:0] != 2'b00 || WORDS < 1)
            $fatal(1, "DMEM requires a word-aligned base and at least one word");
    end

    always @(posedge clk) begin
        if (req_fire && !in_range)
            $fatal(1, "DMEM address %08h is unaligned or outside its window", req_addr);
    end
    // synthesis translate_on
endmodule

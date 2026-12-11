module ego1_top #(
    parameter integer ISA_LEVEL = 46,
    parameter integer FORWARD_EN = 1,
    parameter IMEM_INIT_FILE = "imem.hex",
    parameter DMEM_INIT_FILE = "dmem.hex",
    parameter integer RESET_HOLD_CYCLES = 1_000_000,
    parameter integer WATCHDOG_CYCLES = 100_000_000
) (
    input wire clk_100mhz,
    input wire reset_n,
    output wire led_run,
    output wire led_pass,
    output wire led_fail,
    output wire led_timeout
);
    localparam integer RESET_COUNT_WIDTH = RESET_HOLD_CYCLES > 1 ? $clog2(RESET_HOLD_CYCLES) : 1;
    localparam integer WATCHDOG_COUNT_WIDTH = WATCHDOG_CYCLES > 1 ? $clog2(WATCHDOG_CYCLES) : 1;
    localparam [31:0] PASS_SIGNATURE = 32'h0000_600d;
    localparam [1:0] RUNNING = 2'd0, PASSED = 2'd1, FAILED = 2'd2, TIMED_OUT = 2'd3;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *) reg [1:0] reset_sync = 2'b11;
    reg [RESET_COUNT_WIDTH-1:0] reset_count = 0;
    reg rst = 1'b1;

    // The configuration initializes reset asserted even with S6 released.
    // Pressing S6 captures reset asynchronously and starts the release delay again.
    always @(posedge clk_100mhz or negedge reset_n) begin
        if (!reset_n)
            reset_sync <= 2'b11;
        else
            reset_sync <= {reset_sync[0], 1'b0};
    end

    always @(posedge clk_100mhz) begin
        if (reset_sync[1]) begin
            reset_count <= 0;
            rst <= 1'b1;
        end else if (rst) begin
            if (reset_count == RESET_HOLD_CYCLES - 1)
                rst <= 1'b0;
            else
                reset_count <= reset_count + 1'b1;
        end
    end

    wire signature_valid;
    wire [31:0] signature_value;

    la32_soc #(
        .ISA_LEVEL(ISA_LEVEL),
        .FORWARD_EN(FORWARD_EN),
        .IMEM_INIT_FILE(IMEM_INIT_FILE),
        .DMEM_INIT_FILE(DMEM_INIT_FILE)
    ) soc (
        .clk(clk_100mhz),
        .rst(rst),
        .signature_valid(signature_valid),
        .signature_value(signature_value)
    );

    reg [1:0] status;
    reg [WATCHDOG_COUNT_WIDTH-1:0] watchdog_count;

    always @(posedge clk_100mhz) begin
        if (rst) begin
            status <= RUNNING;
            watchdog_count <= 0;
        end else if (status == RUNNING) begin
            if (signature_valid)
                status <= signature_value == PASS_SIGNATURE ? PASSED : FAILED;
            else if (watchdog_count == WATCHDOG_CYCLES - 1)
                status <= TIMED_OUT;
            else
                watchdog_count <= watchdog_count + 1'b1;
        end
    end

    assign led_run     = !rst && (status == RUNNING);
    assign led_pass    = !rst && (status == PASSED);
    assign led_fail    = !rst && (status == FAILED);
    assign led_timeout = !rst && (status == TIMED_OUT);

    // synthesis translate_off
    initial begin
        if (RESET_HOLD_CYCLES < 1 || WATCHDOG_CYCLES < 1)
            $fatal(1, "Reset hold and watchdog must each last at least one cycle");
    end
    // synthesis translate_on
endmodule

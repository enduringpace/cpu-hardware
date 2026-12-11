`timescale 1ns/1ps

module tb_ego1 #(
    parameter integer ISA_LEVEL = 46,
    parameter integer FORWARD_EN = 1,
    parameter integer WATCHDOG_CYCLES = 30_000,
    parameter [3:0] EXPECTED_LEDS = 4'b0010
);
    localparam integer RESET_HOLD_CYCLES = 4;
    localparam [3:0] LEDS_OFF = 4'b0000, LEDS_RUNNING = 4'b0001;
    reg clk = 1'b0;
    reg reset_n = 1'b1;
    always #5 clk = !clk;

    wire [3:0] leds;
    ego1_top #(
        .ISA_LEVEL(ISA_LEVEL),
        .FORWARD_EN(FORWARD_EN),
        .RESET_HOLD_CYCLES(RESET_HOLD_CYCLES),
        .WATCHDOG_CYCLES(WATCHDOG_CYCLES)
    ) dut (
        .clk_100mhz(clk),
        .reset_n(reset_n),
        .led_run(leds[0]),
        .led_pass(leds[1]),
        .led_fail(leds[2]),
        .led_timeout(leds[3])
    );

    task check_start_and_result;
        begin
            repeat (RESET_HOLD_CYCLES) begin
                @(negedge clk);
                if (leds !== LEDS_OFF)
                    $fatal(1, "LEDs exited reset before the hold time elapsed: %b", leds);
            end
            while (leds === LEDS_OFF)
                @(negedge clk);
            if (leds !== LEDS_RUNNING)
                $fatal(1, "CPU must begin in RUN: LEDs %b", leds);

            while (leds === LEDS_RUNNING)
                @(negedge clk);
            repeat (12) begin
                if (leds !== EXPECTED_LEDS)
                    $fatal(1, "Expected stable LEDs %b, observed %b", EXPECTED_LEDS, leds);
                @(negedge clk);
            end
        end
    endtask

    initial begin
        check_start_and_result();
        #2 reset_n = 1'b0;
        repeat (3) @(negedge clk);
        if (leds !== LEDS_OFF)
            $fatal(1, "S6 must clear the prior result: LEDs %b", leds);
        #2 reset_n = 1'b1;
        check_start_and_result();
        $display("TB_PASS ego1 startup and S6 restart, LEDs=%b", leds);
        $finish;
    end

    initial begin
        repeat (2 * WATCHDOG_CYCLES + 64) @(posedge clk);
        $fatal(1, "EGO1 board simulation did not finish, LEDs=%b", leds);
    end
endmodule

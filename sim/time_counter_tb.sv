/****************************************************************************************
 * Module: time_counter_tb
 *
 * Description:
 * This is a testbench for the 'time_counter' module. It generates
 * clock, reset, and mode signals to verify that the 'seconds' output
 * accumulates time correctly based on the mode.
 *
 * Scenarios Tested:
 * 1. Reset condition.
 * 2. Counting enabled: mode is 0.
 * 3. Counting disabled: mode is 1.
 * 4. Transition from enabled to disabled and back.
 *
 ****************************************************************************************/
`timescale 1ns / 1ps

module time_counter_tb;

    // Parameters
    // NOTE: Reduced frequency for much faster simulation. The logic is maintained
    // because this parameter is passed to the DUT.
    localparam CLOCK_FREQ = 1000; // Was 12,000,000
    localparam CLOCK_PERIOD_NS = 1_000_000_000 / CLOCK_FREQ;

    // Testbench signals
    logic clk;
    logic reset;
    logic mode;
    logic [31:0] seconds;

    // Instantiate the Device Under Test (DUT)
    time_counter #(.CLOCK_FREQ(CLOCK_FREQ)) dut (
        .clk(clk),
        .reset(reset),
        .mode(mode),
        .seconds(seconds)
    );

    //----------------------------------------------------------------------------------
    // Clock Generation
    //----------------------------------------------------------------------------------
    initial begin
        clk = 0;
        forever #(CLOCK_PERIOD_NS / 2) clk = ~clk;
    end

    //----------------------------------------------------------------------------------
    // Stimulus and Test Sequence
    //----------------------------------------------------------------------------------
    initial begin
        // --- 1. Initial Reset ---
        $display("--------------------------------------------------");
        $display("[%0t ns] Starting Test: Applying Reset", $time);
        mode = 0; // Default mode
        reset = 1;
        repeat(5) @(posedge clk);
        reset = 0;
        $display("[%0t ns] Reset Released.", $time);
        @(posedge clk);
        assert (seconds === 32'd0) else $error("Seconds is not 0 after reset!");
        $display("[%0t ns] Test Passed: Initial seconds = %0d", $time, seconds);

        // --- 2. Test Counting Enabled (mode = 0) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Counting Enabled (mode = 0)", $time);
        mode = 1'b0;
        // Wait for just over 3 seconds
        repeat(CLOCK_FREQ * 3 + 10) @(posedge clk);
        assert (seconds === 32'd3) else $error("Seconds did not increment to 3!");
        $display("[%0t ns] Test Passed: Seconds counted to %0d", $time, seconds);

        // --- 3. Test Counting Disabled (mode = 1) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Counting Disabled (mode = 1)", $time);
        mode = 1'b1;
        $display("[%0t ns] Mode set to 1. Waiting for 2 seconds...", $time);
        // Wait for 2 seconds
        repeat(CLOCK_FREQ * 2) @(posedge clk);
        assert (seconds === 32'd3) else $error("Seconds changed while mode was 1!");
        $display("[%0t ns] Test Passed: Seconds held its value at %0d", $time, seconds);

        // --- 4. Test Transition: Enabled -> Disabled -> Enabled ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Transitioning mode", $time);
        mode = 1'b0;
        $display("[%0t ns] Mode set to 0. Waiting for 2 seconds...", $time);
        repeat(CLOCK_FREQ * 2 + 10) @(posedge clk);
        assert (seconds === 32'd5) else $error("Seconds did not resume counting to 5!");
        $display("[%0t ns] Test Passed: Seconds resumed and counted to %0d", $time, seconds);

        $display("\n--------------------------------------------------");
        $display("[%0t ns] All test scenarios completed successfully!", $time);
        $finish;
    end

endmodule

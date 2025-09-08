/****************************************************************************************
 * Module: distance_counter_tb
 *
 * Description:
 * This is a testbench for the 'distance_counter' module. It generates
 * clock, reset, pulse, and mode signals to verify that the 'meters' output
 * accumulates distance correctly based on the mode.
 *
 * Scenarios Tested:
 * 1. Reset condition.
 * 2. Counting disabled: Pulses arrive while mode is 0.
 * 3. Counting enabled: Pulses arrive while mode is 1.
 * 4. Transition from enabled to disabled while counting.
 *
 ****************************************************************************************/
`timescale 1ns / 1ps

module distance_counter_tb;

    // Parameters for simulation speed
    localparam CLOCK_PERIOD_NS = 10; // 100 MHz clock

    // Testbench signals
    logic clk;
    logic reset;
    logic pulse_in;
    logic mode;
    logic [31:0] meters;

    // Instantiate the Device Under Test (DUT)
    distance_counter dut (
        .clk(clk),
        .reset(reset),
        .pulse_in(pulse_in),
        .mode(mode),
        .meters(meters)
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
        pulse_in = 0;
        mode = 0;
        reset = 1;
        repeat(5) @(posedge clk);
        reset = 0;
        $display("[%0t ns] Reset Released.", $time);
        @(posedge clk);
        assert (meters === 32'd0) else $error("Meters is not 0 after reset!");
        $display("[%0t ns] Test Passed: Initial meters = %0d", $time, meters);

        // --- 2. Test Counting Disabled (mode = 0) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Counting Disabled (mode = 0)", $time);
        mode = 1'b0;
        for (int i = 0; i < 3; i++) begin
            generate_pulse(10); // Generate 3 pulses
        end
        assert (meters === 32'd0) else $error("Meters incremented while mode was 0!");
        $display("[%0t ns] Test Passed: Meters did not change. meters = %0d", $time, meters);

        // --- 3. Test Counting Enabled (mode = 1) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Counting Enabled (mode = 1)", $time);
        mode = 1'b1;
        for (int i = 0; i < 4; i++) begin
            generate_pulse(10); // Generate 4 pulses
        end
        assert (meters === 32'd8) else $error("Meters did not increment correctly!");
        $display("[%0t ns] Test Passed: Meters incremented correctly. meters = %0d", $time, meters);

        // --- 4. Test Transition: Enabled to Disabled ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Transition from Enabled to Disabled", $time);
        $display("[%0t ns] Generating 2 pulses with mode = 1...", $time);
        mode = 1'b1;
        generate_pulse(10);
        generate_pulse(10);
        assert (meters === 32'd12) else $error("Meters did not reach 12!");
        $display("[%0t ns] Meters is now %0d. Switching mode to 0.", $time, meters);
        mode = 1'b0;
        $display("[%0t ns] Generating 3 pulses with mode = 0...", $time);
        for (int i = 0; i < 3; i++) begin
            generate_pulse(10);
        end
        assert (meters === 32'd12) else $error("Meters changed value after mode was set to 0!");
        $display("[%0t ns] Test Passed: Meters held its value correctly. meters = %0d", $time, meters);


        $display("\n--------------------------------------------------");
        $display("[%0t ns] All test scenarios completed successfully!", $time);
        $finish;
    end

    // Task to generate a single pulse after a specific number of clock cycles
    task generate_pulse(input int delay_cycles);
        repeat(delay_cycles) @(posedge clk);
        pulse_in = 1;
        @(posedge clk);
        pulse_in = 0;
        @(posedge clk);
    endtask

endmodule

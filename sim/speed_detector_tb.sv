/****************************************************************************************
 * Module: wheel_speed_mode_detector_tb
 *
 * Description:
 * This is a testbench for the 'wheel_speed_mode_detector' module. It generates
 * clock, reset, and pulse signals to simulate various speed conditions and verify
 * that the 'mode' output behaves correctly.
 *
 * Scenarios Tested:
 * 1. Reset condition.
 * 2. Speed > 2 m/s (Fast pulses, should result in Distance Counting Mode).
 * 3. Speed <= 2 m/s (Slow pulses, should result in Time Counting Mode).
 * 4. Timeout: Simulates the car slowing to a stop (no pulses for > 1s).
 * 5. Transition from fast to slow speed.
 * 6. Transition from slow to fast speed.
 *
 ****************************************************************************************/
`timescale 1ns / 1ps

module wheel_speed_mode_detector_tb;

    // Parameters
    // NOTE: Reduced frequency for much faster simulation. The logic is maintained
    // because this parameter is passed to the DUT.
    localparam CLOCK_FREQ = 1000; // Was 12,000,000
    localparam CLOCK_PERIOD_NS = 1_000_000_000 / CLOCK_FREQ; // Calculate period in ns for the clock generator

    // Testbench signals
    logic clk;
    logic reset;
    logic pulse_in;
    logic mode;

    // Instantiate the Device Under Test (DUT), overriding its clock frequency
    // parameter with the one defined in this testbench for faster simulation.
    wheel_speed_mode_detector #(.CLOCK_FREQ(CLOCK_FREQ)) dut (
        .clk(clk),
        .reset(reset),
        .pulse_in(pulse_in),
        .mode(mode)
    );

    //----------------------------------------------------------------------------------
    // Clock Generation
    //----------------------------------------------------------------------------------
    // Generate a clock based on the CLOCK_FREQ parameter
    initial begin
        clk = 0;
        forever #(CLOCK_PERIOD_NS / 2) clk = ~clk;
    end

    //----------------------------------------------------------------------------------
    // Stimulus and Test Sequence
    //----------------------------------------------------------------------------------
    initial begin
      	$dumpfile("dump.vcd"); $dumpvars;
        // --- 1. Initial Reset ---
        $display("--------------------------------------------------");
        $display("[%0t ns] Starting Test: Applying Reset", $time);
        pulse_in = 0;
        reset = 1;
        repeat(5) @(posedge clk);
        reset = 0;
        $display("[%0t ns] Reset Released. Default mode should be 0 (Time Counting).", $time);
        @(posedge clk);
        assert (mode === 1'b0) else $error("Mode is not 0 after reset!");

        // --- 2. Test Fast Pulses (Speed > 2 m/s) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Fast Pulses (Speed > 2 m/s)", $time);
        // Generate a pulse every 0.5 seconds (0.5 * CLOCK_FREQ cycles) -> 4 m/s
        for (int i = 0; i < 3; i++) begin
            generate_pulse(CLOCK_FREQ / 2); // 0.5s period
        end
        assert (mode === 1'b1) else $error("Mode did not switch to 1 for fast pulses!");
        $display("[%0t ns] Test Passed: Mode is 1 (Distance Counting)", $time);

        // --- 3. Test Slow Pulses (Speed <= 2 m/s) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Slow Pulses (Speed <= 2 m/s)", $time);
        // Generate a pulse every 1.5 seconds (1.5 * CLOCK_FREQ cycles) -> ~1.33 m/s
        for (int i = 0; i < 3; i++) begin
            generate_pulse(CLOCK_FREQ * 3 / 2); // 1.5s period
        end
        assert (mode === 1'b0) else $error("Mode did not switch to 0 for slow pulses!");
        $display("[%0t ns] Test Passed: Mode is 0 (Time Counting)", $time);

        // --- 4. Test Timeout (Car stops) ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Timeout (No pulses for > 1s)", $time);
        generate_pulse(10); // Generate one quick pulse to start
        $display("[%0t ns] Pulse generated. Waiting for timeout...", $time);
        // Wait for 2 seconds
        #(2 * 1_000_000_000); // 2 seconds in ns
        assert (mode === 1'b0) else $error("Mode did not switch to 0 after timeout!");
        $display("[%0t ns] Test Passed: Mode switched to 0 (Time Counting) after timeout", $time);

        // --- 5. Test Transition: Fast to Slow ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Transition from Fast to Slow", $time);
        generate_pulse(CLOCK_FREQ / 2); // Fast pulse
        assert (mode === 1'b1) else $error("Mode should be 1 after fast pulse");
        $display("[%0t ns] Mode is 1 after fast pulse.", $time);
        generate_pulse(CLOCK_FREQ * 3 / 2); // Slow pulse
        assert (mode === 1'b0) else $error("Mode did not switch to 0 after slow pulse");
        $display("[%0t ns] Test Passed: Mode transitioned to 0.", $time);

        // --- 6. Test Transition: Slow to Fast ---
        $display("\n--------------------------------------------------");
        $display("[%0t ns] Test Scenario: Transition from Slow to Fast", $time);
        generate_pulse(CLOCK_FREQ * 3 / 2); // Slow pulse
        assert (mode === 1'b0) else $error("Mode should be 0 after slow pulse");
        $display("[%0t ns] Mode is 0 after slow pulse.", $time);
        generate_pulse(CLOCK_FREQ / 2); // Fast pulse
        assert (mode === 1'b1) else $error("Mode did not switch to 1 after fast pulse");
        $display("[%0t ns] Test Passed: Mode transitioned to 1.", $time);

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
        $display("[%0t ns] Generated a pulse after %0d cycles.", $time, delay_cycles);
    endtask

    //----------------------------------------------------------------------------------
    // Monitoring
    //----------------------------------------------------------------------------------
    // Display changes in signals for debugging - Commented out to reduce log spam
    /* initial begin
        $monitor("[%0t ns] clk=%b, reset=%b, pulse_in=%b, mode=%b, counter=%d",
                 $time, clk, reset, pulse_in, mode, dut.counter);
    end */

endmodule


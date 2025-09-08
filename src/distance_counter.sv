/****************************************************************************************
 * Module: distance_counter
 *
 * Description:
 * This module accumulates distance based on input pulses. It only increments the
 * distance when the 'mode' input is high (1'b1), indicating that the system is
 * in distance-counting mode. Each pulse represents 2 meters.
 *
 * Ports:
 * - clk: System clock input.
 * - reset: Active-high asynchronous reset.
 * - pulse_in: A pulse indicating 2 meters of travel.
 * - mode: An input signal to enable/disable counting.
 * - 1'b1: Counting is enabled.
 * - 1'b0: Counting is disabled; 'meters' holds its value.
 * - meters: Output register storing the accumulated distance in meters.
 *
 ****************************************************************************************/
module distance_counter (
    input  logic clk,
    input  logic reset,
    input  logic pulse_in,
    input  logic mode,
    output logic [31:0] meters
);

    // Internal signal for rising-edge detection
    logic prev_pulse;

    // Behavioral logic for counting distance
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            // Reset state variables
            meters <= 32'd0;
            prev_pulse <= 1'b0;
        end else begin
            // Capture previous pulse state for edge detection
            prev_pulse <= pulse_in;

            // On a rising edge of pulse_in AND when in the correct mode, increment meters.
            if (pulse_in && !prev_pulse && mode == 1'b1) begin
                meters <= meters + 2;
            end
            // Otherwise, 'meters' holds its value automatically in a clocked block.
        end
    end

endmodule

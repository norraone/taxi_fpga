/****************************************************************************************
 * Module: time_counter
 *
 * Description:
 * This module counts elapsed seconds. It only increments the count when the 'mode'
 * input is low (1'b0), indicating the system is in time-counting mode. When mode
 * is high, the counter holds its value.
 *
 * Parameters:
 * - CLOCK_FREQ: The system clock frequency in Hz. Default is 12 MHz.
 *
 * Ports:
 * - clk: System clock input.
 * - reset: Active-high asynchronous reset.
 * - mode: An input signal to enable/disable counting.
 * - 1'b0: Counting is enabled.
 * - 1'b1: Counting is disabled; 'seconds' holds its value.
 * - seconds: Output register storing the accumulated time in seconds.
 *
 ****************************************************************************************/
module time_counter
  #(parameter CLOCK_FREQ = 12_000_000)
   (
     input  logic clk,
     input  logic reset,
     input  logic mode,
     output logic [31:0] seconds
   );

  // Internal counter for clock cycles, up to one second's worth
  logic [31:0] cycle_counter;

  // Behavioral logic for counting time
  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
    begin
      // Reset state variables
      seconds <= 32'd0;
      cycle_counter <= 32'd0;
    end
    else
    begin
      // Only count if mode is 0 (Time Counting Mode)
      if (mode == 1'b0)
      begin
        if (cycle_counter == CLOCK_FREQ - 1)
        begin
          // One second has elapsed
          seconds <= seconds + 1;
          cycle_counter <= 32'd0; // Reset for the next second
        end
        else
        begin
          // Not a full second yet, just keep counting cycles
          cycle_counter <= cycle_counter + 1;
        end
      end
      else
      begin
        // If mode is not 0, reset the cycle_counter so we start fresh
        // when we re-enter time counting mode.
        cycle_counter <= 32'd0;
      end
    end
  end

endmodule

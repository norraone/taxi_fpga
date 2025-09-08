/****************************************************************************************
 * Module: fare_calculator
 *
 * Description:
 * This module calculates a travel fare based on accumulated distance ('meters')
 * and time ('seconds'). The output is registered for stable downstream use.
 *
 * Fare Rules:
 * - Base Fare: 9 (applied if meters or seconds > 0)
 * - Before 3km, only count distance, display the base fare.
 * - Distance Fare: 0.1 for every 50 meters, less than 0.1 does not count.
 * - Time Fare: 0.1 for every 10 seconds, less than 10 seconds does not count.
 * - Minimum fare is 0.1.
 *
 * Ports:
 * - clk: System clock input (12MHz specified, but logic is clock-agnostic).
 * - reset: Active-high asynchronous reset.
 * - meters: Input for total distance traveled.
 * - seconds: Input for total time spent in time-counting mode.
 * - fare: Output register storing the calculated total fare.
 *
 ****************************************************************************************/
module fare_calculator (
    input  logic clk,
    input  logic reset,
    input  logic [31:0] meters,
    input  logic [31:0] seconds,
    output logic [31:0] fare
);

    // Internal wire to hold the result of the combinational calculation
    logic [31:0] next_fare;

    //----------------------------------------------------------------------------------
    // Combinational Logic Block
    // Calculates the fare based on current inputs.
    //----------------------------------------------------------------------------------
    always_comb begin
        if (meters == 0 && seconds == 0) begin
            // If the trip hasn't started, the fare is zero.
            next_fare = 32'd0;
        end else begin
            // Calculate the three components of the fare
            logic [31:0] base_fare_comp     = 100;
            logic [31:0] distance_fare_comp = (meters / 10) * 2;
            logic [31:0] time_fare_comp     = (seconds / 5) * 1;

            // The total fare is the sum of all components
            next_fare = base_fare_comp + distance_fare_comp + time_fare_comp;
        end
    end

    //----------------------------------------------------------------------------------
    // Sequential Logic Block
    // Registers the calculated fare on the clock edge for a stable output.
    //----------------------------------------------------------------------------------
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            fare <= 32'd0;
        end else begin
            fare <= next_fare;
        end
    end

endmodule

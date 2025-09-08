/****************************************************************************************
 * @Top Module: taxi_meter
 *
 * @Description:
 * 这是出租车计价器的完整顶层模块。此版本遵循您的要求，使用单一的 'mode' 信号
 * 来控制距离和时间计数器，以保持接口的一致性。
 *
 * @Logic for 'mode' signal:
 * - mode = 1'b1: 距离计数模式 (Distance Counting)
 * - mode = 1'b0: 时间计数模式 (Time Counting)
 *
 ****************************************************************************************/
module taxi_meter
#(parameter CLOCK_FREQ = 12_000_000)
(
    input  logic clk,
    input  logic reset,
    input  logic pulse,
    output logic [31:0] fare
);

    // FSM 状态定义
    typedef enum logic [1:0] {
        IDLE,
        STARTING_FARE,
        NORMAL_FARE
    } state_t;

    state_t current_state, next_state;

    // 内部信号
    logic speed_mode;       // 来自速度检测器的原始模式信号
    logic counters_mode;    // FSM 生成的、用于控制计数器的最终模式信号
    logic [31:0] meters_internal;
    logic [31:0] seconds_internal;
    logic pulse_edge;

    //----------------------------------------------------------------------------------
    // 1. 速度模式检测器实例化
    //----------------------------------------------------------------------------------
    wheel_speed_mode_detector #(.CLOCK_FREQ(CLOCK_FREQ)) speed_detector_inst (
        .clk(clk),
        .reset(reset),
        .pulse_in(pulse),
        .mode(speed_mode)
    );

    //----------------------------------------------------------------------------------
    // 2. 距离计数器实例化
    //    当 mode 为 1 时计数
    //----------------------------------------------------------------------------------
    distance_counter distance_counter_inst (
        .clk(clk),
        .reset(reset || (current_state == IDLE)),
        .pulse_in(pulse_edge),
        .mode(counters_mode),
        .meters(meters_internal)
    );

    //----------------------------------------------------------------------------------
    // 3. 时间计数器实例化
    //    当 mode 为 0 时计数
    //----------------------------------------------------------------------------------
    time_counter #(.CLOCK_FREQ(CLOCK_FREQ)) time_counter_inst (
        .clk(clk),
        .reset(reset || (current_state == IDLE)),
        .mode(counters_mode),
        .seconds(seconds_internal)
    );

    //----------------------------------------------------------------------------------
    // 4. 费用计算器实例化
    //----------------------------------------------------------------------------------
    fare_calculator fare_calculator_inst (
        .clk(clk),
        .reset(reset),
        .meters(meters_internal),
        .seconds(seconds_internal),
        .fare(fare)
    );

    // --- FSM 控制逻辑 ---

    logic pulse_dly;
    always_ff @(posedge clk or posedge reset) begin
        if(reset) pulse_dly <= 1'b0;
        else      pulse_dly <= pulse;
    end
    assign pulse_edge = pulse && !pulse_dly;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) current_state <= IDLE;
        else       current_state <= next_state;
    end

    // 核心逻辑: 根据状态生成唯一的 'counters_mode' 信号
    always_comb begin
        next_state = current_state;
        counters_mode = 1'b0; // 默认设为时间模式，这样距离计数器默认不工作

        case (current_state)
            IDLE: begin
                // 计数器处于复位状态，mode 值不影响结果
                if (pulse_edge) begin
                    next_state = STARTING_FARE;
                end
            end

            STARTING_FARE: begin
                // 在起步价阶段，强制为距离计数模式
                counters_mode = 1'b1;
                if (meters_internal >= 3000) begin
                    next_state = NORMAL_FARE;
                end
            end

            NORMAL_FARE: begin
                // 在正常计价阶段，模式直接由速度检测器决定
                counters_mode = speed_mode;
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end

endmodule


// ====================================================================================
// ========================== Sub-Module Definitions ==================================
// ====================================================================================

/****************************************************************************************
 * @Module: wheel_speed_mode_detector (Unchanged)
 ****************************************************************************************/
module wheel_speed_mode_detector
#(parameter CLOCK_FREQ = 12_000_000)
(
    input  logic clk,
    input  logic reset,
    input  logic pulse_in,
    output logic mode
);
    localparam TIME_THRESHOLD_CYCLES = CLOCK_FREQ;
    logic [31:0] counter;
    logic pulse_in_dly;
    logic pulse_posedge;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) pulse_in_dly <= 1'b0;
        else       pulse_in_dly <= pulse_in;
    end

    assign pulse_posedge = pulse_in && !pulse_in_dly;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            counter <= 32'd0;
            mode    <= 1'b0;
        end else if (pulse_posedge) begin
            if (counter < TIME_THRESHOLD_CYCLES) mode <= 1'b1;
            else                                 mode <= 1'b0;
            counter <= 32'd0;
        end else begin
            if (counter >= TIME_THRESHOLD_CYCLES) begin
                mode <= 1'b0;
                counter <= TIME_THRESHOLD_CYCLES;
            end else begin
                counter <= counter + 1;
            end
        end
    end
endmodule


/****************************************************************************************
 * @Module: distance_counter (Original Version)
 ****************************************************************************************/
module distance_counter (
    input  logic clk,
    input  logic reset,
    input  logic pulse_in,
    input  logic mode,
    output logic [31:0] meters
);
    logic prev_pulse;
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            meters <= 32'd0;
            prev_pulse <= 1'b0;
        end else begin
            prev_pulse <= pulse_in;
            if (pulse_in && !prev_pulse && mode == 1'b1) begin
                meters <= meters + 2;
            end
        end
    end
endmodule


/****************************************************************************************
 * @Module: time_counter (Original Version)
 ****************************************************************************************/
module time_counter
#(parameter CLOCK_FREQ = 12_000_000)
(
    input  logic clk,
    input  logic reset,
    input  logic mode,
    output logic [31:0] seconds
);
    logic [31:0] cycle_counter;
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            seconds <= 32'd0;
            cycle_counter <= 32'd0;
        end else begin
            if (mode == 1'b0) begin // Counts when mode is 0
                if (cycle_counter == CLOCK_FREQ - 1) begin
                    seconds <= seconds + 1;
                    cycle_counter <= 32'd0;
                end else begin
                    cycle_counter <= cycle_counter + 1;
                end
            end else begin
                cycle_counter <= 32'd0;
            end
        end
    end
endmodule


/****************************************************************************************
 * @Module: fare_calculator (Unchanged)
 ****************************************************************************************/
module fare_calculator (
    input  logic clk,
    input  logic reset,
    input  logic [31:0] meters,
    input  logic [31:0] seconds,
    output logic [31:0] fare
);
    logic [31:0] next_fare;
    always_comb begin
        if (meters == 0 && seconds == 0) begin
            next_fare = 32'd0;
        end else begin
            logic [31:0] base_fare_comp     = 100;
            logic [31:0] distance_fare_comp = (meters / 10) * 2;
            logic [31:0] time_fare_comp     = (seconds / 5) * 1;
            next_fare = base_fare_comp + distance_fare_comp + time_fare_comp;
        end
    end

    always_ff @(posedge clk or posedge reset) begin
        if (reset) fare <= 32'd0;
        else       fare <= next_fare;
    end
endmodule
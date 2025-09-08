/****************************************************************************************
 * @File: taxi_meter_improved.sv
 * @Description:
 * 这是出租车计价器的改进版本。此版本主要解决了两个关键的实现问题：
 * 1.  增加了一个脉冲调节模块 (pulse_conditioner) 来对输入信号进行消抖，
 * 使其对物理按键等真实信号源有更好的鲁棒性。
 * 2.  修正了费用计算器 (fare_calculator) 的逻辑，使用“向上取整”的方式来
 * 计算超额里程和时间的费用，而不是直接截断，以确保计费的精确性。
 *
 * 核心功能 (自动速度检测、FSM状态机) 保持不变。
 *
 * @Version Update:
 * - 为 `wheel_speed_mode_detector`, `distance_counter`, `time_counter` 添加了 'en' 端口。
 * - fare_calculator 模块的计费逻辑现在由FSM状态严格驱动。
 * - fare_calculator 使用定点算术处理小数费用。
 ****************************************************************************************/
module taxi_meter
  #(parameter CLOCK_FREQ = 12_000_000)
   (
     input  logic clk,
     input  logic reset,
     input  logic pulse, // 来自外部的、可能有抖动的原始脉冲信号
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
  logic speed_mode;
  //logic counters_mode;
  logic [31:0] meters_internal;
  logic [31:0] seconds_internal;
  logic clean_pulse_event; // 经过消抖处理后的干净脉冲事件

  // 使能信号，用于控制子模块的运行
  logic en_speed_detector;
  logic en_dist_counter;
  logic en_time_counter;


  logic time_billing_active; // <-- 新增: 传递给 time_counter 的新信号


  //----------------------------------------------------------------------------------
  // 1. 脉冲信号调节器 (消抖)
  //----------------------------------------------------------------------------------
  pulse_conditioner #(.CLOCK_FREQ(CLOCK_FREQ)) pulse_conditioner_inst (
                      .clk(clk),
                      .reset(reset),
                      .raw_pulse_in(pulse),
                      .pulse_event(clean_pulse_event)
                    );

  //----------------------------------------------------------------------------------
  // 2. 速度模式检测器
  //----------------------------------------------------------------------------------
  wheel_speed_mode_detector #(.CLOCK_FREQ(CLOCK_FREQ)) speed_detector_inst (
                              .clk(clk),
                              .reset(reset),
                              .pulse_in(pulse),
                              .en(en_speed_detector),
                              .mode(speed_mode)
                            );

//----------------------------------------------------------------------------------
// 3. 距离计数器
//----------------------------------------------------------------------------------
distance_counter distance_counter_inst (
                   .clk(clk),
                   .reset(reset || (current_state == IDLE)),
                   .pulse_in(clean_pulse_event),
                   .mode(speed_mode), // <--- FIX: Directly driven by speed_mode
                   .en(en_dist_counter),
                   .meters(meters_internal)
                 );

// ----------------------------------------------------------------------------------
// 4. 时间计数器 (已迭代)
// ----------------------------------------------------------------------------------
time_counter #(.CLOCK_FREQ(CLOCK_FREQ)) time_counter_inst (
               .clk(clk),
               .reset(reset || (current_state == IDLE)),
               // .mode(counters_mode), // <--- FIX: Port removed from instance
               .en(en_time_counter),
               .billable_mode(time_billing_active),
               .seconds(seconds_internal)
             );

  //----------------------------------------------------------------------------------
  // 5. 费用计算器 (已更新为状态驱动逻辑)
  //----------------------------------------------------------------------------------
  fare_calculator fare_calculator_inst (
                    .clk(clk),
                    .reset(reset),
                    .meters(meters_internal),
                    .seconds(seconds_internal),
                    .state(current_state), // <-- 传递当前状态
                    .fare(fare)
                  );

  //----------------------------------------------------------------------------------
  // 6. FSM 控制逻辑
  //----------------------------------------------------------------------------------
  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
      current_state <= IDLE;
    else
      current_state <= next_state;
  end

  // FSM 输出逻辑: 控制 counters_mode 和子模块使能信号
  // 在 `always_comb` 块中修改 FSM 输出逻辑
always_comb
begin
    next_state = current_state;

    // --- 使能信号逻辑 (修正) ---
    // FIX: The speed detector MUST be enabled whenever the trip is active,
    // not just in the NORMAL_FARE state. This breaks the deadlock.
    en_speed_detector = (current_state == STARTING_FARE) || (current_state == NORMAL_FARE);
    en_dist_counter   = (current_state == STARTING_FARE) || (current_state == NORMAL_FARE);
    en_time_counter   = (current_state == STARTING_FARE) || (current_state == NORMAL_FARE);

    // --- 计费模式逻辑 (此部分逻辑已正确) ---
    time_billing_active = (current_state == NORMAL_FARE) && (speed_mode == 1'b0);

    case (current_state)
      IDLE:
      begin
        if (clean_pulse_event)
        begin
          next_state = STARTING_FARE;
        end
      end
      STARTING_FARE:
      begin
        if (meters_internal >= 3000)
        begin
          next_state = NORMAL_FARE;
        end
      end
      NORMAL_FARE:
      begin
        // No combinational logic needed here.
        // Billing mode is handled automatically by the signals above.
      end
      default:
      begin
        next_state = IDLE;
      end
    endcase
end
endmodule // <--- FIX: The endmodule for taxi_meter goes HERE, before sub-module definitions.


// ====================================================================================
// ========================== Sub-Module Definitions ==================================
// ====================================================================================

/****************************************************************************************
 * @Module: pulse_conditioner
 ****************************************************************************************/
module pulse_conditioner
  #(parameter CLOCK_FREQ = 12_000_000, parameter DEBOUNCE_MS = 20)
   (
     input  logic clk,
     input  logic reset,
     input  logic raw_pulse_in,
     output logic pulse_event
   );
  localparam CNT_MAX = (CLOCK_FREQ / 1000) * DEBOUNCE_MS;
  logic [31:0] cnt;
  logic stable_high_flag;
  logic stable_high_flag_dly;

  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
    begin
      cnt <= 32'd0;
      stable_high_flag <= 1'b0;
    end
    else if (raw_pulse_in)
    begin
      if (cnt < CNT_MAX)
      begin
        cnt <= cnt + 1;
      end
      else
      begin
        stable_high_flag <= 1'b1;
      end
    end
    else
    begin
      cnt <= 32'd0;
      stable_high_flag <= 1'b0;
    end
  end

  always_ff @(posedge clk or posedge reset)
  begin
    if(reset)
      stable_high_flag_dly <= 1'b0;
    else
      stable_high_flag_dly <= stable_high_flag;
  end

  assign pulse_event = stable_high_flag && !stable_high_flag_dly;
endmodule


/****************************************************************************************
 * @Module: fare_calculator (Definitive Final Version)
 * @Description: This version definitively separates distance and time fare.
 * Time fare is calculated based on the total accumulated billable seconds.
 * Distance fare is calculated based on total meters travelled. The FSM and
 * upstream modules ensure these are counted under the correct conditions.
 ****************************************************************************************/
module fare_calculator (
    input  logic clk,
    input  logic reset,
    input  logic [31:0] meters,
    input  logic [31:0] seconds, // Represents total accumulated billable seconds
    input  logic [1:0]  state,
    output logic [31:0] fare
  );
  localparam IDLE          = 2'b00;
  localparam STARTING_FARE = 2'b01;
  localparam NORMAL_FARE   = 2'b10;

  localparam BASE_FARE_SCALED       = 90;
  localparam STARTING_METERS        = 3000;
  localparam DIST_UNIT              = 50;
  localparam DIST_FEE_SCALED        = 2;
  localparam TIME_UNIT              = 1;
  localparam TIME_FEE_SCALED        = 20;

  logic [31:0] next_fare;

  always_comb
  begin
    logic [31:0] extra_meters;
    logic [31:0] distance_fare_comp;
    logic [31:0] time_fare_comp;

    next_fare = 32'd0;

    case (state)
      IDLE:
      begin
        next_fare = 32'd0;
      end
      STARTING_FARE:
      begin
        next_fare = BASE_FARE_SCALED;
      end
      NORMAL_FARE:
      begin
        // 1. Calculate distance-based fare component
        if (meters > STARTING_METERS)
          extra_meters = meters - STARTING_METERS;
        else
          extra_meters = 0;

        if (extra_meters > 0)
          distance_fare_comp = ((extra_meters + DIST_UNIT - 1) / DIST_UNIT) * DIST_FEE_SCALED;
        else
          distance_fare_comp = 0;

        // 2. Calculate time-based fare component from accumulated seconds
        if (seconds > 0)
          time_fare_comp = ((seconds + TIME_UNIT - 1) / TIME_UNIT) * TIME_FEE_SCALED;
        else
          time_fare_comp = 0;

        // 3. Total fare is the sum of all components
        next_fare = BASE_FARE_SCALED + distance_fare_comp + time_fare_comp;
      end
      default:
      begin
        next_fare = 32'd0;
      end
    endcase
  end

  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
      fare <= 32'd0;
    else
      fare <= next_fare;
  end
endmodule

/****************************************************************************************
 * @Module: wheel_speed_mode_detector (Final Corrected Logic)
 * @Description:
 * This final version correctly handles timeouts. If no pulse is received for more
 * than the threshold time, it automatically switches to time-based mode (mode=0).
 ****************************************************************************************/
module wheel_speed_mode_detector
  #(parameter CLOCK_FREQ = 12_000_000)
   (
     input  logic clk,
     input  logic reset,
     input  logic pulse_in,
     input  logic en,
     output logic mode
   );
  localparam TIME_THRESHOLD_CYCLES = CLOCK_FREQ;
  logic [31:0] counter;
  logic pulse_in_dly;
  logic pulse_posedge;

  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
      pulse_in_dly <= 1'b0;
    else
      pulse_in_dly <= pulse_in;
  end

  assign pulse_posedge = pulse_in && !pulse_in_dly;

  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
    begin
      counter <= 32'd0;
      mode    <= 1'b0; // Default to time mode
    end
    else if (en)
    begin
      // A. A pulse event occurs
      if (pulse_posedge)
      begin
        if (counter < TIME_THRESHOLD_CYCLES)
          mode <= 1'b1; // High speed detected -> distance mode
        else
          mode <= 1'b0; // Low speed detected -> time mode
        counter <= 32'd0; // Reset counter on any pulse
      end
      // B. No pulse event, counter is running
      else
      begin
        // If the counter reaches the threshold, it means the car has stopped.
        // Force the mode to time-based billing.
        if (counter >= TIME_THRESHOLD_CYCLES)
        begin
          mode <= 1'b0; // <-- THE CRITICAL FIX for timeouts
        end
        else
        begin
          counter <= counter + 1;
        end
      end
    end
    else
    begin
      // If module is disabled, reset state
      counter <= 32'd0;
      mode <= 1'b0;
    end
  end
endmodule


/****************************************************************************************
 * @Module: distance_counter (with enable)
 ****************************************************************************************/
module distance_counter (
    input  logic clk,
    input  logic reset,
    input  logic pulse_in,
    input  logic mode,
    input  logic en,
    output logic [31:0] meters
  );
  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
    begin
      meters <= 32'd0;
    end
    else
    begin
      if (pulse_in && mode == 1'b1 && en)
      begin
        meters <= meters + 2;
      end
    end
  end
endmodule


module time_counter
  #(parameter CLOCK_FREQ = 12_000_000)
   (
     input  logic clk,
     input  logic reset,
     input  logic en,
     input  logic billable_mode,
     output logic [31:0] seconds
   );

  logic [31:0] cycle_counter;

  always_ff @(posedge clk or posedge reset)
  begin
    if (reset)
    begin
      seconds <= 32'd0;
      cycle_counter <= 32'd0;
    end
    else if (en)
    begin
      if (cycle_counter == CLOCK_FREQ - 1)
      begin
        if (billable_mode)
          seconds <= seconds + 1;
        cycle_counter <= 32'd0;
      end
      else
      begin
        cycle_counter <= cycle_counter + 1;
      end
    end
    // else: do nothing — preserve both seconds and cycle_counter
    // This allows the timer to pause rather than reset when en == 0
  end

endmodule
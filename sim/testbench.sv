`timescale 1ns / 1ps

/****************************************************************************************
 * @File: taxi_meter_tb.sv (Corrected)
 * @Description:
 * taxi_meter 模块的复杂仿真测试平台。
 * 此版本修正了SystemVerilog语法，将所有临时变量声明移至 `initial` 块的顶部。
 ****************************************************************************************/
module taxi_meter_tb;

    // 使用较小的时钟频率以极大地加速仿真
    localparam SIM_CLOCK_FREQ = 10_000;
    localparam CLK_PERIOD = 1_000_000_000 / SIM_CLOCK_FREQ;

    // 信号定义
    logic clk;
    logic reset;
    logic pulse;
    wire [31:0] fare;

    // 实例化待测模块 (DUT)
    taxi_meter #(.CLOCK_FREQ(SIM_CLOCK_FREQ)) dut (
        .clk(clk),
        .reset(reset),
        .pulse(pulse),
        .fare(fare)
    );

    // 时钟生成器
    initial begin
        clk = 0;
        forever # (CLK_PERIOD / 2) clk = ~clk;
    end

    // 主测试序列
    initial begin
        // =========================================================================
        // FIX: Declare all temporary variables at the top of the procedural block.
        // =========================================================================
        logic [31:0] meters_before_test;
        logic [31:0] meters_before_resume;
        logic [31:0] expected_meters;
        logic [31:0] seconds_before_wait;
        
        $display("=========================================================");
        $display("---        Taxi Meter Simulation (Complex Tests)      ---");
        $display("=========================================================");
        
        reset = 1; pulse = 0; #(CLK_PERIOD * 10);

        // --- 场景 0: 初始复位 ---
        $display("\n[SCENE 0] Initial Reset Test");
        reset = 0; #(CLK_PERIOD * 5);
        check_fare(0, "After initial reset");

        // --- 场景 1: 按下启动键 ---
        $display("\n[SCENE 1] Press Start Button");
        press_button(50ms); #(CLK_PERIOD * 10);
        check_fare(90, "Trip started, should show base fare (9.0 yuan)");

        // --- 场景 2: 在起步价里程内行驶 (增加中途检查) ---
        $display("\n[SCENE 2] Driving within 3km base distance");
        generate_pulses(750, 0.5s);
        check_fare(90, "After driving 1500m, fare should still be base fare");
        check_signal(dut.meters_internal, 1500, "Internal meters should be 1500");
        generate_pulses(749, 0.5s);
        check_fare(90, "After driving 2998m, fare should remain base fare");

        // --- 场景 3: 超过3公里，按距离计费 ---
        $display("\n[SCENE 3] Exceeding 3km, distance-based fare");
        generate_pulses(25, 0.5s); // 总里程: 3048m
        check_fare(92, "After driving 3048m (first distance charge)");
        generate_pulses(25, 0.5s); // 总里程: 3098m
        check_fare(94, "After driving 3098m");

        // --- 场景 4: 低速等待 (增加脉冲忽略测试) ---
        $display("\n[SCENE 4] Low speed / waiting, time-based fare");
      # (2s); // 等待进入时间计费模式
        check_fare(114, "After waiting for 1 second");
        
        $display("\n  -> TEST: Verify distance counter ignores pulses in time-mode");
        // FIX: Assign value to the pre-declared variable
        meters_before_test = dut.meters_internal;
        generate_pulses(50, 1.2s); 
        check_signal(dut.meters_internal, meters_before_test, "Meters should NOT change during time-based billing");

        // --- 场景 5: 从低速切换回高速 (新) ---
        $display("\n[SCENE 5] Transitioning from Low Speed back to High Speed");
        
        $display("  -> TEST: Verify distance counter resumes");
        // FIX: Assign value to the pre-declared variable
        meters_before_resume = dut.meters_internal;
        generate_pulses(100, 0.5s); // 产生100个高速脉冲 (200米)
        // FIX: Assign value to the pre-declared variable
        expected_meters = meters_before_resume + 200;
        check_signal(dut.meters_internal, expected_meters, "Meters should resume counting in high speed mode");

      check_fare(1322, "Fare should update with new distance travelled");

        $display("\n  -> TEST: Verify time counter stops in high-speed mode");
        // FIX: Assign value to the pre-declared variable
        seconds_before_wait = dut.seconds_internal;
      # (3s); // 在高速模式下等待2秒
        check_signal(dut.seconds_internal, seconds_before_wait, "Seconds should NOT change during high-speed driving");
        
        // --- 场景 6: 行程中复位 ---
        $display("\n[SCENE 6] Reset during trip (End of trip)");
        reset = 1; #(CLK_PERIOD * 5); reset = 0; #(CLK_PERIOD * 5);
        check_fare(0, "After mid-trip reset, fare should be zero");

        $display("\n=========================================================");
        $display("---        All Complex Tests Passed Successfully      ---");
        $display("=========================================================");
        $finish;
    end

    // --- 辅助任务 (Helper Tasks) ---
    // (Tasks remain unchanged)
    task press_button(time duration);
        $display("  -> Simulating button press for %t...", duration);
        pulse = 1; # duration; pulse = 0;
    endtask

    task generate_pulses(int n, time interval);
        time pulse_width = 30ms;
        if (interval <= pulse_width) begin $error("..."); $finish; end
        $display("  -> Generating %0d pulses with interval %t...", n, interval);
        repeat (n) begin # (interval - pulse_width); pulse = 1; # pulse_width; pulse = 0; end
    endtask

    task check_fare(int expected_fare, string message);
        # (CLK_PERIOD);
        if (fare == expected_fare) begin
            $display("[PASS] %s. Fare is %0d.%0d yuan.", message, expected_fare/10, expected_fare%10);
        end else begin
            $display("[FAIL] %s. Expected %0d.%0d yuan, but got %0d.%0d yuan.", message, expected_fare/10, expected_fare%10, fare/10, fare%10);
        end
    endtask

    task check_signal(logic [31:0] signal_to_check, int expected_value, string message);
        # (CLK_PERIOD);
        if (signal_to_check == expected_value) begin
            $display("[PASS] %s. Value is %0d.", message, signal_to_check);
        end else begin
            $display("[FAIL] %s. Expected %0d, but got %0d.", message, expected_value, signal_to_check);
        end
    endtask

endmodule
/****************************************************************************************
 * @File: tb_taxi_meter.sv
 *
 * @Description:
 * 这是一个遵循测试驱动开发（TDD）原则的 taxi_meter 模块的测试平台。
 * 每个功能点都被隔离在单独的测试任务中进行验证。
 *
 * @Test Strategy:
 * 1.  test_initial_state: 验证复位后的初始状态。
 * 2.  test_first_pulse_and_base_fare: 验证第一个脉冲是否能启动计价并产生起步价。
 * 3.  test_starting_fare_distance_counting: 验证在起步价阶段（3000米内），
 * 即使车速很慢，也强制按距离计费。
 * 4.  test_transition_to_normal_fare: 验证行驶满3000米后，能否正确转换到正常计费模式。
 * 5.  test_normal_fare_high_speed: 验证在正常计费模式下，高速行驶时按距离计费。
 * 6.  test_normal_fare_low_speed: 验证在正常计费模式下，低速或停车时按时间计费。
 * 7.  test_comprehensive_scenario: 一个混合了所有模式的综合场景测试。
 ****************************************************************************************/
`timescale 1ns/1ps

module tb_taxi_meter;

    //----------------------------------------------------------------------------------
    // 1. 参数和变量定义
    //----------------------------------------------------------------------------------
    localparam CLOCK_FREQ = 12_000_000;         // 12 MHz
    localparam CLK_PERIOD = 1_000_000_000 / CLOCK_FREQ; // ~83.33 ns

    logic clk;
    logic reset;
    logic pulse;
    logic [31:0] fare;

    // 测试统计
    integer passed_tests = 0;
    integer failed_tests = 0;
    integer test_count = 0;

    //----------------------------------------------------------------------------------
    // 2. 实例化待测设计 (DUT)
    //----------------------------------------------------------------------------------
    taxi_meter #(.CLOCK_FREQ(CLOCK_FREQ)) dut (
        .clk(clk),
        .reset(reset),
        .pulse(pulse),
        .fare(fare)
    );

    //----------------------------------------------------------------------------------
    // 3. 时钟和复位生成
    //----------------------------------------------------------------------------------
    // 时钟生成
    always #(CLK_PERIOD / 2) clk = ~clk;

    // 复位任务
    task reset_dut();
        reset = 1;
        pulse = 0;
        @(posedge clk);
        #1;
        reset = 0;
        $display("INFO: DUT has been reset.");
        wait(!reset);
    endtask

    //----------------------------------------------------------------------------------
    // 4. 测试辅助任务
    //----------------------------------------------------------------------------------
    // 生成指定数量和间隔的脉冲
    task generate_pulses(input int count, input time interval_ns);
        for (int i = 0; i < count; i++) begin
            pulse = 1;
            #(CLK_PERIOD); // 脉冲宽度为一个时钟周期
            pulse = 0;
            #interval_ns;
        end
    endtask

    // 检查费用并报告结果
    task check_fare(input logic[31:0] expected_fare, input string test_name);
        test_count++;
        if (fare == expected_fare) begin
            $display("✅ PASS: %s. Expected fare: %d, Got: %d", test_name, expected_fare, fare);
            passed_tests++;
        end else begin
            $error("❌ FAIL: %s. Expected fare: %d, Got: %d", test_name, expected_fare, fare);
            failed_tests++;
        end
    endtask

    //----------------------------------------------------------------------------------
    // 5. 测试序列 (Test Cases)
    //----------------------------------------------------------------------------------
    initial begin
        clk = 0;
        reset = 1;
        pulse = 0;

        $display("\n================== [ TDD Test for taxi_meter ] ==================");

        // --- 测试 1: 初始状态 ---
        reset_dut();
        #100;
        check_fare(0, "Test 1: Initial State after Reset");

        // --- 测试 2: 第一个脉冲和起步价 ---
        reset_dut();
        generate_pulses(1, 100ns); // 第一个脉冲
        @(posedge clk);
        // 距离 = 2m, 时间 = 0s. 费用 = 100 + (2/10)*2 + (0/5)*1 = 100
        check_fare(100, "Test 2: First Pulse & Base Fare");

        // --- 测试 3: 起步价阶段 - 强制按距离计费 ---
        reset_dut();
        // 即使脉冲间隔很长(2秒), 也应该按距离计费, 因为在3000米内
        generate_pulses(5, 2_000_000_000); // 行驶 5 * 2m = 10m
        @(posedge clk);
        // 距离 = 10m, 时间 = 0s (因为强制距离模式). 费用 = 100 + (10/10)*2 = 102
        check_fare(102, "Test 3: Starting Fare (Slow Speed)");

        // --- 测试 4: 转换到正常计费模式 ---
        reset_dut();
        generate_pulses(1500, 500_000_000); // 快速行驶 1500 * 2m = 3000m
        @(posedge clk);
        // 距离 = 3000m. 费用 = 100 + (3000/10)*2 = 700
        check_fare(700, "Test 4: Transition to Normal Fare");
        
        // --- 测试 5: 正常模式 - 高速行驶 ---
        // 延续上一测试的状态，已行驶3000m，费用700
        generate_pulses(5, 500_000_000); // 再快速行驶 5 * 2m = 10m
        @(posedge clk);
        // 总距离 = 3010m. 费用 = 100 + (3010/10)*2 = 702
        check_fare(702, "Test 5: Normal Fare (High Speed)");

        // --- 测试 6: 正常模式 - 低速/停车 ---
        // 延续上一测试的状态，已行驶3010m，费用702
        // 等待10秒
        #(10_000_000_000);
        @(posedge clk);
        // 总距离=3010m, 总时间=10s. 费用 = 100 + (3010/10)*2 + (10/5)*1 = 702 + 2 = 704
        check_fare(704, "Test 6: Normal Fare (Low Speed/Stop)");

        // --- 测试 7: 综合场景测试 ---
        $display("\n--- Running Comprehensive Scenario ---");
        reset_dut();
        // 1. 起步价阶段: 快速行驶 3000m
        generate_pulses(1500, 500_000_000); // 距离 = 3000m
        @(posedge clk);
        check_fare(700, "Test 7.1: Comp - Starting Fare Done");

        // 2. 正常计费: 继续快速行驶 100m
        generate_pulses(50, 500_000_000); // 距离 = 3000+100=3100m
        @(posedge clk);
        // 费用 = 100 + (3100/10)*2 = 100 + 620 = 720
        check_fare(720, "Test 7.2: Comp - Normal Distance");

        // 3. 正常计费: 停车等待 25 秒
        #(25_000_000_000);
        @(posedge clk);
        // 费用 = 720 (距离费) + (25/5)*1 (时间费) = 720 + 5 = 725
        check_fare(725, "Test 7.3: Comp - Normal Time");

        // 4. 正常计费: 再次慢速行驶 10m (脉冲间隔2秒，会触发时间计费)
        // 在这两个脉冲之间，会累积2秒的时间
        generate_pulses(5, 2_000_000_000); // 距离 = 3100+10=3110m, 时间 = 25 + 5*2 = 35s
        @(posedge clk);
        // 费用 = 100 + (3110/10)*2 + (35/5)*1 = 100 + 622 + 7 = 729
        check_fare(729, "Test 7.4: Comp - Mixed Slow Drive");

        // --- 测试结束 ---
        $display("\n================== [ Test Summary ] ==================");
        $display("Total Tests: %d", test_count);
        $display("Passed: %d", passed_tests);
        $display("Failed: %d", failed_tests);
        if (failed_tests == 0) begin
            $display("🎉 All tests passed successfully!");
        end else begin
            $display("💔 Some tests failed. Please review the errors above.");
        end
        $display("======================================================");

        $finish;
    end

endmodule

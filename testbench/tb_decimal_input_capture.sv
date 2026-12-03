`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 25.11.2026 18:04:57
// Design Name: 
// Module Name: tb_decimal_input_capture
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_decimal_input_capture;
 reg clk;
    reg rst_n;

    reg signed [31:0] decimal_significand;
    reg signed [7:0]  decimal_scale;

    reg start;

    wire ready;
    wire capture_valid;

    wire sign_reg;
    wire [32:0] magnitude_reg;
    wire signed [7:0] scale_reg;
    wire input_is_zero;

    decimal_input_capture DUT (
        .clk(clk),
        .rst_n(rst_n),

        .decimal_significand(decimal_significand),
        .decimal_scale(decimal_scale),

        .start(start),
        .ready(ready),
        .capture_valid(capture_valid),

        .sign_reg(sign_reg),
        .magnitude_reg(magnitude_reg),
        .scale_reg(scale_reg),
        .input_is_zero(input_is_zero)
    );

    // 10 ns clock period
    always #5 clk = ~clk;

    task apply_input;
        input signed [31:0] sig;
        input signed [7:0] scale;

        begin
            @(negedge clk);

            decimal_significand = sig;
            decimal_scale = scale;
            start = 1'b1;

            @(posedge clk);
            #1;

            $display("--------------------------------");
            $display("Input Significand = %0d",
                     decimal_significand);
            $display("Input Scale       = %0d",
                     decimal_scale);
            $display("Captured Sign     = %b", sign_reg);
            $display("Magnitude         = %0d", magnitude_reg);
            $display("Captured Scale    = %0d", scale_reg);
            $display("Is Zero           = %b", input_is_zero);
            $display("Capture Valid     = %b", capture_valid);

            start = 1'b0;
        end
    endtask

    initial begin

        clk = 1'b0;
        rst_n = 1'b0;
        start = 1'b0;

        decimal_significand = 0;
        decimal_scale = 0;

        #12;
        rst_n = 1'b1;

        // Test 1: Positive decimal input
        // 85125 * 10^-3 = 85.125
        apply_input(32'sd85125, -8'sd3);

        if (sign_reg !== 1'b0 ||
            magnitude_reg !== 33'd85125 ||
            scale_reg !== -8'sd3)
            $display("TEST 1 FAILED");
        else
            $display("TEST 1 PASSED");


        // Test 2: Negative decimal input
        // -2575 * 10^-2 = -25.75
        apply_input(-32'sd2575, -8'sd2);

        if (sign_reg !== 1'b1 ||
            magnitude_reg !== 33'd2575 ||
            scale_reg !== -8'sd2)
            $display("TEST 2 FAILED");
        else
            $display("TEST 2 PASSED");


        // Test 3: Zero input
        apply_input(32'sd0, 8'sd0);

        if (input_is_zero !== 1'b1)
            $display("TEST 3 FAILED");
        else
            $display("TEST 3 PASSED");


        // Test 4: Most negative signed 32-bit value
        apply_input(-32'sd2147483647 - 1, 8'sd0);

        if (sign_reg !== 1'b1 ||
            magnitude_reg !== 33'd2147483648)
            $display("TEST 4 FAILED");
        else
            $display("TEST 4 PASSED");

        $display("--------------------------------");
        $display("Input capture testing completed.");

        $finish;

    end
endmodule

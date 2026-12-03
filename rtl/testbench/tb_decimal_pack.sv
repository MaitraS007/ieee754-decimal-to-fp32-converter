`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 17:32:55
// Design Name: 
// Module Name: tb_decimal_pack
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



module tb_decimal_pack;

    reg clk;
    reg rst_n;
    reg start;

    reg [22:0] fraction_in;
    reg signed [7:0] exponent_in;

    reg sign_in;
    reg zero_in;
    reg invalid_in;
    reg inexact_in;

    wire ready;
    wire done;

    wire [31:0] fp32_result;

    wire overflow_out;
    wire underflow_out;
    wire inexact_out;
    wire invalid_out;
    wire zero_out;

    decimal_pack dut (

        .clk(clk),
        .rst_n(rst_n),

        .start(start),
        .ready(ready),
        .done(done),

        .fraction_in(fraction_in),
        .exponent_in(exponent_in),
        .sign_in(sign_in),

        .zero_in(zero_in),
        .invalid_in(invalid_in),
        .inexact_in(inexact_in),

        .fp32_result(fp32_result),

        .overflow_out(overflow_out),
        .underflow_out(underflow_out),
        .inexact_out(inexact_out),
        .invalid_out(invalid_out),
        .zero_out(zero_out)

    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // ---------------------------------------------
    // Test task
    // ---------------------------------------------

    task run_test;

        input [8*30:1] test_name;

        input [22:0] test_fraction;
        input signed [7:0] test_exponent;

        input test_sign;
        input test_zero;
        input test_invalid;
        input test_inexact;

        input [31:0] expected_result;

        input expected_overflow;
        input expected_underflow;
        input expected_inexact;
        input expected_invalid;
        input expected_zero;

        begin

            wait(ready);

            @(negedge clk);

            fraction_in = test_fraction;
            exponent_in = test_exponent;

            sign_in    = test_sign;
            zero_in    = test_zero;
            invalid_in = test_invalid;
            inexact_in = test_inexact;

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            wait(done);

            #1;

            $display("------------------------------------");
            $display("TEST: %0s", test_name);

            $display("FP32 Result = %h", fp32_result);

            $display("Overflow  = %b", overflow_out);
            $display("Underflow = %b", underflow_out);
            $display("Inexact   = %b", inexact_out);
            $display("Invalid   = %b", invalid_out);
            $display("Zero      = %b", zero_out);

            if ((fp32_result !== expected_result) ||
                (overflow_out !== expected_overflow) ||
                (underflow_out !== expected_underflow) ||
                (inexact_out !== expected_inexact) ||
                (invalid_out !== expected_invalid) ||
                (zero_out !== expected_zero)) begin

                $display("RESULT: FAIL");

            end

            else begin

                $display("RESULT: PASS");

            end

            $display("------------------------------------");

        end

    endtask

    // ---------------------------------------------
    // Main test sequence
    // ---------------------------------------------

    initial begin

        clk = 0;
        rst_n = 0;
        start = 0;

        fraction_in = 0;
        exponent_in = 0;

        sign_in = 0;
        zero_in = 0;
        invalid_in = 0;
        inexact_in = 0;

        #20;
        rst_n = 1;

        // 1. 85.125
        run_test(
            "85.125",
            23'h2A4000, 8'sd6,
            0, 0, 0, 0,
            32'h42AA4000,
            0, 0, 0, 0, 0
        );

        // 2. 12000
        run_test(
            "12000",
            23'h3B8000, 8'sd13,
            0, 0, 0, 0,
            32'h463B8000,
            0, 0, 0, 0, 0
        );

        // 3. -25.75
        run_test(
            "-25.75",
            23'h4E0000, 8'sd4,
            1, 0, 0, 0,
            32'hC1CE0000,
            0, 0, 0, 0, 0
        );

        // 4. 42
        run_test(
            "42",
            23'h280000, 8'sd5,
            0, 0, 0, 0,
            32'h42280000,
            0, 0, 0, 0, 0
        );

        // 5. 0.125
        run_test(
            "0.125",
            23'h000000, -8'sd3,
            0, 0, 0, 0,
            32'h3E000000,
            0, 0, 0, 0, 0
        );

        // 6. 0.1 after rounding
        run_test(
            "0.1",
            23'h4CCCCD, -8'sd4,
            0, 0, 0, 1,
            32'h3DCCCCCD,
            0, 0, 1, 0, 0
        );

        // 7. Positive zero
        run_test(
            "Positive zero",
            23'h000000, 8'sd0,
            0, 1, 0, 0,
            32'h00000000,
            0, 0, 0, 0, 1
        );

        // 8. Negative zero
        run_test(
            "Negative zero",
            23'h000000, 8'sd0,
            1, 1, 0, 0,
            32'h80000000,
            0, 0, 0, 0, 1
        );

        // 9. Invalid input -> canonical quiet NaN
        run_test(
            "Invalid input",
            23'h000000, 8'sd0,
            0, 0, 1, 0,
            32'h7FC00000,
            0, 0, 0, 1, 0
        );

        // 10. Underflow fallback
        // Not reachable with the current supported decimal input range.
        run_test(
            "Underflow fallback",
            23'h000000, -8'sd128,
            0, 0, 0, 0,
            32'h00000000,
            0, 1, 1, 0, 0
        );

        $display("All packing tests completed.");

        #20;
        $finish;

    end

endmodule



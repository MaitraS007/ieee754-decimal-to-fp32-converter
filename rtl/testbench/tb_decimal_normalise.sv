`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 26.11.2026 16:28:39
// Design Name: 
// Module Name: tb_decimal_normalise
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

module tb_decimal_normalise;

    reg clk;
    reg rst_n;
    reg start;

    reg [63:0] numerator_in;
    reg [63:0] denominator_in;
    reg sign_in;

    wire ready;
    wire done;

    wire [63:0] normalized_numerator;
    wire [63:0] normalized_denominator;

    wire signed [7:0] exponent_out;

    wire sign_out;
    wire zero_out;
    wire invalid;

    decimal_normalise dut (

        .clk(clk),
        .rst_n(rst_n),

        .start(start),
        .ready(ready),
        .done(done),

        .numerator_in(numerator_in),
        .denominator_in(denominator_in),
        .sign_in(sign_in),

        .normalized_numerator(normalized_numerator),
        .normalized_denominator(normalized_denominator),
        .exponent_out(exponent_out),

        .sign_out(sign_out),
        .zero_out(zero_out),
        .invalid(invalid)

    );

    // 100 MHz clock
    always #5 clk = ~clk;

    task run_test;

        input [8*30:1] test_name;

        input [63:0] test_n;
        input [63:0] test_d;
        input test_sign;

        input [63:0] expected_n;
        input [63:0] expected_d;
        input signed [7:0] expected_exp;

        input expected_sign;
        input expected_zero;
        input expected_invalid;

        begin

            wait(ready);

            @(negedge clk);

            numerator_in   = test_n;
            denominator_in = test_d;
            sign_in        = test_sign;

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            wait(done);

            #1;

            $display("------------------------------------");
            $display("TEST: %0s", test_name);

            $display("Normalized N = %0d",
                     normalized_numerator);

            $display("Normalized D = %0d",
                     normalized_denominator);

            $display("Exponent     = %0d",
                     exponent_out);

            $display("Sign         = %b", sign_out);
            $display("Zero         = %b", zero_out);
            $display("Invalid      = %b", invalid);

            if ((normalized_numerator !== expected_n) ||
                (normalized_denominator !== expected_d) ||
                (exponent_out !== expected_exp) ||
                (sign_out !== expected_sign) ||
                (zero_out !== expected_zero) ||
                (invalid !== expected_invalid)) begin

                $display("RESULT: FAIL");

            end

            else begin

                $display("RESULT: PASS");

            end

            $display("------------------------------------");

        end

    endtask

    initial begin

        clk = 0;
        rst_n = 0;
        start = 0;

        numerator_in = 0;
        denominator_in = 1;
        sign_in = 0;

        #20;
        rst_n = 1;

        // 85125 / 1000 = 85.125
        run_test(
            "85.125",
            64'd85125, 64'd1000, 1'b0,
            64'd85125, 64'd64000, 8'sd6,
            1'b0, 1'b0, 1'b0
        );

        // 12000 / 1 = 12000
        run_test(
            "12000",
            64'd12000, 64'd1, 1'b0,
            64'd12000, 64'd8192, 8'sd13,
            1'b0, 1'b0, 1'b0
        );

        // 2575 / 100 = 25.75
        run_test(
            "-25.75",
            64'd2575, 64'd100, 1'b1,
            64'd2575, 64'd1600, 8'sd4,
            1'b1, 1'b0, 1'b0
        );

        // 42 / 1 = 42
        run_test(
            "42",
            64'd42, 64'd1, 1'b0,
            64'd42, 64'd32, 8'sd5,
            1'b0, 1'b0, 1'b0
        );

        // 125 / 1000 = 0.125
        run_test(
            "0.125",
            64'd125, 64'd1000, 1'b0,
            64'd1000, 64'd1000, -8'sd3,
            1'b0, 1'b0, 1'b0
        );

        // Zero input
        run_test(
            "Zero",
            64'd0, 64'd1, 1'b0,
            64'd0, 64'd1, 8'sd0,
            1'b0, 1'b1, 1'b0
        );

        // Invalid denominator
        run_test(
            "Zero denominator",
            64'd10, 64'd0, 1'b0,
            64'd0, 64'd1, 8'sd0,
            1'b0, 1'b0, 1'b1
        );

        $display("All normalization tests completed.");

        #20;
        $finish;

    end

endmodule

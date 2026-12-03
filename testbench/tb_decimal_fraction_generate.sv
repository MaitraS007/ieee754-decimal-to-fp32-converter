`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 11:39:46
// Design Name: 
// Module Name: tb_decimal_fraction_generate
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



module tb_decimal_fraction_generate;

    reg clk;
    reg rst_n;
    reg start;

    reg [63:0] normalized_numerator_in;
    reg [63:0] normalized_denominator_in;

    reg signed [7:0] exponent_in;
    reg sign_in;

    wire ready;
    wire done;

    wire [22:0] fraction_out;

    wire guard_bit;
    wire round_bit;
    wire sticky_bit;

    wire signed [7:0] exponent_out;
    wire sign_out;

    wire zero_out;
    wire invalid;

    decimal_fraction_generate dut (

        .clk(clk),
        .rst_n(rst_n),

        .start(start),
        .ready(ready),
        .done(done),

        .normalized_numerator_in(normalized_numerator_in),
        .normalized_denominator_in(normalized_denominator_in),

        .exponent_in(exponent_in),
        .sign_in(sign_in),

        .fraction_out(fraction_out),

        .guard_bit(guard_bit),
        .round_bit(round_bit),
        .sticky_bit(sticky_bit),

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

        input signed [7:0] test_exp;
        input test_sign;

        input [22:0] expected_fraction;

        input expected_guard;
        input expected_round;
        input expected_sticky;

        begin

            wait(ready);

            @(negedge clk);

            normalized_numerator_in   = test_n;
            normalized_denominator_in = test_d;

            exponent_in = test_exp;
            sign_in = test_sign;

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            wait(done);

            #1;

            $display("------------------------------------");
            $display("TEST: %0s", test_name);

            $display("Fraction = %h", fraction_out);

            $display("Exponent = %0d", exponent_out);

            $display("Sign     = %b", sign_out);

            $display("G = %b R = %b S = %b",
                     guard_bit, round_bit, sticky_bit);

            if ((fraction_out !== expected_fraction) ||
                (exponent_out !== test_exp) ||
                (sign_out !== test_sign) ||
                (guard_bit !== expected_guard) ||
                (round_bit !== expected_round) ||
                (sticky_bit !== expected_sticky)) begin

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

        normalized_numerator_in = 0;
        normalized_denominator_in = 1;

        exponent_in = 0;
        sign_in = 0;

        #20;
        rst_n = 1;

        // 85.125
        run_test(
            "85.125",
            64'd85125, 64'd64000,
            8'sd6, 1'b0,

            23'h2A4000,
            1'b0, 1'b0, 1'b0
        );

        // 12000
        run_test(
            "12000",
            64'd12000, 64'd8192,
            8'sd13, 1'b0,

            23'h3B8000,
            1'b0, 1'b0, 1'b0
        );

        // -25.75
        run_test(
            "-25.75",
            64'd2575, 64'd1600,
            8'sd4, 1'b1,

            23'h4E0000,
            1'b0, 1'b0, 1'b0
        );

        // 42
        run_test(
            "42",
            64'd42, 64'd32,
            8'sd5, 1'b0,

            23'h280000,
            1'b0, 1'b0, 1'b0
        );

        // 0.125
        run_test(
            "0.125",
            64'd1000, 64'd1000,
            -8'sd3, 1'b0,

            23'd0,
            1'b0, 1'b0, 1'b0
        );
        // 0.1: Repeating binary fraction
run_test(
    "0.1 repeating",
    64'd16, 64'd10,
    -8'sd4, 1'b0,

    23'h4CCCCC,
    1'b1, 1'b1, 1'b1
);
        

        // Zero
        run_test(
            "Zero",
            64'd0, 64'd1,
            8'sd0, 1'b0,

            23'd0,
            1'b0, 1'b0, 1'b0
        );

        $display("All fraction generation tests completed.");

        #20;
        $finish;

    end

endmodule


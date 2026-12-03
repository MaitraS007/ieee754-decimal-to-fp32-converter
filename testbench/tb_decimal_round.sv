`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 14:18:20
// Design Name: 
// Module Name: tb_decimal_round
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


module tb_decimal_round;

    reg clk;
    reg rst_n;
    reg start;

    reg [22:0] fraction_in;

    reg guard_bit_in;
    reg round_bit_in;
    reg sticky_bit_in;

    reg signed [7:0] exponent_in;
    reg sign_in;

    reg zero_in;
    reg invalid_in;

    wire ready;
    wire done;

    wire [22:0] fraction_out;
    wire signed [7:0] exponent_out;

    wire sign_out;
    wire zero_out;
    wire invalid_out;

    wire round_increment;
    wire carry_out;

    decimal_round dut (

        .clk(clk),
        .rst_n(rst_n),

        .start(start),
        .ready(ready),
        .done(done),

        .fraction_in(fraction_in),

        .guard_bit_in(guard_bit_in),
        .round_bit_in(round_bit_in),
        .sticky_bit_in(sticky_bit_in),

        .exponent_in(exponent_in),
        .sign_in(sign_in),

        .zero_in(zero_in),
        .invalid_in(invalid_in),

        .fraction_out(fraction_out),
        .exponent_out(exponent_out),

        .sign_out(sign_out),
        .zero_out(zero_out),
        .invalid_out(invalid_out),

        .round_increment(round_increment),
        .carry_out(carry_out)

    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // ---------------------------------------------
    // Test task
    // ---------------------------------------------

    task run_test;

        input [8*30:1] test_name;

        input [22:0] test_fraction;

        input test_guard;
        input test_round;
        input test_sticky;

        input signed [7:0] test_exponent;

        input test_sign;
        input test_zero;
        input test_invalid;

        input [22:0] expected_fraction;
        input signed [7:0] expected_exponent;

        input expected_sign;
        input expected_zero;
        input expected_invalid;

        input expected_increment;
        input expected_carry;

        begin

            wait(ready);

            @(negedge clk);

            fraction_in = test_fraction;

            guard_bit_in  = test_guard;
            round_bit_in  = test_round;
            sticky_bit_in = test_sticky;

            exponent_in = test_exponent;

            sign_in    = test_sign;
            zero_in    = test_zero;
            invalid_in = test_invalid;

            start = 1'b1;

            @(negedge clk);

            start = 1'b0;

            wait(done);

            #1;

            $display("------------------------------------");
            $display("TEST: %0s", test_name);

            $display("Fraction = %h", fraction_out);
            $display("Exponent = %0d", exponent_out);

            $display("Sign = %b", sign_out);

            $display("Increment = %b", round_increment);
            $display("Carry     = %b", carry_out);

            $display("Zero flag    = %b", zero_out);
            $display("Invalid flag = %b", invalid_out);

            if ((fraction_out !== expected_fraction) ||
                (exponent_out !== expected_exponent) ||
                (sign_out !== expected_sign) ||
                (zero_out !== expected_zero) ||
                (invalid_out !== expected_invalid) ||
                (round_increment !== expected_increment) ||
                (carry_out !== expected_carry)) begin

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

        guard_bit_in = 0;
        round_bit_in = 0;
        sticky_bit_in = 0;

        exponent_in = 0;
        sign_in = 0;

        zero_in = 0;
        invalid_in = 0;

        #20;
        rst_n = 1;

        // 1. Exact number: 85.125
        run_test(
            "85.125 exact",
            23'h2A4000,
            0, 0, 0,
            8'sd6,
            0, 0, 0,
            23'h2A4000,
            8'sd6,
            0, 0, 0,
            0, 0
        );

        // 2. Repeating binary fraction: 0.1
        run_test(
            "0.1 RNE",
            23'h4CCCCC,
            1, 1, 1,
            -8'sd4,
            0, 0, 0,
            23'h4CCCCD,
            -8'sd4,
            0, 0, 0,
            1, 0
        );

        // 3. Exact halfway, even LSB
        run_test(
            "Halfway even",
            23'h123456,
            1, 0, 0,
            8'sd0,
            0, 0, 0,
            23'h123456,
            8'sd0,
            0, 0, 0,
            0, 0
        );

        // 4. Exact halfway, odd LSB
        run_test(
            "Halfway odd",
            23'h123457,
            1, 0, 0,
            8'sd0,
            0, 0, 0,
            23'h123458,
            8'sd0,
            0, 0, 0,
            1, 0
        );

        // 5. Greater than halfway
        run_test(
            "Above halfway",
            23'h123456,
            1, 0, 1,
            8'sd0,
            0, 0, 0,
            23'h123457,
            8'sd0,
            0, 0, 0,
            1, 0
        );

        // 6. Fraction carry propagation
        run_test(
            "Rounding carry",
            23'h7FFFFF,
            1, 0, 0,
            8'sd8,
            0, 0, 0,
            23'h000000,
            8'sd9,
            0, 0, 0,
            1, 1
        );

        // 7. Negative exact number: -25.75
        run_test(
            "Negative number",
            23'h4E0000,
            0, 0, 0,
            8'sd4,
            1, 0, 0,
            23'h4E0000,
            8'sd4,
            1, 0, 0,
            0, 0
        );

        // 8. Zero input
        run_test(
            "Zero input",
            23'd0,
            0, 0, 0,
            8'sd0,
            0, 1, 0,
            23'd0,
            8'sd0,
            0, 1, 0,
            0, 0
        );

        // 9. Invalid input
        run_test(
            "Invalid input",
            23'd0,
            0, 0, 0,
            8'sd0,
            0, 0, 1,
            23'd0,
            8'sd0,
            0, 0, 1,
            0, 0
        );

        $display("All rounding tests completed.");

        #20;
        $finish;

    end

endmodule



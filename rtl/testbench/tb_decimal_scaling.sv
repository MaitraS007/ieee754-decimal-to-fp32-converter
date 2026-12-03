
`timescale 1ns / 1ps

module tb_decimal_scaling;

    reg clk;
    reg rst_n;
    reg start;

    reg sign_in;
    reg [32:0] magnitude_in;
    reg signed [7:0] scale_in;

    wire ready;
    wire done;

    wire [63:0] numerator;
    wire [63:0] denominator;

    wire sign_out;
    wire invalid;

    integer pass_count;
    integer fail_count;

    decimal_scaling dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .ready(ready),
        .done(done),
        .sign_in(sign_in),
        .magnitude_in(magnitude_in),
        .scale_in(scale_in),
        .numerator(numerator),
        .denominator(denominator),
        .sign_out(sign_out),
        .invalid(invalid)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    task run_test;
        input [8*40:1] test_name;
        input test_sign;
        input [32:0] test_magnitude;
        input signed [7:0] test_scale;
        input [63:0] expected_num;
        input [63:0] expected_den;
        input expected_sign;
        input expected_invalid;

        begin

            wait (ready === 1'b1);

            @(negedge clk);

            sign_in      = test_sign;
            magnitude_in = test_magnitude;
            scale_in     = test_scale;
            start        = 1'b1;

            @(negedge clk);
            start = 1'b0;

            wait (done === 1'b1);
            #1;

            if ((numerator   !== expected_num)     ||
                (denominator !== expected_den)     ||
                (sign_out    !== expected_sign)    ||
                (invalid     !== expected_invalid)) begin

                $display("FAIL: %0s", test_name);

                $display("Expected N=%0d D=%0d Sign=%b Invalid=%b",
                         expected_num, expected_den,
                         expected_sign, expected_invalid);

                $display("Actual   N=%0d D=%0d Sign=%b Invalid=%b",
                         numerator, denominator,
                         sign_out, invalid);

                fail_count = fail_count + 1;

            end
            else begin

                $display("PASS: %0s", test_name);
                pass_count = pass_count + 1;

            end

        end
    endtask

    initial begin

        clk = 0;
        rst_n = 0;
        start = 0;

        sign_in = 0;
        magnitude_in = 0;
        scale_in = 0;

        pass_count = 0;
        fail_count = 0;

        #20;
        rst_n = 1;

        // Original functional tests
        run_test("85.125",
                 0, 33'd85125, -8'sd3,
                 64'd85125, 64'd1000, 0, 0);

        run_test("12000",
                 0, 33'd12, 8'sd3,
                 64'd12000, 64'd1, 0, 0);

        run_test("-25.75",
                 1, 33'd2575, -8'sd2,
                 64'd2575, 64'd100, 1, 0);

        run_test("42",
                 0, 33'd42, 8'sd0,
                 64'd42, 64'd1, 0, 0);

        // Boundary scale tests
        run_test("Maximum positive scale +9",
                 0, 33'd1, 8'sd9,
                 64'd1000000000, 64'd1, 0, 0);

        run_test("Maximum negative scale -9",
                 0, 33'd1, -8'sd9,
                 64'd1, 64'd1000000000, 0, 0);

        // 32-bit signed input magnitude boundaries
        run_test("INT32_MAX magnitude",
                 0, 33'd2147483647, 8'sd9,
                 64'd2147483647000000000, 64'd1, 0, 0);

        run_test("INT32_MIN absolute magnitude",
                 1, 33'd2147483648, 8'sd9,
                 64'd2147483648000000000, 64'd1, 1, 0);

        // Zero handling
        run_test("Zero with scale -9",
                 0, 33'd0, -8'sd9,
                 64'd0, 64'd1000000000, 0, 0);

        // Invalid scales
        run_test("Invalid positive scale +10",
                 0, 33'd100, 8'sd10,
                 64'd0, 64'd1, 0, 1);

        run_test("Invalid negative scale -10",
                 0, 33'd100, -8'sd10,
                 64'd0, 64'd1, 0, 1);

        $display("------------------------------------");
        $display("DECIMAL SCALING TEST SUMMARY");
        $display("Passed : %0d", pass_count);
        $display("Failed : %0d", fail_count);
        $display("------------------------------------");

        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TESTBENCH FAILED");

        #20;
        $finish;

    end

endmodule

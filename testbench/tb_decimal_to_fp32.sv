`timescale 1ns/1ps
//============================================================================
// Self-checking integration testbench for decimal_to_fp32 (black box).
//
// X = S * 10^K, S signed 32-bit, K signed 8-bit, legal K = -9..+9.
//
// ASSUMPTIONS (not visible from the port list; change here if your spec differs)
//   A1. rst_n is active low. It is held for several clocks, so either a
//       synchronous or an asynchronous implementation is reset correctly.
//   A2. A request is accepted on the rising edge where start && ready.
//   A3. fp32_result and all flags are valid in the cycle done is first seen high.
//   A4. done may be a one-cycle pulse or a level held until the next request.
//   A5. Rounding is round-to-nearest, ties-to-even.
//   A6. Invalid scale: done still asserts, result = 7FC00000, invalid = 1,
//       overflow = underflow = inexact = zero = 0.
//   A7. A zero significand with a legal scale gives +0 with zero = 1.
//
// Plusargs
//   +SCRAMBLE  change the data inputs after acceptance (checks that the DUT
//              captured them). Off by default.
//============================================================================
module tb_decimal_to_fp32;

    parameter integer CLK_PERIOD   = 10;
    parameter integer MAX_CYCLES   = 2000;      // per handshake wait
    parameter integer NUM_RANDOM   = 200;
    parameter integer RANDOM_SEED  = 32'h1234ABCD;
    parameter integer GLOBAL_LIMIT = 2000000;   // clock cycles

    localparam [31:0] QNAN = 32'h7FC00000;

    logic               clk;
    logic               rst_n;
    logic               start;
    wire                ready;
    wire                done;
    logic signed [31:0] decimal_significand;
    logic signed [7:0]  decimal_scale;
    wire        [31:0]  fp32_result;
    wire                overflow_out;
    wire                underflow_out;
    wire                inexact_out;
    wire                invalid_out;
    wire                zero_out;

    decimal_to_fp32 dut (
        .clk                 (clk),
        .rst_n               (rst_n),
        .start               (start),
        .ready               (ready),
        .done                (done),
        .decimal_significand (decimal_significand),
        .decimal_scale       (decimal_scale),
        .fp32_result         (fp32_result),
        .overflow_out        (overflow_out),
        .underflow_out       (underflow_out),
        .inexact_out         (inexact_out),
        .invalid_out         (invalid_out),
        .zero_out            (zero_out)
    );

    integer tests, passes, fails, protocol_errors;
    integer level_done_seen;
    bit     busy;       // a request is outstanding
    bit     scramble;

    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // A new done with no outstanding request is a protocol error.
    always @(posedge done) begin
        if (rst_n === 1'b1 && !busy) begin
            protocol_errors = protocol_errors + 1;
            $display("FAIL [protocol] unsolicited done at time %0t", $time);
        end
    end

    // Global watchdog
    initial begin
        repeat (GLOBAL_LIMIT) @(posedge clk);
        $display("FAIL [timeout] global watchdog expired");
        $fatal(1, "RESULT: FAIL");
    end

    //------------------------------------------------------------------------
    // Reference model: exact integer arithmetic, no real/shortreal.
    // The value is held as q = |S|*10^K * 2^64 (plus a sticky remainder).
    // flags = {overflow, underflow, inexact, invalid, zero}
    //------------------------------------------------------------------------
    task automatic ref_model(
        input  logic signed [31:0] s,
        input  logic signed [7:0]  k,
        output logic [31:0]        res,
        output logic [4:0]         flags
    );
        logic         sign, sticky, guard, rest;
        logic [127:0] mag, pow10, q, mant;
        logic [7:0]   bexp;
        integer       ki, i, p, shift;
        begin
            ki    = k;
            flags = 5'b00000;
            if (ki < -9 || ki > 9) begin
                res   = QNAN;
                flags = 5'b00010;
            end else if (s == 32'sd0) begin
                res   = 32'h00000000;
                flags = 5'b00001;
            end else begin
                sign = s[31];
                // Two's complement magnitude in a wider vector, so that
                // -2147483648 does not overflow.
                if (sign) mag = {96'd0, (~s + 32'd1)};
                else      mag = {96'd0, s};

                pow10 = 128'd1;
                for (i = 0; i < ((ki < 0) ? -ki : ki); i = i + 1)
                    pow10 = pow10 * 128'd10;

                if (ki >= 0) begin
                    q      = (mag * pow10) << 64;
                    sticky = 1'b0;
                end else begin
                    q      = (mag << 64) / pow10;
                    sticky = (((mag << 64) % pow10) != 128'd0);
                end

                p = 0;
                for (i = 0; i < 128; i = i + 1)
                    if (q[i]) p = i;

                // p >= 34 for every legal non-zero input, so shift >= 11.
                shift = p - 23;
                mant  = q >> shift;
                guard = q[shift-1];
                rest  = ((q & ((128'd1 << (shift-1)) - 128'd1)) != 128'd0) || sticky;

                if (guard && (rest || mant[0]))
                    mant = mant + 128'd1;
                if (mant[24]) begin          // rounding carried out
                    mant = mant >> 1;
                    p    = p + 1;
                end

                bexp  = p - 64 + 127;
                res   = {sign, bexp, mant[22:0]};
                flags = {1'b0, 1'b0, (guard | rest), 1'b0, 1'b0};
            end
        end
    endtask

    //------------------------------------------------------------------------
    // Reset
    //------------------------------------------------------------------------
    task automatic apply_reset;
        begin
            @(negedge clk);
            rst_n = 1'b0;
            start = 1'b0;
            busy  = 1'b0;
            decimal_significand = 32'sd0;
            decimal_scale       = 8'sd0;
            repeat (5) @(negedge clk);
            if (done !== 1'b0) begin
                protocol_errors = protocol_errors + 1;
                $display("FAIL [protocol] done=%b during reset", done);
            end
            rst_n = 1'b1;
            repeat (2) @(negedge clk);
        end
    endtask

    task automatic wait_ready;
        integer n;
        begin
            n = 0;
            while (ready !== 1'b1) begin
                @(negedge clk);
                n = n + 1;
                if (n > MAX_CYCLES) begin
                    $display("FAIL [timeout] ready never asserted (ready=%b) at %0t", ready, $time);
                    $fatal(1, "RESULT: FAIL");
                end
            end
        end
    endtask

    //------------------------------------------------------------------------
    // One transaction. All driving and sampling is on the falling edge.
    //------------------------------------------------------------------------
    task automatic transact(
        input  logic signed [31:0] s,
        input  logic signed [7:0]  k,
        output integer             latency
    );
        logic done_before;
        begin
            wait_ready();
            done_before         = done;
            decimal_significand = s;
            decimal_scale       = k;
            start               = 1'b1;
            busy                = 1'b1;

            @(negedge clk);             // the rising edge in between accepted it
            start = 1'b0;
            if (scramble) begin
                decimal_significand = ~s;
                decimal_scale       = ~k;
            end

            latency = 1;
            // A level-style done from the previous request must drop first.
            if (done_before === 1'b1) begin
                while (done === 1'b1) begin
                    @(negedge clk);
                    latency = latency + 1;
                    if (latency > MAX_CYCLES) begin
                        $display("FAIL [timeout] stale done never cleared, S=%0d K=%0d", s, k);
                        $fatal(1, "RESULT: FAIL");
                    end
                end
            end
            while (done !== 1'b1) begin
                @(negedge clk);
                latency = latency + 1;
                if (latency > MAX_CYCLES) begin
                    $display("FAIL [timeout] no done after %0d cycles, S=%0d K=%0d", MAX_CYCLES, s, k);
                    $fatal(1, "RESULT: FAIL");
                end
            end
        end
    endtask

    //------------------------------------------------------------------------
    // Run and check one vector
    //------------------------------------------------------------------------
    task automatic check(
        input string              name,
        input logic signed [31:0] s,
        input logic signed [7:0]  k,
        input logic [31:0]        exp_res,
        input logic [4:0]         exp_flags,
        input bit                 verbose
    );
        logic [31:0] got_res;
        logic [4:0]  got_flags;
        integer      latency;
        begin
            transact(s, k, latency);
            got_res   = fp32_result;
            got_flags = {overflow_out, underflow_out, inexact_out, invalid_out, zero_out};
            tests = tests + 1;

            if (got_res === exp_res && got_flags === exp_flags) begin
                passes = passes + 1;
                if (verbose)
                    $display("PASS %-22s S=%0d K=%0d result=%08h flags=%05b latency=%0d",
                             name, s, k, got_res, got_flags, latency);
            end else begin
                fails = fails + 1;
                $display("FAIL %-22s S=%0d K=%0d got=%08h/%05b expected=%08h/%05b (flags OVF,UNF,INX,INV,ZERO)",
                         name, s, k, got_res, got_flags, exp_res, exp_flags);
            end

            // Observe done for one more cycle (pulse or level, both allowed).
            @(negedge clk);
            if (done === 1'b1) level_done_seen = level_done_seen + 1;
            busy = 1'b0;
        end
    endtask

    // KNOWN vector: hand-supplied hex. The reference model must agree with it.
    task automatic known(
        input string              name,
        input logic signed [31:0] s,
        input logic signed [7:0]  k,
        input logic [31:0]        hex,
        input logic [4:0]         flags
    );
        logic [31:0] r;
        logic [4:0]  f;
        begin
            ref_model(s, k, r, f);
            if (r !== hex || f !== flags) begin
                protocol_errors = protocol_errors + 1;
                $display("FAIL [testbench] reference model %08h/%05b disagrees with known %08h/%05b for %s",
                         r, f, hex, flags, name);
            end
            check({"KNOWN ", name}, s, k, hex, flags, 1'b1);
        end
    endtask

    // CALCULATED vector: expectation comes from the reference model only.
    task automatic calc(
        input string              name,
        input logic signed [31:0] s,
        input logic signed [7:0]  k,
        input bit                 verbose
    );
        logic [31:0] r;
        logic [4:0]  f;
        begin
            ref_model(s, k, r, f);
            check({"CALC ", name}, s, k, r, f, verbose);
        end
    endtask

    //------------------------------------------------------------------------
    // Test sequence
    //------------------------------------------------------------------------
    integer             seed, i;
    logic signed [31:0] rs;
    logic signed [7:0]  rk;
    integer             tmp;

    initial begin
        tests = 0; passes = 0; fails = 0; protocol_errors = 0; level_done_seen = 0;
        seed     = RANDOM_SEED;
        scramble = $test$plusargs("SCRAMBLE") ? 1'b1 : 1'b0;
        rst_n = 1'b0; start = 1'b0; busy = 1'b0;
        decimal_significand = 32'sd0;
        decimal_scale       = 8'sd0;
        apply_reset();

        $display("---- Known reference vectors ----   flags = OVF,UNF,INX,INV,ZERO");
        known("85.125",        32'sd85125,      -8'sd3, 32'h42AA4000, 5'b00000);
        known("12000",         32'sd12,          8'sd3, 32'h463B8000, 5'b00000);
        known("-25.75",       -32'sd2575,       -8'sd2, 32'hC1CE0000, 5'b00000);
        known("42",            32'sd42,          8'sd0, 32'h42280000, 5'b00000);
        known("0.125",         32'sd125,        -8'sd3, 32'h3E000000, 5'b00000);
        known("0.1",           32'sd1,          -8'sd1, 32'h3DCCCCCD, 5'b00100);
        known("zero",          32'sd0,           8'sd0, 32'h00000000, 5'b00001);

        $display("---- Fractions and negative integers ----");
        calc("+0.5",           32'sd5,          -8'sd1, 1'b1);
        calc("-0.5",          -32'sd5,          -8'sd1, 1'b1);
        calc("-0.1",          -32'sd1,          -8'sd1, 1'b1);
        calc("0.2",            32'sd2,          -8'sd1, 1'b1);
        calc("0.3",            32'sd3,          -8'sd1, 1'b1);
        calc("-0.7",          -32'sd7,          -8'sd1, 1'b1);
        calc("3.14159",        32'sd314159,     -8'sd5, 1'b1);
        calc("0.0625",         32'sd625,        -8'sd4, 1'b1);
        calc("-0.375",        -32'sd375,        -8'sd3, 1'b1);
        calc("-1",            -32'sd1,           8'sd0, 1'b1);
        calc("-100000",       -32'sd1,           8'sd5, 1'b1);

        $display("---- Rounding ----");
        known("2^24+1 tie down", 32'sd16777217,  8'sd0, 32'h4B800000, 5'b00100);
        known("2^24+3 tie up",   32'sd16777219,  8'sd0, 32'h4B800002, 5'b00100);
        known("2^25-1 carry",    32'sd33554431,  8'sd0, 32'h4C000000, 5'b00100);
        calc("-(2^24+1)",       -32'sd16777217,  8'sd0, 1'b1);
        calc("2^24+1.000..1",    32'sd1677721701, -8'sd2, 1'b1);
        calc("0.999999999",      32'sd999999999, -8'sd9, 1'b1);

        $display("---- Significand and scale boundaries ----");
        known("INT32_MAX",     32'sh7FFFFFFF,    8'sd0, 32'h4F000000, 5'b00100);
        known("INT32_MIN",     32'sh80000000,    8'sd0, 32'hCF000000, 5'b00000);
        calc("INT32_MAX e-9",  32'sh7FFFFFFF,   -8'sd9, 1'b1);
        calc("INT32_MIN e-9",  32'sh80000000,   -8'sd9, 1'b1);
        calc("INT32_MAX e+9",  32'sh7FFFFFFF,    8'sd9, 1'b1);
        calc("INT32_MIN e+9",  32'sh80000000,    8'sd9, 1'b1);
        calc("1e-9",           32'sd1,          -8'sd9, 1'b1);
        calc("-1e-9",         -32'sd1,          -8'sd9, 1'b1);
        calc("1e+9",           32'sd1,           8'sd9, 1'b1);
        calc("-1e+9",         -32'sd1,           8'sd9, 1'b1);
        calc("0 e-9",          32'sd0,          -8'sd9, 1'b1);
        calc("0 e+9",          32'sd0,           8'sd9, 1'b1);

        $display("---- Invalid scales ----");
        known("K=-10",         32'sd1,         -8'sd10,  QNAN, 5'b00010);
        known("K=+10",         32'sd1,          8'sd10,  QNAN, 5'b00010);
        known("K=-128",       -32'sd5,          8'sh80,  QNAN, 5'b00010);
        known("K=+127",        32'sh7FFFFFFF,   8'sd127, QNAN, 5'b00010);
        known("S=0 K=+10",     32'sd0,          8'sd10,  QNAN, 5'b00010);

        $display("---- Back-to-back, no reset (stale result/flag checks) ----");
        calc("seq inexact",    32'sd1,          -8'sd1,  1'b1);
        calc("seq exact",      32'sd42,          8'sd0,  1'b1);
        calc("seq invalid",    32'sd42,          8'sd10, 1'b1);
        calc("seq after inv",  32'sd42,          8'sd0,  1'b1);
        calc("seq zero",       32'sd0,           8'sd0,  1'b1);
        calc("seq after zero",-32'sd2575,       -8'sd2,  1'b1);
        calc("seq repeat A",   32'sd85125,      -8'sd3,  1'b1);
        calc("seq repeat B",   32'sd85125,      -8'sd3,  1'b1);

        $display("---- Reset during a conversion ----");
        wait_ready();
        decimal_significand = 32'sh7FFFFFFF;
        decimal_scale       = -8'sd9;
        start = 1'b1;
        busy  = 1'b1;
        @(negedge clk);
        start = 1'b0;
        apply_reset();
        repeat (20) @(negedge clk);      // an aborted request must not finish
        calc("after mid reset", 32'sd42,         8'sd0,  1'b1);

        $display("---- %0d random calculated vectors (only failures print) ----", NUM_RANDOM);
        for (i = 0; i < NUM_RANDOM; i = i + 1) begin
            rs  = $random(seed);

            // Keep the shift count between 0 and 31
            tmp = ($random(seed) & 32'h7FFFFFFF) % 32;
            rs  = rs >>> tmp;            // spread across all magnitudes

            // Generate a legal decimal scale: -9 to +9
            tmp = ($random(seed) & 32'h7FFFFFFF) % 19;
            tmp = tmp - 9;
            rk  = tmp[7:0];

            calc("random", rs, rk, 1'b0);
        end

        repeat (20) @(negedge clk);
        $display("============================================================");
        $display("Vectors: %0d  passed: %0d  failed: %0d  protocol/testbench errors: %0d",
                 tests, passes, fails, protocol_errors);
        $display("Transactions with done still high one cycle later: %0d", level_done_seen);
        if (fails == 0 && protocol_errors == 0) begin
            $display("RESULT: PASS");
            $finish;
        end else begin
            $fatal(1, "RESULT: FAIL");
        end
    end

endmodule

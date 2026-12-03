`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 17:42:27
// Design Name: 
// Module Name: decimal_to_fp32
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


module decimal_to_fp32 (

    input wire clk,
    input wire rst_n,

    // External request interface
    input wire start,
    output wire ready,
    output reg done,

    // Decimal input: X = S * 10^K
    input wire signed [31:0] decimal_significand,
    input wire signed [7:0] decimal_scale,

    // Final IEEE-754 binary32 output
    output wire [31:0] fp32_result,

    // Status outputs
    output wire overflow_out,
    output wire underflow_out,
    output wire inexact_out,
    output wire invalid_out,
    output wire zero_out

);

    // =================================================
    // TOP-LEVEL FSM
    // =================================================

    localparam IDLE          = 4'd0;
    localparam SCALE_START   = 4'd1;
    localparam SCALE_WAIT    = 4'd2;
    localparam NORMAL_START  = 4'd3;
    localparam NORMAL_WAIT   = 4'd4;
    localparam FRACTION_START = 4'd5;
    localparam FRACTION_WAIT  = 4'd6;
    localparam ROUND_START   = 4'd7;
    localparam ROUND_WAIT    = 4'd8;
    localparam PACK_START    = 4'd9;
    localparam PACK_WAIT     = 4'd10;
    localparam COMPLETE      = 4'd11;

    reg [3:0] state;

    // Invalid-input bypass control
    reg bypass_invalid;

    assign ready = (state == IDLE);


    // =================================================
    // BLOCK A: DECIMAL INPUT CAPTURE
    // =================================================

    wire capture_start;
    wire capture_ready;
    wire capture_valid;

    wire capture_sign;
    wire [32:0] capture_magnitude;
    wire signed [7:0] capture_scale;
    wire capture_is_zero;

    // Capture only when the top-level engine accepts
    // a new external request.
    assign capture_start = start && ready && capture_ready;

    decimal_input_capture u_capture (

        .clk(clk),
        .rst_n(rst_n),

        .decimal_significand(decimal_significand),
        .decimal_scale(decimal_scale),

        .start(capture_start),
        .ready(capture_ready),

        .capture_valid(capture_valid),

        .sign_reg(capture_sign),
        .magnitude_reg(capture_magnitude),
        .scale_reg(capture_scale),

        .input_is_zero(capture_is_zero)

    );


    // =================================================
    // BLOCK B: DECIMAL SCALING
    // =================================================

    wire scale_start;
    wire scale_ready;
    wire scale_done;
    wire scale_invalid;

    wire [63:0] numerator;
    wire [63:0] denominator;
    wire scale_sign;

    assign scale_start =
        (state == SCALE_START) &&
        capture_valid &&
        scale_ready;

    decimal_scaling u_scaling (

        .clk(clk),
        .rst_n(rst_n),

        .start(scale_start),
        .ready(scale_ready),
        .done(scale_done),

        .sign_in(capture_sign),
        .magnitude_in(capture_magnitude),
        .scale_in(capture_scale),

        .numerator(numerator),
        .denominator(denominator),

        .sign_out(scale_sign),
        .invalid(scale_invalid)

    );


    // =================================================
    // BLOCK C: BINARY NORMALIZATION
    // Module name: decimal_normalise
    // =================================================

    wire normal_start;
    wire normal_ready;
    wire normal_done;
    wire normal_invalid;

    wire [63:0] normalized_numerator;
    wire [63:0] normalized_denominator;

    wire signed [7:0] normalized_exponent;

    wire normal_sign;
    wire normal_zero;

    assign normal_start =
        (state == NORMAL_START) &&
        normal_ready;

    decimal_normalise u_normalise (

        .clk(clk),
        .rst_n(rst_n),

        .start(normal_start),
        .ready(normal_ready),
        .done(normal_done),

        .numerator_in(numerator),
        .denominator_in(denominator),
        .sign_in(scale_sign),

        .normalized_numerator(normalized_numerator),
        .normalized_denominator(normalized_denominator),

        .exponent_out(normalized_exponent),

        .sign_out(normal_sign),
        .zero_out(normal_zero),
        .invalid(normal_invalid)

    );


    // =================================================
    // BLOCK D: FRACTION GENERATION
    // =================================================

    wire fraction_start;
    wire fraction_ready;
    wire fraction_done;
    wire fraction_invalid;

    wire [22:0] generated_fraction;

    wire generated_guard;
    wire generated_round;
    wire generated_sticky;

    wire signed [7:0] fraction_exponent;

    wire fraction_sign;
    wire fraction_zero;

    assign fraction_start =
        (state == FRACTION_START) &&
        fraction_ready;

    decimal_fraction_generate u_fraction_generate (

        .clk(clk),
        .rst_n(rst_n),

        .start(fraction_start),
        .ready(fraction_ready),
        .done(fraction_done),

        .normalized_numerator_in(normalized_numerator),
        .normalized_denominator_in(normalized_denominator),

        .exponent_in(normalized_exponent),
        .sign_in(normal_sign),

        .fraction_out(generated_fraction),

        .guard_bit(generated_guard),
        .round_bit(generated_round),
        .sticky_bit(generated_sticky),

        .exponent_out(fraction_exponent),
        .sign_out(fraction_sign),

        .zero_out(fraction_zero),
        .invalid(fraction_invalid)

    );


    // =================================================
    // BLOCK E: ROUNDING
    // =================================================

    wire round_start;
    wire round_ready;
    wire round_done;

    wire [22:0] rounded_fraction;
    wire signed [7:0] rounded_exponent;

    wire rounded_sign;
    wire rounded_zero;
    wire rounded_invalid;

    wire round_increment_unused;
    wire round_carry_unused;

    assign round_start =
        (state == ROUND_START) &&
        round_ready;

    decimal_round u_round (

        .clk(clk),
        .rst_n(rst_n),

        .start(round_start),
        .ready(round_ready),
        .done(round_done),

        .fraction_in(generated_fraction),

        .guard_bit_in(generated_guard),
        .round_bit_in(generated_round),
        .sticky_bit_in(generated_sticky),

        .exponent_in(fraction_exponent),
        .sign_in(fraction_sign),

        .zero_in(fraction_zero),
        .invalid_in(fraction_invalid),

        .fraction_out(rounded_fraction),
        .exponent_out(rounded_exponent),

        .sign_out(rounded_sign),
        .zero_out(rounded_zero),
        .invalid_out(rounded_invalid),

        .round_increment(round_increment_unused),
        .carry_out(round_carry_unused)

    );


    // =================================================
    // BLOCK F: IEEE-754 PACKING
    // =================================================

    wire pack_start;
    wire pack_ready;
    wire pack_done;

    wire [22:0] pack_fraction;
    wire signed [7:0] pack_exponent;

    wire pack_sign;
    wire pack_zero;
    wire pack_invalid;
    wire pack_inexact;

    // For an invalid decimal scale or invalid intermediate
    // result, bypass the arithmetic stages and produce NaN.

    assign pack_fraction =
        bypass_invalid ? 23'd0 : rounded_fraction;

    assign pack_exponent =
        bypass_invalid ? 8'sd0 : rounded_exponent;

    assign pack_sign =
        bypass_invalid ? capture_sign : rounded_sign;

    assign pack_zero =
        bypass_invalid ? 1'b0 : rounded_zero;

    assign pack_invalid =
        bypass_invalid ? 1'b1 : rounded_invalid;

    // Inexact is the OR of the GRS bits.
    assign pack_inexact =
        bypass_invalid ? 1'b0 :
        (generated_guard |
         generated_round |
         generated_sticky);

    assign pack_start =
        (state == PACK_START) &&
        pack_ready;

    decimal_pack u_pack (

        .clk(clk),
        .rst_n(rst_n),

        .start(pack_start),
        .ready(pack_ready),
        .done(pack_done),

        .fraction_in(pack_fraction),
        .exponent_in(pack_exponent),
        .sign_in(pack_sign),

        .zero_in(pack_zero),
        .invalid_in(pack_invalid),
        .inexact_in(pack_inexact),

        .fp32_result(fp32_result),

        .overflow_out(overflow_out),
        .underflow_out(underflow_out),
        .inexact_out(inexact_out),
        .invalid_out(invalid_out),
        .zero_out(zero_out)

    );


    // =================================================
    // TOP-LEVEL CONTROLLER
    // =================================================

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            done <= 1'b0;

            bypass_invalid <= 1'b0;

        end

        else begin

            // Default: done is a one-cycle pulse
            done <= 1'b0;

            case (state)

                // -------------------------------------
                // IDLE
                // -------------------------------------

                IDLE: begin

                    if (start && ready && capture_ready) begin

                        bypass_invalid <= 1'b0;

                        state <= SCALE_START;

                    end

                end


                // -------------------------------------
                // START BLOCK B
                // -------------------------------------

                SCALE_START: begin

                    if (capture_valid && scale_ready)
                        state <= SCALE_WAIT;

                end


                // -------------------------------------
                // WAIT FOR BLOCK B
                // -------------------------------------

                SCALE_WAIT: begin

                    if (scale_done) begin

                        if (scale_invalid) begin

                            bypass_invalid <= 1'b1;

                            state <= PACK_START;

                        end

                        else begin

                            bypass_invalid <= 1'b0;

                            state <= NORMAL_START;

                        end

                    end

                end


                // -------------------------------------
                // START BLOCK C
                // -------------------------------------

                NORMAL_START: begin

                    if (normal_ready)
                        state <= NORMAL_WAIT;

                end


                // -------------------------------------
                // WAIT FOR BLOCK C
                // -------------------------------------

                NORMAL_WAIT: begin

                    if (normal_done) begin

                        if (normal_invalid) begin

                            bypass_invalid <= 1'b1;

                            state <= PACK_START;

                        end

                        else begin

                            state <= FRACTION_START;

                        end

                    end

                end


                // -------------------------------------
                // START BLOCK D
                // -------------------------------------

                FRACTION_START: begin

                    if (fraction_ready)
                        state <= FRACTION_WAIT;

                end


                // -------------------------------------
                // WAIT FOR BLOCK D
                // -------------------------------------

                FRACTION_WAIT: begin

                    if (fraction_done) begin

                        if (fraction_invalid) begin

                            bypass_invalid <= 1'b1;

                            state <= PACK_START;

                        end

                        else begin

                            state <= ROUND_START;

                        end

                    end

                end


                // -------------------------------------
                // START BLOCK E
                // -------------------------------------

                ROUND_START: begin

                    if (round_ready)
                        state <= ROUND_WAIT;

                end


                // -------------------------------------
                // WAIT FOR BLOCK E
                // -------------------------------------

                ROUND_WAIT: begin

                    if (round_done) begin

                        bypass_invalid <= 1'b0;

                        state <= PACK_START;

                    end

                end


                // -------------------------------------
                // START BLOCK F
                // -------------------------------------

                PACK_START: begin

                    if (pack_ready)
                        state <= PACK_WAIT;

                end


                // -------------------------------------
                // WAIT FOR BLOCK F
                // -------------------------------------

                PACK_WAIT: begin

                    if (pack_done)
                        state <= COMPLETE;

                end


                // -------------------------------------
                // COMPLETE
                // -------------------------------------

                COMPLETE: begin

                    done <= 1'b1;

                    state <= IDLE;

                end


                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

endmodule


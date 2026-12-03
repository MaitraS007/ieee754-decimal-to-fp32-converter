`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 11:38:22
// Design Name: 
// Module Name: decimal_fraction_generate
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
module decimal_fraction_generate (

    input wire clk,
    input wire rst_n,

    // Control interface
    input wire start,
    output wire ready,
    output reg done,

    // Inputs from decimal_normalise
    input wire [63:0] normalized_numerator_in,
    input wire [63:0] normalized_denominator_in,

    input wire signed [7:0] exponent_in,
    input wire sign_in,

    // Generated binary fraction
    output reg [22:0] fraction_out,

    // Guard, Round and Sticky bits
    output reg guard_bit,
    output reg round_bit,
    output reg sticky_bit,

    // Pass-through information
    output reg signed [7:0] exponent_out,
    output reg sign_out,

    output reg zero_out,
    output reg invalid

);

    // ------------------------------------------------
    // FSM states
    // ------------------------------------------------

    localparam IDLE     = 2'b00;
    localparam GENERATE = 2'b01;
    localparam COMPLETE = 2'b10;

    reg [1:0] state;

    // ------------------------------------------------
    // Width-optimized iterative division datapath
    // ------------------------------------------------
    // Under the current FPU input contract:
    //   magnitude <= 2^31
    //   |decimal scale| <= 9
    // Therefore numerator and denominator entering this
    // block are both less than 2^61.
    //
    // The normalization invariant is:
    //   D <= N < 2D
    // Thus R=N-D satisfies 0<=R<D, and every generated
    // remainder remains less than D.
    //
    // V9 experiment: retain eight 8/6-bit segments, but use
    // hierarchical pair-group borrow lookahead. Segment borrow
    // generation is computed in parallel; adjacent segments are
    // combined into four pairs, and pair-boundary borrows are
    // resolved by a second lookahead level. The initial N-D
    // subtraction remains a separate dedicated operation.
    // ------------------------------------------------

    reg [60:0] remainder_reg;
    reg [60:0] denominator_reg;

    // 25 bits = 23 fraction + Guard + Round
    reg [24:0] fraction_shift;

    // Counts generated bits
    reg [4:0] bit_count;

    // ------------------------------------------------
    // Shifted remainder and extended denominator
    // ------------------------------------------------

    wire [61:0] remainder_shifted;
    assign remainder_shifted = {remainder_reg, 1'b0};

    wire [61:0] denominator_extended;
    assign denominator_extended = {1'b0, denominator_reg};

    // ------------------------------------------------
    // V9: Eight-segment iterative subtraction with pair-group borrow lookahead
    // Segment 0..6: 8 bits each; segment 7: 6 bits.
    // The initial N-D subtraction remains dedicated below
    // in the IDLE state. Only the iterative 2R-D operation
    // uses this segmented borrow-lookahead datapath.
    // ------------------------------------------------

    wire [7:0] rem_seg0, rem_seg1, rem_seg2, rem_seg3;
    wire [7:0] rem_seg4, rem_seg5, rem_seg6;
    wire [5:0] rem_seg7;

    wire [7:0] den_seg0, den_seg1, den_seg2, den_seg3;
    wire [7:0] den_seg4, den_seg5, den_seg6;
    wire [5:0] den_seg7;

    assign rem_seg0 = remainder_shifted[7:0];
    assign rem_seg1 = remainder_shifted[15:8];
    assign rem_seg2 = remainder_shifted[23:16];
    assign rem_seg3 = remainder_shifted[31:24];
    assign rem_seg4 = remainder_shifted[39:32];
    assign rem_seg5 = remainder_shifted[47:40];
    assign rem_seg6 = remainder_shifted[55:48];
    assign rem_seg7 = remainder_shifted[61:56];

    assign den_seg0 = denominator_extended[7:0];
    assign den_seg1 = denominator_extended[15:8];
    assign den_seg2 = denominator_extended[23:16];
    assign den_seg3 = denominator_extended[31:24];
    assign den_seg4 = denominator_extended[39:32];
    assign den_seg5 = denominator_extended[47:40];
    assign den_seg6 = denominator_extended[55:48];
    assign den_seg7 = denominator_extended[61:56];

    // Segment borrow generate and propagate:
    //   G[i] = (A[i] < B[i])
    //   P[i] = (A[i] == B[i])
    // For A-B-Bin, Bout = G | (P & Bin).
    //
    // V9 groups adjacent segments into four 2-segment groups.
    // Each pair produces a group generate/propagate term, then
    // a second lookahead level computes the borrow at each pair
    // boundary. This avoids the long fully-expanded expressions
    // used by V8 and limits repeated use of lower-segment terms.

    wire borrow_gen0, borrow_gen1, borrow_gen2, borrow_gen3;
    wire borrow_gen4, borrow_gen5, borrow_gen6, borrow_gen7;

    wire borrow_prop0, borrow_prop1, borrow_prop2, borrow_prop3;
    wire borrow_prop4, borrow_prop5, borrow_prop6, borrow_prop7;

    assign borrow_gen0 = (rem_seg0 < den_seg0);
    assign borrow_gen1 = (rem_seg1 < den_seg1);
    assign borrow_gen2 = (rem_seg2 < den_seg2);
    assign borrow_gen3 = (rem_seg3 < den_seg3);
    assign borrow_gen4 = (rem_seg4 < den_seg4);
    assign borrow_gen5 = (rem_seg5 < den_seg5);
    assign borrow_gen6 = (rem_seg6 < den_seg6);
    assign borrow_gen7 = (rem_seg7 < den_seg7);

    assign borrow_prop0 = (rem_seg0 == den_seg0);
    assign borrow_prop1 = (rem_seg1 == den_seg1);
    assign borrow_prop2 = (rem_seg2 == den_seg2);
    assign borrow_prop3 = (rem_seg3 == den_seg3);
    assign borrow_prop4 = (rem_seg4 == den_seg4);
    assign borrow_prop5 = (rem_seg5 == den_seg5);
    assign borrow_prop6 = (rem_seg6 == den_seg6);
    assign borrow_prop7 = (rem_seg7 == den_seg7);

    // ------------------------------------------------
    // Pair-group generate and propagate
    // ------------------------------------------------
    // Pair 0: segments 0 and 1
    // Pair 1: segments 2 and 3
    // Pair 2: segments 4 and 5
    // Pair 3: segments 6 and 7
    //
    // Gpair = Ghigh | (Phigh & Glow)
    // Ppair = Phigh & Plow

    wire pair_gen0, pair_gen1, pair_gen2, pair_gen3;
    wire pair_prop1, pair_prop2, pair_prop3;

    assign pair_gen0 = borrow_gen1 | (borrow_prop1 & borrow_gen0);
    assign pair_gen1 = borrow_gen3 | (borrow_prop3 & borrow_gen2);
    assign pair_gen2 = borrow_gen5 | (borrow_prop5 & borrow_gen4);
    assign pair_gen3 = borrow_gen7 | (borrow_prop7 & borrow_gen6);

    // Pair 0 starts with borrow-in = 0, so its propagate term
    // is not needed by the pair-boundary lookahead.
    assign pair_prop1 = borrow_prop3 & borrow_prop2;
    assign pair_prop2 = borrow_prop5 & borrow_prop4;
    assign pair_prop3 = borrow_prop7 & borrow_prop6;

    // ------------------------------------------------
    // Pair-boundary borrow lookahead
    // ------------------------------------------------
    // The initial borrow into pair 0 is zero.
    // Pair-boundary borrow-ins are expanded across four pairs.

    wire pair_borrow_in1, pair_borrow_in2, pair_borrow_in3;
    wire borrow_in1, borrow_in2, borrow_in3, borrow_in4;
    wire borrow_in5, borrow_in6, borrow_in7;
    wire borrow_out;

    assign pair_borrow_in1 = pair_gen0;

    assign pair_borrow_in2 = pair_gen1 |
                             (pair_prop1 & pair_gen0);

    assign pair_borrow_in3 = pair_gen2 |
                             (pair_prop2 & pair_gen1) |
                             (pair_prop2 & pair_prop1 & pair_gen0);

    // Borrow-ins for the eight local segment subtractors.
    assign borrow_in1 = borrow_gen0;
    assign borrow_in2 = pair_borrow_in1;
    assign borrow_in3 = borrow_gen2 | (borrow_prop2 & pair_borrow_in1);
    assign borrow_in4 = pair_borrow_in2;
    assign borrow_in5 = borrow_gen4 | (borrow_prop4 & pair_borrow_in2);
    assign borrow_in6 = pair_borrow_in3;
    assign borrow_in7 = borrow_gen6 | (borrow_prop6 & pair_borrow_in3);

    // Final borrow after pair 3.
    assign borrow_out = pair_gen3 | (pair_prop3 & pair_borrow_in3);

    // Local segment differences. Each result is modulo its segment width.
    wire [7:0] difference_seg0, difference_seg1, difference_seg2, difference_seg3;
    wire [7:0] difference_seg4, difference_seg5, difference_seg6;
    wire [5:0] difference_seg7;

    assign difference_seg0 = rem_seg0 - den_seg0;
    assign difference_seg1 = rem_seg1 - den_seg1 - borrow_in1;
    assign difference_seg2 = rem_seg2 - den_seg2 - borrow_in2;
    assign difference_seg3 = rem_seg3 - den_seg3 - borrow_in3;
    assign difference_seg4 = rem_seg4 - den_seg4 - borrow_in4;
    assign difference_seg5 = rem_seg5 - den_seg5 - borrow_in5;
    assign difference_seg6 = rem_seg6 - den_seg6 - borrow_in6;
    assign difference_seg7 = rem_seg7 - den_seg7 - borrow_in7;

    wire [61:0] trial_difference;
    assign trial_difference = {difference_seg7, difference_seg6,
                               difference_seg5, difference_seg4,
                               difference_seg3, difference_seg2,
                               difference_seg1, difference_seg0};

    // No final borrow means 2R >= D, so emit a one.
    wire generated_bit;
    assign generated_bit = ~borrow_out;

    // The normalized remainder remains less than D < 2^61.
    wire [60:0] remainder_next;
    assign remainder_next = generated_bit ?
                            trial_difference[60:0] :
                            remainder_shifted[60:0];

    // ------------------------------------------------
    // Ready signal
    // ------------------------------------------------

    assign ready = (state == IDLE);

    // ------------------------------------------------
    // Sequential logic
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            remainder_reg   <= 61'd0;
            denominator_reg <= 61'd1;

            fraction_shift <= 25'd0;
            bit_count      <= 5'd0;

            fraction_out <= 23'd0;

            guard_bit  <= 1'b0;
            round_bit  <= 1'b0;
            sticky_bit <= 1'b0;

            exponent_out <= 8'sd0;
            sign_out     <= 1'b0;

            zero_out <= 1'b0;

            done    <= 1'b0;
            invalid <= 1'b0;

        end

        else begin

            // Default pulse outputs
            done    <= 1'b0;
            invalid <= 1'b0;

            case (state)

                // ---------------------------------
                // IDLE: Capture normalized input
                // ---------------------------------
                IDLE: begin

                    if (start && ready) begin

                        sign_out <= sign_in;
                        exponent_out <= exponent_in;

                        // Clear previous result
                        fraction_shift <= 25'd0;
                        fraction_out   <= 23'd0;

                        guard_bit  <= 1'b0;
                        round_bit  <= 1'b0;
                        sticky_bit <= 1'b0;

                        zero_out <= 1'b0;

                        // Reject values outside the current
                        // 61-bit normalized input contract.
                        if ((normalized_numerator_in[63:61] != 3'b000) ||
                            (normalized_denominator_in[63:61] != 3'b000)) begin

                            invalid <= 1'b1;
                            done    <= 1'b1;

                        end

                        // Zero denominator protection
                        else if (normalized_denominator_in[60:0] == 61'd0) begin

                            invalid <= 1'b1;
                            done    <= 1'b1;

                        end

                        // Zero input special case
                        else if (normalized_numerator_in[60:0] == 61'd0) begin

                            zero_out <= 1'b1;
                            exponent_out <= 8'sd0;

                            remainder_reg <= 61'd0;

                            state <= COMPLETE;

                        end

                        // Valid normalized input: D <= N < 2D
                        else begin

                            // Remove implicit leading one: R = N - D
                            remainder_reg <=
                                normalized_numerator_in[60:0] -
                                normalized_denominator_in[60:0];

                            denominator_reg <=
                                normalized_denominator_in[60:0];

                            bit_count <= 5'd25;

                            state <= GENERATE;

                        end

                    end

                end

                // ---------------------------------
                // GENERATE: Generate one bit/cycle
                // ---------------------------------

                GENERATE: begin

                    remainder_reg <= remainder_next;

                    fraction_shift <=
                        {fraction_shift[23:0], generated_bit};

                    bit_count <= bit_count - 1'b1;

                    // Last of 25 bits
                    if (bit_count == 5'd1) begin

                        state <= COMPLETE;

                    end

                end

                // ---------------------------------
                // COMPLETE: Publish fraction and GRS
                // ---------------------------------

                COMPLETE: begin

                    fraction_out <= fraction_shift[24:2];

                    guard_bit <= fraction_shift[1];
                    round_bit <= fraction_shift[0];

                    // Sticky represents all remaining fractional bits.
                    sticky_bit <= (remainder_reg != 61'd0);

                    done  <= 1'b1;
                    state <= IDLE;

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

endmodule










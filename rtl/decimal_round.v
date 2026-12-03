`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 14:08:27
// Design Name: 
// Module Name: decimal_round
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

module decimal_round (

    input wire clk,
    input wire rst_n,

    // Control interface
    input wire start,
    output wire ready,
    output reg done,

    // Inputs from Block D
    input wire [22:0] fraction_in,

    input wire guard_bit_in,
    input wire round_bit_in,
    input wire sticky_bit_in,

    input wire signed [7:0] exponent_in,
    input wire sign_in,

    input wire zero_in,
    input wire invalid_in,

    // Rounded outputs
    output reg [22:0] fraction_out,
    output reg signed [7:0] exponent_out,

    output reg sign_out,
    output reg zero_out,
    output reg invalid_out,

    // Debug/status outputs
    output reg round_increment,
    output reg carry_out

);

    // ---------------------------------------------
    // FSM state definitions
    // ---------------------------------------------

    localparam IDLE     = 2'b00;
    localparam ROUND    = 2'b01;
    localparam COMPLETE = 2'b10;

    reg [1:0] state;

    // ---------------------------------------------
    // Internal input registers
    // ---------------------------------------------

    reg [22:0] fraction_reg;

    reg guard_reg;
    reg round_reg;
    reg sticky_reg;

    reg signed [7:0] exponent_reg;

    reg sign_reg;
    reg zero_reg;
    reg invalid_reg;

    // ---------------------------------------------
    // Rounding decision logic
    // ---------------------------------------------

    wire increment_comb;

    assign increment_comb =
        guard_reg &
        (round_reg | sticky_reg | fraction_reg[0]);

    // ---------------------------------------------
    // 24-bit rounding adder
    // ---------------------------------------------

    wire [23:0] rounded_sum;

    assign rounded_sum =
        {1'b0, fraction_reg} +
        {23'd0, increment_comb};

    // ---------------------------------------------
    // Ready signal
    // ---------------------------------------------

    assign ready = (state == IDLE);

    // ---------------------------------------------
    // Sequential logic
    // ---------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            fraction_reg <= 23'd0;

            guard_reg  <= 1'b0;
            round_reg  <= 1'b0;
            sticky_reg <= 1'b0;

            exponent_reg <= 8'sd0;

            sign_reg    <= 1'b0;
            zero_reg    <= 1'b0;
            invalid_reg <= 1'b0;

            fraction_out <= 23'd0;
            exponent_out <= 8'sd0;

            sign_out    <= 1'b0;
            zero_out    <= 1'b0;
            invalid_out <= 1'b0;

            round_increment <= 1'b0;
            carry_out       <= 1'b0;

            done <= 1'b0;

        end

        else begin

            done <= 1'b0;

            case (state)

                // ---------------------------------
                // IDLE: Capture Block D outputs
                // ---------------------------------

                IDLE: begin

                    if (start && ready) begin

                        fraction_reg <= fraction_in;

                        guard_reg  <= guard_bit_in;
                        round_reg  <= round_bit_in;
                        sticky_reg <= sticky_bit_in;

                        exponent_reg <= exponent_in;

                        sign_reg    <= sign_in;
                        zero_reg    <= zero_in;
                        invalid_reg <= invalid_in;

                        state <= ROUND;

                    end

                end

                // ---------------------------------
                // ROUND: Apply RNE rounding
                // ---------------------------------

                ROUND: begin

                    sign_out <= sign_reg;

                    // Invalid input has priority
                    if (invalid_reg) begin

                        fraction_out <= 23'd0;
                        exponent_out <= 8'sd0;

                        zero_out    <= 1'b0;
                        invalid_out <= 1'b1;

                        round_increment <= 1'b0;
                        carry_out       <= 1'b0;

                    end

                    // Zero input requires no rounding
                    else if (zero_reg) begin

                        fraction_out <= 23'd0;
                        exponent_out <= 8'sd0;

                        zero_out    <= 1'b1;
                        invalid_out <= 1'b0;

                        round_increment <= 1'b0;
                        carry_out       <= 1'b0;

                    end

                    else begin

                        // Store rounded fraction
                        fraction_out <= rounded_sum[22:0];

                        // Store rounding increment decision
                        round_increment <= increment_comb;

                        // Detect carry from 23-bit fraction
                        carry_out <= rounded_sum[23];

                        // Increment exponent if carry occurs
                        if (rounded_sum[23])
                            exponent_out <=
                                exponent_reg + 8'sd1;
                        else
                            exponent_out <= exponent_reg;

                        zero_out    <= 1'b0;
                        invalid_out <= 1'b0;

                    end

                    state <= COMPLETE;

                end

                // ---------------------------------
                // COMPLETE: Signal result available
                // ---------------------------------

                COMPLETE: begin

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




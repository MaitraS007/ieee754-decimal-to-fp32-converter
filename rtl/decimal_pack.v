`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 30.11.2026 17:31:41
// Design Name: 
// Module Name: decimal_pack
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

module decimal_pack (

    input wire clk,
    input wire rst_n,

    // Control interface
    input wire start,
    output wire ready,
    output reg done,

    // Inputs from Block E
    input wire [22:0] fraction_in,
    input wire signed [7:0] exponent_in,
    input wire sign_in,

    input wire zero_in,
    input wire invalid_in,

    // Inexact information from Block D GRS bits
    input wire inexact_in,

    // Final IEEE-754 result
    output reg [31:0] fp32_result,

    // Status flags
    output reg overflow_out,
    output reg underflow_out,
    output reg inexact_out,
    output reg invalid_out,
    output reg zero_out

);

    // ---------------------------------------------
    // FSM state definitions
    // ---------------------------------------------

    localparam IDLE     = 2'b00;
    localparam PACK     = 2'b01;
    localparam COMPLETE = 2'b10;

    reg [1:0] state;

    // ---------------------------------------------
    // Input registers
    // ---------------------------------------------

    reg [22:0] fraction_reg;
    reg signed [7:0] exponent_reg;

    reg sign_reg;
    reg zero_reg;
    reg invalid_reg;
    reg inexact_reg;

    // ---------------------------------------------
    // Exponent bias calculation
    // ---------------------------------------------

    // Extend signed exponent to 9 bits
    wire signed [8:0] exponent_extended;

    assign exponent_extended =
        {exponent_reg[7], exponent_reg};

    // Add IEEE-754 binary32 exponent bias
    wire signed [8:0] biased_exponent;

    assign biased_exponent =
        exponent_extended + 9'sd127;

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
            exponent_reg <= 8'sd0;

            sign_reg    <= 1'b0;
            zero_reg    <= 1'b0;
            invalid_reg <= 1'b0;
            inexact_reg <= 1'b0;

            fp32_result <= 32'd0;

            overflow_out  <= 1'b0;
            underflow_out <= 1'b0;
            inexact_out   <= 1'b0;
            invalid_out   <= 1'b0;
            zero_out      <= 1'b0;

            done <= 1'b0;

        end

        else begin

            // Default pulse output
            done <= 1'b0;

            case (state)

                // ---------------------------------
                // IDLE: Capture input fields
                // ---------------------------------

                IDLE: begin

                    if (start && ready) begin

                        fraction_reg <= fraction_in;
                        exponent_reg <= exponent_in;

                        sign_reg    <= sign_in;
                        zero_reg    <= zero_in;
                        invalid_reg <= invalid_in;
                        inexact_reg <= inexact_in;

                        state <= PACK;

                    end

                end

                // ---------------------------------
                // PACK: Construct IEEE-754 word
                // ---------------------------------

                PACK: begin

                    // Default status values
                    overflow_out  <= 1'b0;
                    underflow_out <= 1'b0;
                    inexact_out   <= 1'b0;
                    invalid_out   <= 1'b0;
                    zero_out      <= 1'b0;

                    // Preserve the sign in all cases
                    // where a signed result is returned.

                    // Case 1: Invalid decimal input
                    if (invalid_reg) begin

                        // Canonical quiet NaN
                        fp32_result <= 32'h7FC00000;

                        invalid_out <= 1'b1;

                    end

                    // Case 2: Zero input
                    else if (zero_reg) begin

                        // Preserve positive or negative zero
                        fp32_result <= {
                            sign_reg,
                            8'h00,
                            23'h000000
                        };

                        zero_out <= 1'b1;

                    end

                    // Case 3: Underflow
                    else if (biased_exponent <= 9'sd0) begin

                        // Simplified fallback: flush to signed zero.
                        // Gradual subnormal generation is not implemented.
                        fp32_result <= {
                            sign_reg,
                            31'd0
                        };

                        underflow_out <= 1'b1;
                        inexact_out   <= 1'b1;

                    end

                    // Case 4: Overflow
                    else if (biased_exponent >= 9'sd255) begin

                        // IEEE-754 infinity
                        fp32_result <= {
                            sign_reg,
                            8'hFF,
                            23'h000000
                        };

                        overflow_out <= 1'b1;
                        inexact_out  <= 1'b1;

                    end

                    // Case 5: Normal finite number
                    else begin

                        // Concatenate sign, biased exponent,
                        // and rounded fraction.
                        fp32_result <= {
                            sign_reg,
                            biased_exponent[7:0],
                            fraction_reg
                        };

                        inexact_out <= inexact_reg;

                    end

                    state <= COMPLETE;

                end

                // ---------------------------------
                // COMPLETE: Signal result ready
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


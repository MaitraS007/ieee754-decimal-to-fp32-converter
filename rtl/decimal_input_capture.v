`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 25.11.2026 17:27:42
// Design Name: 
// Module Name: decimal_input_capture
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


module decimal_input_capture(
    input  wire clk,
    input  wire rst_n,

    // Decimal input
    input  wire signed [31:0] decimal_significand,
    input  wire signed [7:0]  decimal_scale,

    // Input handshake
    input  wire start,
    output wire ready,
    output reg  capture_valid,

    // Captured values
    output reg         sign_reg,
    output reg  [32:0] magnitude_reg,
    output reg  signed [7:0] scale_reg,
    output wire        input_is_zero

    );
     // ---------------------------------------------
    // 1. Sign extension
    // ---------------------------------------------

    wire signed [32:0] significand_extended;

    assign significand_extended =
        {decimal_significand[31], decimal_significand};


    // ---------------------------------------------
    // 2. Absolute magnitude calculation
    // ---------------------------------------------

    wire [32:0] magnitude_next;

    assign magnitude_next =
        decimal_significand[31] ?
        -significand_extended :
         significand_extended;


    // ---------------------------------------------
    // 3. Input handshake
    // ---------------------------------------------

    // This capture stage can accept one input
    // on every clock cycle.
    assign ready = 1'b1;


    // ---------------------------------------------
    // 4. Sequential input capture
    // ---------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            sign_reg      <= 1'b0;
            magnitude_reg <= 33'b0;
            scale_reg     <= 8'sd0;
            capture_valid <= 1'b0;

        end
        else begin

            // Default: valid is a one-cycle pulse
            capture_valid <= 1'b0;

            if (start && ready) begin

                sign_reg      <= decimal_significand[31];
                magnitude_reg <= magnitude_next;
                scale_reg     <= decimal_scale;

                capture_valid <= 1'b1;

            end

        end

    end


    // ---------------------------------------------
    // 5. Zero detection
    // ---------------------------------------------

    assign input_is_zero = (magnitude_reg == 33'd0);

endmodule


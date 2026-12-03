`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 25.11.2026 19:52:57
// Design Name: 
// Module Name: decimal_scaling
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



module decimal_scaling(
    input wire clk,
    input wire rst_n,

    // Control interface
    input wire start,
    output wire ready,
    output reg done,

    // Inputs from decimal_input_capture
    input wire sign_in,
    input wire [32:0] magnitude_in,
    input wire signed [7:0] scale_in,

    // Outputs for the next stage
    output reg [63:0] numerator,
    output reg [63:0] denominator,
    output reg sign_out,
    output reg invalid
);

    // ------------------------------------------------
    // FSM state definitions
    // ------------------------------------------------

    localparam IDLE     = 2'b00;
    localparam SCALE    = 2'b01;
    localparam COMPLETE = 2'b10;

    reg [1:0] state;

    // ------------------------------------------------
    // Internal control registers
    // ------------------------------------------------

    reg [3:0] scale_count;
    reg scale_negative;

    wire [7:0] scale_abs;

    assign scale_abs = scale_in[7] ?
                       (~scale_in + 8'd1) :
                        scale_in[7:0];

    // ------------------------------------------------
    // Separate width-optimized datapaths
    // ------------------------------------------------

    // Numerator:
    // Maximum supported value:
    // 2^31 * 10^9 < 2^61

    wire [60:0] numerator_scaled;

    assign numerator_scaled =
          (numerator[60:0] << 3)
        + (numerator[60:0] << 1);


    // Denominator:
    // Maximum supported value:
    // 10^9 < 2^30

    wire [29:0] denominator_scaled;

    assign denominator_scaled =
          (denominator[29:0] << 3)
        + (denominator[29:0] << 1);


    // ------------------------------------------------
    // Ready signal
    // ------------------------------------------------

    assign ready = (state == IDLE);


    // ------------------------------------------------
    // Sequential logic
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state           <= IDLE;
            numerator       <= 64'd0;
            denominator     <= 64'd1;
            sign_out        <= 1'b0;
            scale_count     <= 4'd0;
            scale_negative  <= 1'b0;
            done            <= 1'b0;
            invalid         <= 1'b0;

        end
        else begin

            // Default pulse outputs
            done    <= 1'b0;
            invalid <= 1'b0;

            case (state)

                // ------------------------------------
                // IDLE: Capture incoming values
                // ------------------------------------

                IDLE: begin

                    if (start && ready) begin

                        // Supported scale range: -9 to +9
                        if ((scale_in < -8'sd9) ||
                            (scale_in >  8'sd9)) begin

                            numerator   <= 64'd0;
                            denominator <= 64'd1;
                            sign_out    <= 1'b0;

                            invalid <= 1'b1;
                            done    <= 1'b1;

                        end
                        else begin

                            // Initialize rational number
                            numerator   <= {31'd0, magnitude_in};
                            denominator <= 64'd1;

                            // Preserve sign
                            sign_out <= sign_in;

                            // Store scale direction
                            scale_negative <= scale_in[7];

                            // Store iteration count
                            scale_count <= scale_abs[3:0];

                            if (scale_abs == 8'd0)
                                state <= COMPLETE;
                            else
                                state <= SCALE;

                        end

                    end

                end


                // ------------------------------------
                // SCALE: Multiply by 10 per cycle
                // ------------------------------------

                SCALE: begin

                    if (scale_negative) begin

                        // Update only denominator
                        denominator <= {34'd0, denominator_scaled};

                    end
                    else begin

                        // Update only numerator
                        numerator <= {3'd0, numerator_scaled};

                    end

                    scale_count <= scale_count - 1'b1;

                    if (scale_count == 4'd1)
                        state <= COMPLETE;

                end


                // ------------------------------------
                // COMPLETE: Signal result availability
                // ------------------------------------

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


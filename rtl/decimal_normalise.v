`timescale 1ns / 1ps
module decimal_normalise (
    input wire clk,
    input wire rst_n,

    // Control interface
    input wire start,
    output wire ready,
    output reg done,

    // Inputs from decimal_scaling
    input wire [63:0] numerator_in,
    input wire [63:0] denominator_in,
    input wire sign_in,

    // Normalized outputs
    output wire [63:0] normalized_numerator,
    output wire [63:0] normalized_denominator,
    output reg signed [7:0] exponent_out,

    output reg sign_out,
    output reg zero_out,
    output reg invalid
);

    // ------------------------------------------------
    // FSM states (unchanged from CV4)
    // ------------------------------------------------
    localparam IDLE     = 2'b00;
    localparam COMPARE  = 2'b01;
    localparam DECIDE   = 2'b10;
    localparam COMPLETE = 2'b11;

    reg [1:0] state;

    // Physical storage is split into four 16-bit banks. The module
    // outputs remain the same 64-bit buses through the concatenations below.
    reg [15:0] normalized_numerator_b0;
    reg [15:0] normalized_numerator_b1;
    reg [15:0] normalized_numerator_b2;
    reg [15:0] normalized_numerator_b3;

    reg [15:0] normalized_denominator_b0;
    reg [15:0] normalized_denominator_b1;
    reg [15:0] normalized_denominator_b2;
    reg [15:0] normalized_denominator_b3;

    assign normalized_numerator = {normalized_numerator_b3,
                                   normalized_numerator_b2,
                                   normalized_numerator_b1,
                                   normalized_numerator_b0};

    assign normalized_denominator = {normalized_denominator_b3,
                                     normalized_denominator_b2,
                                     normalized_denominator_b1,
                                     normalized_denominator_b0};

    // ------------------------------------------------
    // Comparison datapath
    // ------------------------------------------------
    wire [64:0] numerator_extended;
    wire [64:0] denominator_twice;

    assign numerator_extended = {1'b0, normalized_numerator};
    assign denominator_twice  = {1'b0, normalized_denominator} << 1;

    wire numerator_lt;
    wire numerator_ge_2d;

    assign numerator_lt   = (normalized_numerator < normalized_denominator);
    assign numerator_ge_2d = (numerator_extended >= denominator_twice);

    // ------------------------------------------------
    // Localized control replicas
    // Each IDLE replica drives only one 16-bit register bank's
    // load path. Each shift enable drives only one 16-bit bank.
    // DONT_TOUCH prevents equivalent control flops from being
    // merged back into one high-fanout control register.
    // ------------------------------------------------

    (* DONT_TOUCH = "TRUE" *) reg num_idle_b0;
    (* DONT_TOUCH = "TRUE" *) reg num_idle_b1;
    (* DONT_TOUCH = "TRUE" *) reg num_idle_b2;
    (* DONT_TOUCH = "TRUE" *) reg num_idle_b3;

    (* DONT_TOUCH = "TRUE" *) reg den_idle_b0;
    (* DONT_TOUCH = "TRUE" *) reg den_idle_b1;
    (* DONT_TOUCH = "TRUE" *) reg den_idle_b2;
    (* DONT_TOUCH = "TRUE" *) reg den_idle_b3;

    (* DONT_TOUCH = "TRUE" *) reg num_shift_b0;
    (* DONT_TOUCH = "TRUE" *) reg num_shift_b1;
    (* DONT_TOUCH = "TRUE" *) reg num_shift_b2;
    (* DONT_TOUCH = "TRUE" *) reg num_shift_b3;

    (* DONT_TOUCH = "TRUE" *) reg den_shift_b0;
    (* DONT_TOUCH = "TRUE" *) reg den_shift_b1;
    (* DONT_TOUCH = "TRUE" *) reg den_shift_b2;
    (* DONT_TOUCH = "TRUE" *) reg den_shift_b3;

    // Mirror the IDLE condition in local registers. These replicas
    // are set/cleared on the same transitions as the main FSM.
    // Invalid-denominator transactions remain in IDLE, matching CV4.
    wire valid_denominator_accept;
    assign valid_denominator_accept =
        (state == IDLE) && start && (denominator_in != 64'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) num_idle_b0 <= 1'b1;
        else if (valid_denominator_accept) num_idle_b0 <= 1'b0;
        else if (state == COMPLETE) num_idle_b0 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) num_idle_b1 <= 1'b1;
        else if (valid_denominator_accept) num_idle_b1 <= 1'b0;
        else if (state == COMPLETE) num_idle_b1 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) num_idle_b2 <= 1'b1;
        else if (valid_denominator_accept) num_idle_b2 <= 1'b0;
        else if (state == COMPLETE) num_idle_b2 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) num_idle_b3 <= 1'b1;
        else if (valid_denominator_accept) num_idle_b3 <= 1'b0;
        else if (state == COMPLETE) num_idle_b3 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) den_idle_b0 <= 1'b1;
        else if (valid_denominator_accept) den_idle_b0 <= 1'b0;
        else if (state == COMPLETE) den_idle_b0 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) den_idle_b1 <= 1'b1;
        else if (valid_denominator_accept) den_idle_b1 <= 1'b0;
        else if (state == COMPLETE) den_idle_b1 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) den_idle_b2 <= 1'b1;
        else if (valid_denominator_accept) den_idle_b2 <= 1'b0;
        else if (state == COMPLETE) den_idle_b2 <= 1'b1;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) den_idle_b3 <= 1'b1;
        else if (valid_denominator_accept) den_idle_b3 <= 1'b0;
        else if (state == COMPLETE) den_idle_b3 <= 1'b1;
    end

    // Registered local shift enables are produced in COMPARE and
    // consumed in DECIDE, preserving CV4's compare/decide sequencing.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            num_shift_b0 <= 1'b0;
            num_shift_b1 <= 1'b0;
            num_shift_b2 <= 1'b0;
            num_shift_b3 <= 1'b0;
            den_shift_b0 <= 1'b0;
            den_shift_b1 <= 1'b0;
            den_shift_b2 <= 1'b0;
            den_shift_b3 <= 1'b0;
        end else begin
            num_shift_b0 <= 1'b0;
            num_shift_b1 <= 1'b0;
            num_shift_b2 <= 1'b0;
            num_shift_b3 <= 1'b0;
            den_shift_b0 <= 1'b0;
            den_shift_b1 <= 1'b0;
            den_shift_b2 <= 1'b0;
            den_shift_b3 <= 1'b0;

            if (state == COMPARE) begin
                num_shift_b0 <= numerator_lt;
                num_shift_b1 <= numerator_lt;
                num_shift_b2 <= numerator_lt;
                num_shift_b3 <= numerator_lt;
                den_shift_b0 <= numerator_ge_2d;
                den_shift_b1 <= numerator_ge_2d;
                den_shift_b2 <= numerator_ge_2d;
                den_shift_b3 <= numerator_ge_2d;
            end
        end
    end

    // ------------------------------------------------
    // Normalized numerator: four independently controlled banks
    // Each local control cone drives only one 16-bit bank.
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_numerator_b0 <= 16'd0;
        else if (num_idle_b0 && start)
            normalized_numerator_b0 <=
                (denominator_in == 64'd0) ? 16'd0 : numerator_in[15:0];
        else if (num_shift_b0)
            normalized_numerator_b0 <= {normalized_numerator_b0[14:0], 1'b0};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_numerator_b1 <= 16'd0;
        else if (num_idle_b1 && start)
            normalized_numerator_b1 <=
                (denominator_in == 64'd0) ? 16'd0 : numerator_in[31:16];
        else if (num_shift_b1)
            normalized_numerator_b1 <= {normalized_numerator_b1[14:0], normalized_numerator_b0[15]};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_numerator_b2 <= 16'd0;
        else if (num_idle_b2 && start)
            normalized_numerator_b2 <=
                (denominator_in == 64'd0) ? 16'd0 : numerator_in[47:32];
        else if (num_shift_b2)
            normalized_numerator_b2 <= {normalized_numerator_b2[14:0], normalized_numerator_b1[15]};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_numerator_b3 <= 16'd0;
        else if (num_idle_b3 && start)
            normalized_numerator_b3 <=
                (denominator_in == 64'd0) ? 16'd0 : numerator_in[63:48];
        else if (num_shift_b3)
            normalized_numerator_b3 <= {normalized_numerator_b3[14:0], normalized_numerator_b2[15]};
    end

    // ------------------------------------------------
    // Normalized denominator: four independently controlled banks
    // Reset/default invalid-denominator value is exactly 64'd1.
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_denominator_b0 <= 16'd1;
        else if (den_idle_b0 && start)
            normalized_denominator_b0 <=
                (denominator_in == 64'd0) ? 16'd1 : denominator_in[15:0];
        else if (den_shift_b0)
            normalized_denominator_b0 <= {normalized_denominator_b0[14:0], 1'b0};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_denominator_b1 <= 16'd0;
        else if (den_idle_b1 && start)
            normalized_denominator_b1 <=
                (denominator_in == 64'd0) ? 16'd0 : denominator_in[31:16];
        else if (den_shift_b1)
            normalized_denominator_b1 <= {normalized_denominator_b1[14:0], normalized_denominator_b0[15]};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_denominator_b2 <= 16'd0;
        else if (den_idle_b2 && start)
            normalized_denominator_b2 <=
                (denominator_in == 64'd0) ? 16'd0 : denominator_in[47:32];
        else if (den_shift_b2)
            normalized_denominator_b2 <= {normalized_denominator_b2[14:0], normalized_denominator_b1[15]};
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            normalized_denominator_b3 <= 16'd0;
        else if (den_idle_b3 && start)
            normalized_denominator_b3 <=
                (denominator_in == 64'd0) ? 16'd0 : denominator_in[63:48];
        else if (den_shift_b3)
            normalized_denominator_b3 <= {normalized_denominator_b3[14:0], normalized_denominator_b2[15]};
    end

    // ------------------------------------------------
    // Main FSM and status outputs
    // ------------------------------------------------

    assign ready = (state == IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            exponent_out <= 8'sd0;
            sign_out   <= 1'b0;
            zero_out   <= 1'b0;
            done       <= 1'b0;
            invalid    <= 1'b0;
        end else begin
            done    <= 1'b0;
            invalid <= 1'b0;

            case (state)
                IDLE: begin
                    if (start && ready) begin
                        sign_out <= sign_in;
                        exponent_out <= 8'sd0;

                        if (denominator_in == 64'd0) begin
                            zero_out <= 1'b0;
                            invalid  <= 1'b1;
                            done     <= 1'b1;
                        end else if (numerator_in == 64'd0) begin
                            zero_out <= 1'b1;
                            state <= COMPLETE;
                        end else begin
                            zero_out <= 1'b0;
                            state <= COMPARE;
                        end
                    end
                end

                COMPARE: begin
                    state <= DECIDE;
                end

                DECIDE: begin
                    if (num_shift_b0) begin
                        exponent_out <= exponent_out - 8'sd1;
                        state <= COMPARE;
                    end else if (den_shift_b0) begin
                        exponent_out <= exponent_out + 8'sd1;
                        state <= COMPARE;
                    end else begin
                        state <= COMPLETE;
                    end
                end

                COMPLETE: begin
                    done <= 1'b1;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule


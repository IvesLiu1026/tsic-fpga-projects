`timescale 1ns/1ps

// Time-multiplex three HUD conversions through one sequential BCD unit.
// A complete refresh takes 63 pixel clocks, far less than one video frame.
module bit_nut_hud_bcd (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire [19:0] total_score,
    input  wire [19:0] banked_score,
    input  wire [6:0]  seconds_left,
    output reg  [23:0] total_bcd,
    output reg  [23:0] banked_bcd,
    output reg  [7:0]  seconds_bcd
);
    localparam JOB_IDLE  = 2'd0;
    localparam JOB_TOTAL = 2'd1;
    localparam JOB_BANK  = 2'd2;
    localparam JOB_TIME  = 2'd3;

    reg [1:0] job;
    reg start;
    reg [19:0] binary;
    wire [23:0] converted;
    wire busy;
    wire done;

    reg [19:0] total_latched;
    reg [19:0] banked_latched;
    reg [6:0] seconds_latched;

    bin2bcd_seq #(
        .BIN_BITS(20),
        .DIGITS(6),
        .COUNT_BITS(5)
    ) u_converter (
        .clk(clk),
        .resetn(resetn),
        .start(start),
        .binary(binary),
        .bcd(converted),
        .busy(busy),
        .done(done)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            job <= JOB_IDLE;
            start <= 1'b0;
            binary <= 20'd0;
            total_latched <= 20'd0;
            banked_latched <= 20'd0;
            seconds_latched <= 7'd90;
            total_bcd <= 24'd0;
            banked_bcd <= 24'd0;
            seconds_bcd <= 8'h90;
        end else begin
            start <= 1'b0;
            if (frame_tick && job == JOB_IDLE && !busy) begin
                total_latched <= total_score;
                banked_latched <= banked_score;
                seconds_latched <= seconds_left;
                binary <= total_score;
                start <= 1'b1;
                job <= JOB_TOTAL;
            end else if (done) begin
                case (job)
                    JOB_TOTAL: begin
                        total_bcd <= converted;
                        binary <= banked_latched;
                        start <= 1'b1;
                        job <= JOB_BANK;
                    end
                    JOB_BANK: begin
                        banked_bcd <= converted;
                        binary <= {13'd0, seconds_latched};
                        start <= 1'b1;
                        job <= JOB_TIME;
                    end
                    JOB_TIME: begin
                        seconds_bcd <= converted[7:0];
                        job <= JOB_IDLE;
                    end
                    default: job <= JOB_IDLE;
                endcase
            end
        end
    end
endmodule

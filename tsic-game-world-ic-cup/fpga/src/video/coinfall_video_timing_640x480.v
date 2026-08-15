`timescale 1ns/1ps

// Exact 640x480p60 timing. Vertical blanking needs ten bits because the
// standard frame has 525 total lines.
module coinfall_video_timing_640x480 (
    input  wire       clk,
    input  wire       resetn,
    output reg  [9:0] x,
    output reg  [9:0] y,
    output wire       active,
    output wire       hsync_n,
    output wire       vsync_n,
    output wire       frame_tick
);
    localparam [9:0] H_ACTIVE = 10'd640;
    localparam [9:0] H_FRONT  = 10'd16;
    localparam [9:0] H_SYNC   = 10'd96;
    localparam [9:0] H_TOTAL  = 10'd800;
    localparam [9:0] V_ACTIVE = 10'd480;
    localparam [9:0] V_FRONT  = 10'd10;
    localparam [9:0] V_SYNC   = 10'd2;
    localparam [9:0] V_TOTAL  = 10'd525;

    always @(posedge clk) begin
        if (!resetn) begin
            x <= 0;
            y <= 0;
        end else if (x == H_TOTAL-1'b1) begin
            x <= 0;
            if (y == V_TOTAL-1'b1)
                y <= 0;
            else
                y <= y + 1'b1;
        end else begin
            x <= x + 1'b1;
        end
    end

    assign active = x < H_ACTIVE && y < V_ACTIVE;
    assign hsync_n = ~(
        x >= H_ACTIVE+H_FRONT &&
        x < H_ACTIVE+H_FRONT+H_SYNC
    );
    assign vsync_n = ~(
        y >= V_ACTIVE+V_FRONT &&
        y < V_ACTIVE+V_FRONT+V_SYNC
    );
    assign frame_tick = x == 0 && y == 0;
endmodule

`timescale 1ns/1ps

module video_timing_640x480 (
    input  wire       clk,
    input  wire       resetn,
    output reg  [9:0] x,
    output reg  [8:0] y,
    output wire       active,
    output wire       hsync_n,
    output wire       vsync_n,
    output wire       frame_tick
);
    localparam H_ACTIVE=640, H_FRONT=16, H_SYNC=96, H_TOTAL=800;
    localparam V_ACTIVE=480, V_FRONT=10, V_SYNC=2,  V_TOTAL=525;

    always @(posedge clk) begin
        if (!resetn) begin
            x <= 10'd0;
            y <= 9'd0;
        end else if (x == H_TOTAL-1) begin
            x <= 10'd0;
            if (y == V_TOTAL-1) y <= 9'd0;
            else y <= y + 1'b1;
        end else begin
            x <= x + 1'b1;
        end
    end

    assign active = (x < H_ACTIVE) && (y < V_ACTIVE);
    assign hsync_n = ~((x >= H_ACTIVE+H_FRONT) && (x < H_ACTIVE+H_FRONT+H_SYNC));
    assign vsync_n = ~((y >= V_ACTIVE+V_FRONT) && (y < V_ACTIVE+V_FRONT+V_SYNC));
    assign frame_tick = (x == 0) && (y == 0);
endmodule

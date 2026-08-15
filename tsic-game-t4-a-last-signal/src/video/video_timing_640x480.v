`timescale 1ns/1ps

module video_timing_640x480 (
    input  wire       clk,
    input  wire       resetn,
    output reg  [9:0] x,
    output reg  [9:0] y,
    output wire       active,
    output wire       hsync_n,
    output wire       vsync_n,
    output reg        frame_tick
);
    localparam H_ACTIVE = 640;
    localparam H_FRONT  = 16;
    localparam H_SYNC   = 96;
    localparam H_TOTAL  = 800;
    localparam V_ACTIVE = 480;
    localparam V_FRONT  = 10;
    localparam V_SYNC   = 2;
    localparam V_TOTAL  = 525;

    always @(posedge clk) begin
        if (!resetn) begin
            x <= 10'd0;
            y <= 10'd0;
            frame_tick <= 1'b0;
        end else begin
            // Register the once-per-frame enable at the wrap edge.  The pulse
            // is observed alongside the new (0,0) coordinate, but its fanout
            // no longer includes the wide x/y equality decoder in every game
            // state's score and collision path.
            frame_tick <= (x == H_TOTAL - 1) && (y == V_TOTAL - 1);
            if (x == H_TOTAL - 1) begin
                x <= 10'd0;
                if (y == V_TOTAL - 1)
                    y <= 10'd0;
                else
                    y <= y + 1'b1;
            end else begin
                x <= x + 1'b1;
            end
        end
    end

    assign active = (x < H_ACTIVE) && (y < V_ACTIVE);
    assign hsync_n = ~((x >= H_ACTIVE + H_FRONT) &&
                       (x < H_ACTIVE + H_FRONT + H_SYNC));
    assign vsync_n = ~((y >= V_ACTIVE + V_FRONT) &&
                       (y < V_ACTIVE + V_FRONT + V_SYNC));
endmodule

`timescale 1ns/1ps

// Standard 640x480p60 timing at a 25.2 MHz pixel clock.
module bit_nut_video_timing_640x480 (
    input  wire       clk,
    input  wire       resetn,
    output reg  [9:0] pixel_x,
    output reg  [9:0] pixel_y,
    output wire       de,
    output wire       hsync_n,
    output wire       vsync_n,
    output wire       frame_tick
);
    localparam H_ACTIVE = 640;
    localparam H_FRONT  = 16;
    localparam H_SYNC   = 96;
    localparam H_TOTAL  = 800;
    localparam V_ACTIVE = 480;
    localparam V_FRONT  = 10;
    localparam V_SYNC   = 2;
    localparam V_TOTAL  = 525;

    assign de = (pixel_x < H_ACTIVE) && (pixel_y < V_ACTIVE);
    assign hsync_n = !((pixel_x >= H_ACTIVE + H_FRONT) &&
                       (pixel_x < H_ACTIVE + H_FRONT + H_SYNC));
    assign vsync_n = !((pixel_y >= V_ACTIVE + V_FRONT) &&
                       (pixel_y < V_ACTIVE + V_FRONT + V_SYNC));
    assign frame_tick = (pixel_x == 10'd0) && (pixel_y == 10'd0);

    always @(posedge clk) begin
        if (!resetn) begin
            pixel_x <= 10'd0;
            pixel_y <= 10'd0;
        end else if (pixel_x == H_TOTAL - 1) begin
            pixel_x <= 10'd0;
            if (pixel_y == V_TOTAL - 1)
                pixel_y <= 10'd0;
            else
                pixel_y <= pixel_y + 1'b1;
        end else begin
            pixel_x <= pixel_x + 1'b1;
        end
    end
endmodule

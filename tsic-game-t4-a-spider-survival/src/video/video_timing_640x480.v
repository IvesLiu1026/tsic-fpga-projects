`timescale 1ns/1ps

// Exact 640x480@60 VGA timing at a 25.2 MHz pixel clock.  Coordinates cover
// the complete 800x525 raster so simulation can verify blanking and sync.
module video_timing_640x480 (
    input  wire       clk,
    input  wire       resetn,
    output reg  [9:0] pixel_x,
    output reg  [9:0] pixel_y,
    output wire       active,
    output wire       hsync_n,
    output wire       vsync_n,
    output reg        frame_tick
);
    localparam integer H_ACTIVE = 640;
    localparam integer H_FRONT  = 16;
    localparam integer H_SYNC   = 96;
    localparam integer H_TOTAL  = 800;
    localparam integer V_ACTIVE = 480;
    localparam integer V_FRONT  = 10;
    localparam integer V_SYNC   = 2;
    localparam integer V_TOTAL  = 525;

    always @(posedge clk) begin
        if (!resetn) begin
            pixel_x   <= 10'd0;
            pixel_y   <= 10'd0;
            frame_tick <= 1'b0;
        end else begin
            // Raise the registered enable on the final blanking pixel.  The
            // state machine consumes it on the following wrap edge, so pixel
            // 0,0 and the rest of the new frame see one atomic state snapshot.
            frame_tick <= (pixel_x == H_TOTAL - 2) &&
                          (pixel_y == V_TOTAL - 1);
            if (pixel_x == H_TOTAL - 1) begin
                pixel_x <= 10'd0;
                if (pixel_y == V_TOTAL - 1)
                    pixel_y <= 10'd0;
                else
                    pixel_y <= pixel_y + 1'b1;
            end else begin
                pixel_x <= pixel_x + 1'b1;
            end
        end
    end

    assign active = (pixel_x < H_ACTIVE) && (pixel_y < V_ACTIVE);
    assign hsync_n = ~((pixel_x >= H_ACTIVE + H_FRONT) &&
                       (pixel_x <  H_ACTIVE + H_FRONT + H_SYNC));
    assign vsync_n = ~((pixel_y >= V_ACTIVE + V_FRONT) &&
                       (pixel_y <  V_ACTIVE + V_FRONT + V_SYNC));
endmodule

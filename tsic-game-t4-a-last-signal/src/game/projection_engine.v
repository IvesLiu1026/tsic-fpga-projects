`timescale 1ns/1ps

// One shared quadratic projector.  last_signal_state feeds all six rows to
// this instance sequentially; a production build therefore needs only one
// 8x8 multiplier/DSP rather than one multiplier per object.
module projection_engine (
    input  wire       clk,
    input  wire       resetn,
    input  wire       start,
    input  wire [7:0] depth,
    output reg        busy,
    output reg        done,
    output reg  [7:0] screen_y,
    output reg  [7:0] lane_spread,
    output reg  [3:0] scale
);
    reg [15:0] depth_squared;
    reg [7:0] depth_hold;
    wire [15:0] square_value;

    last_signal_square8x8 u_square (
        .value(depth),
        .square(square_value)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            depth_squared <= 16'd0;
            depth_hold    <= 8'd0;
            busy          <= 1'b0;
            done          <= 1'b0;
            screen_y      <= 8'd70;
            lane_spread   <= 8'd8;
            scale         <= 4'd1;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                depth_squared <= square_value;
                depth_hold    <= depth;
                busy          <= 1'b1;
            end else if (busy) begin
                screen_y    <= 8'd70 + depth_squared[15:9] + depth_squared[15:11];
                lane_spread <= 8'd8 + {1'b0, depth_hold[7:1]};
                scale       <= 4'd1 + {1'b0, depth_hold[7:5]};
                busy        <= 1'b0;
                done        <= 1'b1;
            end
        end
    end
endmodule

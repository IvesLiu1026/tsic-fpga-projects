`timescale 1ns/1ps

module collision_rules (
    input  wire       crossing,
    input  wire [1:0] player_lane,
    input  wire       jump_active,
    input  wire       slide_active,
    input  wire       phase_active,
    input  wire [2:0] obstacle_mask,
    input  wire [2:0] coin_mask,
    input  wire       obstacle_kind,
    output reg        collect,
    output reg        crash,
    output reg        style_clear,
    output reg        phase_clear,
    output reg        near_miss
);
    reg [2:0] lane_bit;
    reg [2:0] adjacent;

    always @* begin
        lane_bit = (player_lane == 0) ? 3'b001 :
                   (player_lane == 1) ? 3'b010 : 3'b100;
        adjacent = (lane_bit << 1) | (lane_bit >> 1);
        collect = 1'b0;
        crash = 1'b0;
        style_clear = 1'b0;
        phase_clear = 1'b0;
        near_miss = 1'b0;
        if (crossing) begin
            collect = |(coin_mask & lane_bit);
            if (|(obstacle_mask & lane_bit)) begin
                if ((!obstacle_kind && jump_active) ||
                    ( obstacle_kind && slide_active))
                    style_clear = 1'b1;
                else if (phase_active)
                    phase_clear = 1'b1;
                else
                    crash = 1'b1;
            end else if (|(obstacle_mask & adjacent)) begin
                near_miss = 1'b1;
            end
        end
    end
endmodule

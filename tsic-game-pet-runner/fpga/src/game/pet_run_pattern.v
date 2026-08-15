`timescale 1ns/1ps
`include "game/pet_run_defs.vh"

// Ten hand-authored movement phrases. Jelly routes are compressed into at
// most three 16-pixel-spaced segments instead of storing every pickup.
module pet_run_pattern (
    input  wire [3:0]  pattern_id,
    output reg  [8:0]  core_width,
    output reg  [2:0]  route_valid,
    output reg  [26:0] route_base_bus,
    output reg  [14:0] route_count_bus,
    output reg  [11:0] route_profile_bus,
    output reg  [4:0]  jelly_count,
    output reg  [2:0]  hazard_valid,
    output reg  [8:0]  hazard_type_bus,
    output reg  [26:0] hazard_x_bus,
    output reg  [20:0] hazard_width_bus
);
    task set_route;
        input integer slot;
        input [8:0] base;
        input [4:0] count;
        input [3:0] profile;
        begin
            route_valid[slot] = 1'b1;
            route_base_bus[slot*9 +: 9] = base;
            route_count_bus[slot*5 +: 5] = count;
            route_profile_bus[slot*4 +: 4] = profile;
        end
    endtask

    task set_hazard;
        input integer slot;
        input [2:0] kind;
        input [8:0] xoff;
        input [6:0] width;
        begin
            hazard_valid[slot] = 1'b1;
            hazard_type_bus[slot*3 +: 3] = kind;
            hazard_x_bus[slot*9 +: 9] = xoff;
            hazard_width_bus[slot*7 +: 7] = width;
        end
    endtask

    always @* begin
        core_width = 9'd128;
        route_valid = 3'b000;
        route_base_bus = 27'd0;
        route_count_bus = 15'd0;
        route_profile_bus = 12'd0;
        jelly_count = 5'd0;
        hazard_valid = 3'b000;
        hazard_type_bus = 9'd0;
        hazard_x_bus = 27'd0;
        hazard_width_bus = 21'd0;

        case (pattern_id)
            4'd0: begin // JELLY ARC
                core_width = 9'd128;
                jelly_count = 5'd7;
                set_route(0, 9'd16, 5'd7, `PR_PROFILE_L7);
            end
            4'd1: begin // QUICK HOP
                core_width = 9'd152;
                jelly_count = 5'd7;
                set_route(0, 9'd32, 5'd7, `PR_PROFILE_L7);
                set_hazard(0, `PR_HAZ_CRATE, 9'd64, 7'd20);
            end
            4'd2: begin // DUCK LINE
                core_width = 9'd160;
                jelly_count = 5'd6;
                set_route(0, 9'd48, 5'd6, `PR_PROFILE_LINE);
                set_hazard(0, `PR_HAZ_SIGN, 9'd72, 7'd34);
            end
            4'd3: begin // DOUBLE TAP
                core_width = 9'd208;
                jelly_count = 5'd8;
                set_route(0, 9'd48, 5'd8, `PR_PROFILE_H8);
                set_hazard(0, `PR_HAZ_WALL, 9'd96, 7'd28);
            end
            4'd4: begin // TWO BEAT
                core_width = 9'd224;
                jelly_count = 5'd10;
                set_route(0, 9'd16, 5'd5, `PR_PROFILE_L5);
                set_route(1, 9'd112, 5'd5, `PR_PROFILE_L5);
                set_hazard(0, `PR_HAZ_CRATE, 9'd48, 7'd20);
                set_hazard(1, `PR_HAZ_SPIKES, 9'd144, 7'd30);
            end
            4'd5: begin // SNAP DOWN
                core_width = 9'd256;
                jelly_count = 5'd11;
                set_route(0, 9'd16, 5'd6, `PR_PROFILE_L6);
                set_route(1, 9'd128, 5'd5, `PR_PROFILE_LINE);
                set_hazard(0, `PR_HAZ_CRATE, 9'd48, 7'd20);
                set_hazard(1, `PR_HAZ_SIGN, 9'd160, 7'd34);
            end
            4'd6: begin // MOON GAP
                core_width = 9'd240;
                jelly_count = 5'd8;
                set_route(0, 9'd48, 5'd8, `PR_PROFILE_G8);
                set_hazard(0, `PR_HAZ_PIT, 9'd72, 7'd96);
            end
            4'd7: begin // LATE SECOND
                core_width = 9'd272;
                jelly_count = 5'd9;
                set_route(0, 9'd32, 5'd9, `PR_PROFILE_H9);
                set_hazard(0, `PR_HAZ_CRATE, 9'd64, 7'd20);
                set_hazard(1, `PR_HAZ_WALL, 9'd152, 7'd28);
            end
            4'd8: begin // NIGHT GAUNTLET
                core_width = 9'd344;
                jelly_count = 5'd16;
                set_route(0, 9'd16, 5'd4, `PR_PROFILE_LOW4);
                set_route(1, 9'd96, 5'd7, `PR_PROFILE_H7);
                set_route(2, 9'd240, 5'd5, `PR_PROFILE_LINE);
                set_hazard(0, `PR_HAZ_SPIKES, 9'd40, 7'd30);
                set_hazard(1, `PR_HAZ_WALL, 9'd144, 7'd28);
                set_hazard(2, `PR_HAZ_SIGN, 9'd264, 7'd34);
            end
            4'd9: begin // NEEDLE ROUTE
                core_width = 9'd336;
                jelly_count = 5'd18;
                set_route(0, 9'd16, 5'd7, `PR_PROFILE_G7);
                set_route(1, 9'd128, 5'd5, `PR_PROFILE_L5);
                set_route(2, 9'd224, 5'd6, `PR_PROFILE_LINE);
                set_hazard(0, `PR_HAZ_PIT, 9'd40, 7'd80);
                set_hazard(1, `PR_HAZ_CRATE, 9'd152, 7'd20);
                set_hazard(2, `PR_HAZ_SIGN, 9'd248, 7'd34);
            end
            default: begin
                core_width = 9'd128;
                jelly_count = 5'd7;
                set_route(0, 9'd16, 5'd7, `PR_PROFILE_L7);
            end
        endcase
    end
endmodule

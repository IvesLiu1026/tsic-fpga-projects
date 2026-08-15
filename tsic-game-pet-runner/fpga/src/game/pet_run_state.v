`timescale 1ns/1ps
`include "game/pet_run_defs.vh"

module pet_run_state (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire        btn_jump,
    input  wire        btn_slide,
    input  wire        btn_pause,

    output reg  [1:0]  state,
    output reg  [15:0] frame_id,
    output reg  [11:0] player_y_q4,
    output reg  signed [8:0] player_vy_q4,
    output reg  [1:0]  jump_count,
    output reg  [5:0]  air_frames,
    output reg  [5:0]  slide_timer,
    output reg  [6:0]  inv_timer,
    output reg         shield,
    output reg  [8:0]  magnet_timer,
    output reg  [8:0]  double_timer,
    output reg  [4:0]  spin_timer,
    output reg  [13:0] energy_q4,
    output reg  [11:0] jelly_total,
    output reg  [6:0]  combo,
    output reg  [23:0] score,
    output reg  [23:0] high_score,
    output reg  [15:0] travel,
    output reg  [9:0]  scroll,
    output reg  [4:0]  collect_flash,
    output reg  [4:0]  hit_flash,
    output reg  [6:0]  pattern_flash,

    output reg         pattern_active,
    output reg  [3:0]  pattern_id,
    output reg  signed [11:0] pattern_origin,
    output reg  [17:0] jelly_collected,
    output reg  [2:0]  hazard_hit,
    output reg         power_present,
    output reg  [1:0]  power_kind,
    output reg         power_got,
    output reg         food_present,
    output reg         food_got,

    output wire [8:0]  core_width,
    output wire [8:0]  total_width,
    output wire [2:0]  route_valid,
    output wire [26:0] route_base_bus,
    output wire [14:0] route_count_bus,
    output wire [11:0] route_profile_bus,
    output wire [4:0]  pattern_jelly_count,
    output wire [2:0]  hazard_valid,
    output wire [8:0]  hazard_type_bus,
    output wire [26:0] hazard_x_bus,
    output wire [20:0] hazard_width_bus,
    output wire [8:0]  power_xoff,
    output wire [8:0]  food_xoff,
    output wire [1:0]  tier,
    output wire [2:0]  speed
);
    localparam [11:0] GROUND_Q4 = 12'd2656;
    localparam [13:0] ENERGY_MAX = 14'd16000;

    reg prev_jump, prev_slide, prev_pause;
    reg jump_pending, slide_pending, pause_pending;
    reg [3:0] slide_buffer;
    reg [7:0] combo_clock;
    reg [5:0] spawn_gap;
    reg [2:0] pattern_cursor;
    reg [7:0] pattern_number;
    reg [1:0] item_mod3, food_mod4, next_power_kind;
    reg [5:0] pause_hold;
    reg scan_active;
    reg [4:0] scan_index;
    reg signed [12:0] scan_origin;
    reg [7:0] scan_player_y;
    reg scan_slide;

    wire jump_rise = btn_jump & ~prev_jump;
    wire slide_rise = btn_slide & ~prev_slide;
    wire pause_rise = btn_pause & ~prev_pause;
    wire jump_event = jump_pending | jump_rise;
    wire slide_event = slide_pending | slide_rise;
    wire pause_event = pause_pending | pause_rise;

    assign tier = travel >= 16'd2500 ? 2'd3 :
                  travel >= 16'd1250 ? 2'd2 :
                  travel >= 16'd460  ? 2'd1 : 2'd0;
    assign speed = travel >= 16'd4000 ? 3'd4 :
                   travel >= 16'd1250 ? 3'd3 : 3'd2;
    assign power_xoff = core_width + 9'd24;
    assign food_xoff = core_width + (power_present ? 9'd72 : 9'd24);
    assign total_width = core_width
                       + (power_present ? 9'd48 : 9'd0)
                       + (food_present ? 9'd48 : 9'd0);

    pet_run_pattern u_pattern (
        .pattern_id(pattern_id),
        .core_width(core_width),
        .route_valid(route_valid),
        .route_base_bus(route_base_bus),
        .route_count_bus(route_count_bus),
        .route_profile_bus(route_profile_bus),
        .jelly_count(pattern_jelly_count),
        .hazard_valid(hazard_valid),
        .hazard_type_bus(hazard_type_bus),
        .hazard_x_bus(hazard_x_bus),
        .hazard_width_bus(hazard_width_bus)
    );

    function [3:0] select_pattern;
        input [1:0] in_tier;
        input [2:0] cursor;
        begin
            case ({in_tier, cursor})
                5'b00_000: select_pattern=4'd0;
                5'b00_001: select_pattern=4'd1;
                5'b00_010: select_pattern=4'd2;
                5'b00_011: select_pattern=4'd0;
                5'b00_100: select_pattern=4'd1;
                5'b00_101: select_pattern=4'd2;
                5'b00_110: select_pattern=4'd1;
                5'b00_111: select_pattern=4'd0;
                5'b01_000: select_pattern=4'd3;
                5'b01_001: select_pattern=4'd4;
                5'b01_010: select_pattern=4'd1;
                5'b01_011: select_pattern=4'd2;
                5'b01_100: select_pattern=4'd3;
                5'b01_101: select_pattern=4'd4;
                5'b01_110: select_pattern=4'd0;
                5'b01_111: select_pattern=4'd2;
                5'b10_000: select_pattern=4'd5;
                5'b10_001: select_pattern=4'd6;
                5'b10_010: select_pattern=4'd7;
                5'b10_011: select_pattern=4'd3;
                5'b10_100: select_pattern=4'd5;
                5'b10_101: select_pattern=4'd4;
                5'b10_110: select_pattern=4'd6;
                5'b10_111: select_pattern=4'd7;
                5'b11_000: select_pattern=4'd8;
                5'b11_001: select_pattern=4'd9;
                5'b11_010: select_pattern=4'd7;
                5'b11_011: select_pattern=4'd6;
                5'b11_100: select_pattern=4'd8;
                5'b11_101: select_pattern=4'd5;
                5'b11_110: select_pattern=4'd9;
                default:   select_pattern=4'd4;
            endcase
        end
    endfunction

    function [7:0] profile_y;
        input [3:0] profile;
        input [4:0] index;
        begin
            profile_y = 8'd170;
            case (profile)
                `PR_PROFILE_LINE: profile_y = 8'd183;
                `PR_PROFILE_L7: case (index)
                    0:profile_y=170; 1:profile_y=155; 2:profile_y=145;
                    3:profile_y=140; 4:profile_y=145; 5:profile_y=155;
                    default:profile_y=170; endcase
                `PR_PROFILE_L6: case (index)
                    0:profile_y=170; 1:profile_y=153; 2:profile_y=143;
                    3:profile_y=143; 4:profile_y=153; default:profile_y=170; endcase
                `PR_PROFILE_L5: case (index)
                    0:profile_y=170; 1:profile_y=151; 2:profile_y=142;
                    3:profile_y=151; default:profile_y=170; endcase
                `PR_PROFILE_H8: case (index)
                    0:profile_y=166; 1:profile_y=143; 2:profile_y=123; 3:profile_y=108;
                    4:profile_y=108; 5:profile_y=123; 6:profile_y=143;
                    default:profile_y=166; endcase
                `PR_PROFILE_H9: case (index)
                    0:profile_y=170; 1:profile_y=148; 2:profile_y=130; 3:profile_y=115;
                    4:profile_y=108; 5:profile_y=115; 6:profile_y=130; 7:profile_y=148;
                    default:profile_y=170; endcase
                `PR_PROFILE_G8: case (index)
                    0:profile_y=170; 1:profile_y=142; 2:profile_y=119; 3:profile_y=104;
                    4:profile_y=104; 5:profile_y=119; 6:profile_y=142;
                    default:profile_y=170; endcase
                `PR_PROFILE_H7: case (index)
                    0:profile_y=168; 1:profile_y=144; 2:profile_y=125;
                    3:profile_y=112; 4:profile_y=125; 5:profile_y=144;
                    default:profile_y=168; endcase
                `PR_PROFILE_G7: case (index)
                    0:profile_y=168; 1:profile_y=141; 2:profile_y=120;
                    3:profile_y=108; 4:profile_y=120; 5:profile_y=141;
                    default:profile_y=168; endcase
                `PR_PROFILE_LOW4: case (index)
                    0:profile_y=170; 1:profile_y=153; 2:profile_y=153;
                    default:profile_y=170; endcase
                default: profile_y = 8'd170;
            endcase
        end
    endfunction

    function [9:0] jelly_points;
        input [6:0] new_combo;
        begin
            if (new_combo >= 7'd96) jelly_points = 10'd900;
            else if (new_combo >= 7'd84) jelly_points = 10'd800;
            else if (new_combo >= 7'd72) jelly_points = 10'd700;
            else if (new_combo >= 7'd60) jelly_points = 10'd600;
            else if (new_combo >= 7'd48) jelly_points = 10'd500;
            else if (new_combo >= 7'd36) jelly_points = 10'd400;
            else if (new_combo >= 7'd24) jelly_points = 10'd300;
            else if (new_combo >= 7'd12) jelly_points = 10'd200;
            else jelly_points = 10'd100;
        end
    endfunction

    task start_run;
        begin
            state <= `PR_STATE_PLAY;
            frame_id <= 16'd0;
            player_y_q4 <= GROUND_Q4;
            player_vy_q4 <= 9'sd0;
            jump_count <= 2'd0;
            air_frames <= 6'd0;
            slide_timer <= 6'd0;
            slide_buffer <= 4'd0;
            inv_timer <= 7'd0;
            shield <= 1'b0;
            magnet_timer <= 9'd0;
            double_timer <= 9'd0;
            spin_timer <= 5'd0;
            energy_q4 <= ENERGY_MAX;
            jelly_total <= 12'd0;
            combo <= 7'd0;
            combo_clock <= 8'd0;
            score <= 24'd0;
            travel <= 16'd0;
            scroll <= 10'd0;
            collect_flash <= 5'd0;
            hit_flash <= 5'd0;
            pattern_flash <= 7'd70;
            pattern_active <= 1'b0;
            pattern_id <= 4'd0;
            pattern_origin <= 12'sd328;
            jelly_collected <= 18'd0;
            hazard_hit <= 3'd0;
            power_present <= 1'b0;
            power_kind <= `PR_POWER_MAGNET;
            power_got <= 1'b0;
            food_present <= 1'b0;
            food_got <= 1'b0;
            spawn_gap <= 6'd34;
            pattern_cursor <= 3'd0;
            pattern_number <= 8'd0;
            item_mod3 <= 2'd0;
            food_mod4 <= 2'd0;
            next_power_kind <= `PR_POWER_MAGNET;
            pause_hold <= 6'd0;
            scan_active <= 1'b0;
            scan_index <= 5'd0;
            scan_origin <= 13'sd0;
            scan_player_y <= `PR_PLAYER_GROUND;
            scan_slide <= 1'b0;
        end
    endtask

    integer i;
    integer route_index;
    integer local_index;
    integer prefix_count;
    integer player_y_int;
    integer player_top;
    integer player_bottom;
    integer jelly_y_int;
    reg [8:0] route_base_work;
    reg [4:0] route_count_work;
    reg [3:0] route_profile_work;
    reg [8:0] jelly_xoff_work;
    reg signed [12:0] jelly_world_x;
    reg signed [12:0] object_world_x;
    reg signed [12:0] origin_work;
    reg signed [12:0] y_work;
    reg signed [8:0] vy_work;
    reg [1:0] jump_work;
    reg [5:0] air_work, slide_work;
    reg [3:0] slide_buffer_work;
    reg [6:0] inv_work, combo_work;
    reg [8:0] magnet_work, double_work;
    reg shield_work;
    reg [13:0] energy_work;
    reg [23:0] score_work;
    reg [11:0] jelly_total_work;
    reg [7:0] combo_clock_work;
    reg [17:0] jelly_bits_work;
    reg [2:0] hazard_bits_work;
    reg power_got_work, food_got_work;
    reg [2:0] hazard_kind_work;
    reg [6:0] hazard_width_work;
    reg [8:0] hazard_xoff_work;
    reg hazard_collision;
    reg hit_taken_work;
    reg expired_work;
    reg [9:0] points_work;

    always @(posedge clk) begin
        if (!resetn) begin
            state <= `PR_STATE_TITLE;
            frame_id <= 16'd0;
            player_y_q4 <= GROUND_Q4;
            player_vy_q4 <= 9'sd0;
            jump_count <= 2'd0;
            air_frames <= 6'd0;
            slide_timer <= 6'd0;
            slide_buffer <= 4'd0;
            inv_timer <= 7'd0;
            shield <= 1'b0;
            magnet_timer <= 9'd0;
            double_timer <= 9'd0;
            spin_timer <= 5'd0;
            energy_q4 <= ENERGY_MAX;
            jelly_total <= 12'd0;
            combo <= 7'd0;
            combo_clock <= 8'd0;
            score <= 24'd0;
            high_score <= 24'd0;
            travel <= 16'd0;
            scroll <= 10'd0;
            collect_flash <= 5'd0;
            hit_flash <= 5'd0;
            pattern_flash <= 7'd0;
            pattern_active <= 1'b0;
            pattern_id <= 4'd0;
            pattern_origin <= 12'sd328;
            jelly_collected <= 18'd0;
            hazard_hit <= 3'd0;
            power_present <= 1'b0;
            power_kind <= `PR_POWER_MAGNET;
            power_got <= 1'b0;
            food_present <= 1'b0;
            food_got <= 1'b0;
            spawn_gap <= 6'd34;
            pattern_cursor <= 3'd0;
            pattern_number <= 8'd0;
            item_mod3 <= 2'd0;
            food_mod4 <= 2'd0;
            next_power_kind <= `PR_POWER_MAGNET;
            pause_hold <= 6'd0;
            scan_active <= 1'b0;
            scan_index <= 5'd0;
            scan_origin <= 13'sd0;
            scan_player_y <= `PR_PLAYER_GROUND;
            scan_slide <= 1'b0;
            prev_jump <= 1'b0;
            prev_slide <= 1'b0;
            prev_pause <= 1'b0;
            jump_pending <= 1'b0;
            slide_pending <= 1'b0;
            pause_pending <= 1'b0;
        end else begin
            prev_jump <= btn_jump;
            prev_slide <= btn_slide;
            prev_pause <= btn_pause;
            if (jump_rise) jump_pending <= 1'b1;
            if (slide_rise) slide_pending <= 1'b1;
            if (pause_rise) pause_pending <= 1'b1;

            if (frame_tick) begin
                jump_pending <= 1'b0;
                slide_pending <= 1'b0;
                pause_pending <= 1'b0;
                scan_active <= 1'b0;
                frame_id <= frame_id + 1'b1;

                if (collect_flash != 0) collect_flash <= collect_flash - 1'b1;
                if (hit_flash != 0) hit_flash <= hit_flash - 1'b1;
                if (pattern_flash != 0) pattern_flash <= pattern_flash - 1'b1;

                case (state)
                    `PR_STATE_TITLE: begin
                        if (jump_event || slide_event || pause_event)
                            start_run();
                    end

                    `PR_STATE_PAUSE: begin
                        if (btn_pause) begin
                            if (pause_hold < 6'd60) pause_hold <= pause_hold + 1'b1;
                            if (pause_hold == 6'd59) state <= `PR_STATE_TITLE;
                        end else begin
                            pause_hold <= 6'd0;
                        end
                        if (pause_event) begin
                            state <= `PR_STATE_PLAY;
                            pause_hold <= 6'd0;
                        end
                    end

                    `PR_STATE_OVER: begin
                        if (jump_event || slide_event || pause_event)
                            start_run();
                    end

                    default: begin // PLAY
                        if (pause_event) begin
                            state <= `PR_STATE_PAUSE;
                            pause_hold <= 6'd0;
                        end else begin
                            y_work = $signed({1'b0, player_y_q4});
                            vy_work = player_vy_q4;
                            jump_work = jump_count;
                            air_work = air_frames;
                            slide_work = slide_timer;
                            slide_buffer_work = slide_buffer;
                            inv_work = inv_timer;
                            magnet_work = magnet_timer;
                            double_work = double_timer;
                            shield_work = shield;
                            energy_work = energy_q4;
                            score_work = score + (double_timer != 0 ? 24'd2 : 24'd1);
                            jelly_total_work = jelly_total;
                            combo_work = combo;
                            combo_clock_work = combo_clock;
                            jelly_bits_work = jelly_collected;
                            hazard_bits_work = hazard_hit;
                            power_got_work = power_got;
                            food_got_work = food_got;
                            expired_work = 1'b0;
                            hit_taken_work = 1'b0;

                            if (slide_work != 0) slide_work = slide_work - 1'b1;
                            if (inv_work != 0) inv_work = inv_work - 1'b1;
                            if (magnet_work != 0) magnet_work = magnet_work - 1'b1;
                            if (double_work != 0) double_work = double_work - 1'b1;
                            if (spin_timer != 0) spin_timer <= spin_timer - 1'b1;
                            if (combo_clock_work != 0)
                                combo_clock_work = combo_clock_work - 1'b1;
                            else if (combo_work != 0 && frame_id[4:0] == 5'd0)
                                combo_work = combo_work - 1'b1;

                            if (slide_event) slide_buffer_work = 4'd9;
                            if (slide_buffer_work != 0)
                                slide_buffer_work = slide_buffer_work - 1'b1;

                            if (jump_event) begin
                                if (y_work >= $signed({1'b0, GROUND_Q4})) begin
                                    vy_work = -9'sd88;
                                    jump_work = 2'd1;
                                    slide_work = 6'd0;
                                end else if (jump_work == 2'd1 && air_work >= 6'd4) begin
                                    vy_work = -9'sd80;
                                    jump_work = 2'd2;
                                    spin_timer <= 5'd22;
                                end
                            end

                            if (btn_jump && vy_work < 0)
                                vy_work = vy_work + 9'sd3;
                            else
                                vy_work = vy_work + 9'sd6;
                            if (vy_work > 9'sd112) vy_work = 9'sd112;
                            y_work = y_work + vy_work;

                            if (y_work >= $signed({1'b0, GROUND_Q4})) begin
                                y_work = $signed({1'b0, GROUND_Q4});
                                vy_work = 9'sd0;
                                jump_work = 2'd0;
                                air_work = 6'd0;
                                if (slide_buffer_work != 0) begin
                                    slide_work = 6'd32;
                                    slide_buffer_work = 4'd0;
                                end
                            end else if (air_work != 6'd63) begin
                                air_work = air_work + 1'b1;
                            end

                            if (energy_work <= (speed >= 3 ? 14'd5 : 14'd4)) begin
                                energy_work = 14'd0;
                                expired_work = 1'b1;
                            end else begin
                                energy_work = energy_work - (speed >= 3 ? 14'd5 : 14'd4);
                            end

                            travel <= travel + speed;
                            scroll <= scroll + speed;

                            origin_work = pattern_origin;
                            if (pattern_active) begin
                                origin_work = pattern_origin - $signed({10'd0, speed});
                                pattern_origin <= origin_work[11:0];
                                if (origin_work + $signed({4'd0, total_width}) < -13'sd16) begin
                                    pattern_active <= 1'b0;
                                    spawn_gap <= 6'd18;
                                end
                            end else if (spawn_gap != 0) begin
                                spawn_gap <= spawn_gap - 1'b1;
                            end else begin
                                pattern_id <= select_pattern(tier, pattern_cursor);
                                pattern_cursor <= pattern_cursor + 1'b1;
                                pattern_number <= pattern_number + 1'b1;
                                pattern_origin <= 12'sd328;
                                pattern_active <= 1'b1;
                                jelly_bits_work = 18'd0;
                                hazard_bits_work = 3'd0;
                                power_got_work = 1'b0;
                                food_got_work = 1'b0;
                                jelly_collected <= 18'd0;
                                hazard_hit <= 3'd0;
                                power_got <= 1'b0;
                                food_got <= 1'b0;
                                pattern_flash <= 7'd70;
                                if (item_mod3 == 2'd2) begin
                                    item_mod3 <= 2'd0;
                                    power_present <= 1'b1;
                                    power_kind <= next_power_kind;
                                    next_power_kind <= next_power_kind == `PR_POWER_DOUBLE
                                        ? `PR_POWER_MAGNET : next_power_kind + 1'b1;
                                end else begin
                                    item_mod3 <= item_mod3 + 1'b1;
                                    power_present <= 1'b0;
                                end
                                if (food_mod4 == 2'd3) begin
                                    food_mod4 <= 2'd0;
                                    food_present <= 1'b1;
                                end else begin
                                    food_mod4 <= food_mod4 + 1'b1;
                                    food_present <= 1'b0;
                                end
                            end

                            if (pattern_active && !expired_work) begin
                                scan_active <= 1'b1;
                                scan_index <= 5'd0;
                                scan_origin <= origin_work;
                                scan_player_y <= y_work[11:4];
                                scan_slide <= slide_work != 0;
                            end

                            player_y_q4 <= y_work[11:0];
                            player_vy_q4 <= vy_work;
                            jump_count <= jump_work;
                            air_frames <= air_work;
                            slide_timer <= slide_work;
                            slide_buffer <= slide_buffer_work;
                            inv_timer <= inv_work;
                            magnet_timer <= magnet_work;
                            double_timer <= double_work;
                            shield <= shield_work;
                            energy_q4 <= energy_work;
                            score <= score_work;
                            jelly_total <= jelly_total_work;
                            combo <= combo_work;
                            combo_clock <= combo_clock_work;
                            jelly_collected <= jelly_bits_work;
                            hazard_hit <= hazard_bits_work;
                            power_got <= power_got_work;
                            food_got <= food_got_work;

                            if (expired_work || energy_work == 0) begin
                                state <= `PR_STATE_OVER;
                                if (score_work > high_score)
                                    high_score <= score_work;
                            end
                        end
                    end
                endcase
            end else if (scan_active) begin
                if (scan_index < 5'd18) begin
                    if (scan_index < pattern_jelly_count && !jelly_collected[scan_index]) begin
                        prefix_count = 0;
                        route_index = 0;
                        if (scan_index >= route_count_bus[4:0]) begin
                            prefix_count = route_count_bus[4:0];
                            route_index = 1;
                        end
                        if (scan_index >= route_count_bus[4:0] + route_count_bus[9:5]) begin
                            prefix_count = route_count_bus[4:0] + route_count_bus[9:5];
                            route_index = 2;
                        end
                        local_index = scan_index - prefix_count;
                        route_base_work = route_base_bus[route_index*9 +: 9];
                        route_profile_work = route_profile_bus[route_index*4 +: 4];
                        jelly_xoff_work = route_base_work + {local_index[4:0],4'b0000};
                        jelly_y_int = profile_y(route_profile_work,local_index[4:0]);
                        jelly_world_x = scan_origin + $signed({4'd0,jelly_xoff_work});
                        if ((magnet_timer != 0 &&
                             jelly_world_x >= 13'sd16 && jelly_world_x <= 13'sd176) ||
                            (jelly_world_x > 13'sd49 && jelly_world_x < 13'sd79 &&
                             jelly_y_int > scan_player_y - 6 &&
                             jelly_y_int < scan_player_y + 36)) begin
                            jelly_collected[scan_index] <= 1'b1;
                            jelly_total <= jelly_total + 1'b1;
                            energy_q4 <= energy_q4 <= ENERGY_MAX-14'd24
                                ? energy_q4+14'd24 : ENERGY_MAX;
                            combo_work = combo < 7'd99 ? combo + 1'b1 : combo;
                            combo <= combo_work;
                            combo_clock <= 8'd150;
                            points_work = jelly_points(combo_work);
                            score <= score + (double_timer != 0
                                ? {13'd0,points_work,1'b0} : {14'd0,points_work});
                            collect_flash <= 5'd8;
                        end
                    end
                    scan_index <= scan_index + 1'b1;
                end else if (scan_index == 5'd18) begin
                    object_world_x = scan_origin + $signed({4'd0,power_xoff});
                    if (power_present && !power_got &&
                        object_world_x > 13'sd45 && object_world_x < 13'sd83 &&
                        8'd150 > scan_player_y - 12 &&
                        8'd150 < scan_player_y + 42) begin
                        power_got <= 1'b1;
                        case (power_kind)
                            `PR_POWER_MAGNET: magnet_timer <= 9'd420;
                            `PR_POWER_SHIELD: shield <= 1'b1;
                            default: double_timer <= 9'd360;
                        endcase
                        score <= score + ((power_kind == `PR_POWER_DOUBLE ||
                                           double_timer != 0) ? 24'd700 : 24'd350);
                        collect_flash <= 5'd14;
                    end
                    scan_index <= 5'd19;
                end else if (scan_index == 5'd19) begin
                    object_world_x = scan_origin + $signed({4'd0,food_xoff});
                    if (food_present && !food_got &&
                        object_world_x > 13'sd46 && object_world_x < 13'sd82 &&
                        8'd166 > scan_player_y - 10 &&
                        8'd166 < scan_player_y + 40) begin
                        food_got <= 1'b1;
                        energy_q4 <= energy_q4 <= ENERGY_MAX-14'd3520
                            ? energy_q4+14'd3520 : ENERGY_MAX;
                        score <= score + (double_timer != 0 ? 24'd500 : 24'd250);
                        collect_flash <= 5'd14;
                    end
                    scan_index <= 5'd20;
                end else if (scan_index < 5'd23) begin
                    i = scan_index - 5'd20;
                    hazard_kind_work = hazard_type_bus[i*3 +: 3];
                    hazard_xoff_work = hazard_x_bus[i*9 +: 9];
                    hazard_width_work = hazard_width_bus[i*7 +: 7];
                    object_world_x = scan_origin + $signed({4'd0,hazard_xoff_work});
                    player_top = scan_player_y + (scan_slide ? 15 : 2);
                    player_bottom = scan_player_y + 31;
                    hazard_collision = 1'b0;
                    case (hazard_kind_work)
                        `PR_HAZ_CRATE: hazard_collision =
                            78 > object_world_x && 52 < object_world_x + hazard_width_work &&
                            player_bottom > 173 && player_top < 198;
                        `PR_HAZ_WALL: hazard_collision =
                            78 > object_world_x && 52 < object_world_x + hazard_width_work &&
                            player_bottom > 140 && player_top < 198;
                        `PR_HAZ_SIGN: hazard_collision =
                            78 > object_world_x && 52 < object_world_x + hazard_width_work &&
                            player_bottom > 139 && player_top < 175;
                        `PR_HAZ_SPIKES: hazard_collision =
                            78 > object_world_x && 52 < object_world_x + hazard_width_work &&
                            player_bottom > 188 && player_top < 198;
                        `PR_HAZ_PIT: hazard_collision =
                            78 > object_world_x && 52 < object_world_x + hazard_width_work &&
                            scan_player_y > 154;
                        default: hazard_collision = 1'b0;
                    endcase
                    if (hazard_valid[i] && !hazard_hit[i] &&
                        hazard_collision && inv_timer == 0) begin
                        hazard_hit[i] <= 1'b1;
                        combo <= 7'd0;
                        combo_clock <= 8'd0;
                        if (shield) begin
                            shield <= 1'b0;
                            inv_timer <= 7'd45;
                        end else begin
                            inv_timer <= 7'd70;
                            if (energy_q4 <= 14'd3840) begin
                                energy_q4 <= 14'd0;
                                state <= `PR_STATE_OVER;
                                if (score > high_score) high_score <= score;
                                scan_active <= 1'b0;
                            end else begin
                                energy_q4 <= energy_q4 - 14'd3840;
                            end
                        end
                        hit_flash <= 5'd10;
                    end
                    if (scan_index == 5'd22)
                        scan_active <= 1'b0;
                    else
                        scan_index <= scan_index + 1'b1;
                end else begin
                    scan_active <= 1'b0;
                end
            end
        end
    end
endmodule

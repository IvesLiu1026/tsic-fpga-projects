`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module coinfall_state (
    input  wire        clk,
    input  wire        resetn,
    input  wire        frame_tick,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        btn_jump,
    input  wire        btn_slide,
    input  wire        btn_magnet,

    output reg  [1:0]  state,
    output reg  [15:0] frame_id,
    output reg  [8:0]  player_x,
    output reg  [11:0] player_y_q4,
    output reg  signed [8:0] player_vy_q4,
    output reg  [1:0]  jump_count,
    output reg  [5:0]  slide_timer,
    output reg  [6:0]  inv_timer,
    output reg  [8:0]  flight_timer,
    output reg  [7:0]  penalty_timer,
    output reg  [1:0]  penalty_kind,

    output reg  [6:0]  energy,
    output reg  [6:0]  magnet_meter,
    output wire        magnet_on,
    output reg  [6:0]  combo,
    output reg  [19:0] score,
    output reg  [19:0] high_score,
    output reg  [19:0] rank2_score,
    output reg  [19:0] rank3_score,
    output reg  [11:0] coin_total,
    output reg  [15:0] travel,
    output reg  [9:0]  scroll,
    output wire [2:0]  speed,
    output wire signed [1:0] wind,

    output reg  [`CF_DROP_SLOTS-1:0] drop_valid,
    output reg  [`CF_DROP_SLOTS*9-1:0] drop_x_bus,
    output reg  [`CF_DROP_SLOTS*8-1:0] drop_y_bus,
    output reg  [`CF_DROP_SLOTS*3-1:0] drop_type_bus,

    output reg         obstacle_active,
    output reg  [8:0]  obstacle_x,
    output reg  [1:0]  obstacle_type,
    output reg  [4:0]  collect_flash,
    output reg  [4:0]  hit_flash
);
    localparam [11:0] GROUND_Q4 = 12'd2656;
    localparam [11:0] FLIGHT_Q4 = 12'd1280;
    localparam [6:0] ENERGY_MAX = 7'd63;
    localparam [6:0] MAGNET_MAX = 7'd63;
    localparam [8:0] FLIGHT_TIME = 9'd420;
    localparam [8:0] LANDING_TIME = 9'd90;

    reg [8:0] drop_x [0:`CF_DROP_SLOTS-1];
    reg [7:0] drop_y [0:`CF_DROP_SLOTS-1];
    reg [2:0] drop_type [0:`CF_DROP_SLOTS-1];

    reg prev_left, prev_right, prev_jump, prev_magnet;
    reg left_pending, right_pending, jump_pending, magnet_pending;
    reg [7:0] combo_clock;
    reg [5:0] obstacle_gap;
    reg obstacle_hit;
    reg [5:0] rain_gap;
    reg [15:0] lfsr;
    reg [4:0] magnet_age;
    reg [5:0] home_hold;
    reg [2:0] flight_step;
    reg leaderboard_commit;
    reg collision_pending;
    reg dodge_pending;

    reg scan_active;
    reg [3:0] scan_index;
    reg spawn_due;
    reg free_found;
    reg [2:0] free_index;

    wire left_rise = btn_left & ~prev_left;
    wire right_rise = btn_right & ~prev_right;
    wire jump_rise = btn_jump & ~prev_jump;
    wire magnet_rise = btn_magnet & ~prev_magnet;
    wire left_event = left_pending | left_rise;
    wire right_event = right_pending | right_rise;
    wire jump_event = jump_pending | jump_rise;
    wire start_event = left_event | right_event | jump_event |
                       btn_slide | magnet_pending | magnet_rise;
    wire reverse_on = penalty_timer != 0 &&
                      penalty_kind == `CF_PENALTY_REVERSE;
    wire slow_on = penalty_timer != 0 &&
                   penalty_kind == `CF_PENALTY_SLOW;
    wire repulse_on = penalty_timer != 0 &&
                      penalty_kind == `CF_PENALTY_REPULSE;
    wire storm_on = penalty_timer != 0 &&
                    penalty_kind == `CF_PENALTY_STORM;
    wire move_left = reverse_on ? btn_right : btn_left;
    wire move_right = reverse_on ? btn_left : btn_right;
    wire [4:0] spawn_roll = lfsr[12:8];

    assign speed = travel >= 16'd3600 ? 3'd4 :
                   travel >= 16'd1200 ? 3'd3 : 3'd2;
    assign wind = frame_id[7:6] == 2'd0 ? -2'sd1 :
                  frame_id[7:6] == 2'd2 ?  2'sd1 : 2'sd0;
    assign magnet_on = state == `CF_STATE_PLAY && flight_timer == 0 &&
                       btn_magnet &&
                       magnet_meter != 0;

    integer i;
    always @* begin
        drop_x_bus = 0;
        drop_y_bus = 0;
        drop_type_bus = 0;
        for (i = 0; i < `CF_DROP_SLOTS; i = i + 1) begin
            drop_x_bus[i*9 +: 9] = drop_x[i];
            drop_y_bus[i*8 +: 8] = drop_y[i];
            drop_type_bus[i*3 +: 3] = drop_type[i];
        end
    end

    task clear_drops;
        integer d;
        begin
            drop_valid <= 0;
            for (d = 0; d < `CF_DROP_SLOTS; d = d + 1) begin
                drop_x[d] <= 0;
                drop_y[d] <= 0;
                drop_type[d] <= `CF_DROP_COIN;
            end
        end
    endtask

    task start_run;
        begin
            state <= `CF_STATE_PLAY;
            frame_id <= 0;
            player_x <= 9'd52;
            player_y_q4 <= GROUND_Q4;
            player_vy_q4 <= 0;
            jump_count <= 0;
            slide_timer <= 0;
            inv_timer <= 0;
            flight_timer <= 0;
            penalty_timer <= 0;
            penalty_kind <= 0;
            energy <= ENERGY_MAX;
            magnet_meter <= 7'd38;
            magnet_age <= 0;
            home_hold <= 0;
            flight_step <= 0;
            combo <= 0;
            combo_clock <= 0;
            score <= 0;
            coin_total <= 0;
            travel <= 0;
            scroll <= 0;
            collect_flash <= 0;
            hit_flash <= 0;
            obstacle_active <= 0;
            obstacle_x <= 9'd319;
            obstacle_type <= `CF_OBS_CRATE;
            obstacle_hit <= 0;
            obstacle_gap <= 6'd42;
            rain_gap <= 6'd6;
            lfsr <= {8'hB6, 8'hD5 ^ frame_id[7:0]};
            scan_active <= 0;
            scan_index <= 0;
            collision_pending <= 0;
            dodge_pending <= 0;
            spawn_due <= 0;
            free_found <= 0;
            free_index <= 0;
            clear_drops();
        end
    endtask

    task record_score;
        begin
            leaderboard_commit <= 1'b1;
        end
    endtask

    reg signed [12:0] y_work;
    reg signed [8:0] vy_work;
    reg [8:0] x_work;
    reg [1:0] jump_work;
    reg [5:0] slide_work;
    reg [6:0] energy_work;
    reg [8:0] obstacle_x_work;
    reg obstacle_collision;
    reg obstacle_cleared;
    reg [19:0] score_work;
    reg [7:0] player_y_work;
    reg [7:0] player_top_work;
    reg [7:0] player_bottom_work;

    reg signed [10:0] slot_x_work;
    reg signed [9:0] slot_y_work;
    reg [8:0] player_center_x;
    reg [7:0] player_center_y;
    reg [8:0] player_left;
    reg [8:0] player_right;
    reg [7:0] player_top;
    reg [7:0] player_bottom;
    reg slot_overlap;
    reg slot_remove;
    reg [9:0] pickup_points;
    reg [6:0] combo_next;
    reg [8:0] spawn_x;
    reg [2:0] spawn_type;

    always @(posedge clk) begin
        if (!resetn) begin
            state <= `CF_STATE_TITLE;
            frame_id <= 0;
            player_x <= 9'd52;
            player_y_q4 <= GROUND_Q4;
            player_vy_q4 <= 0;
            jump_count <= 0;
            slide_timer <= 0;
            inv_timer <= 0;
            flight_timer <= 0;
            penalty_timer <= 0;
            penalty_kind <= 0;
            energy <= ENERGY_MAX;
            magnet_meter <= 7'd38;
            magnet_age <= 0;
            home_hold <= 0;
            flight_step <= 0;
            combo <= 0;
            combo_clock <= 0;
            score <= 0;
            coin_total <= 0;
            travel <= 0;
            scroll <= 0;
            collect_flash <= 0;
            hit_flash <= 0;
            obstacle_active <= 0;
            obstacle_x <= 9'd319;
            obstacle_type <= `CF_OBS_CRATE;
            obstacle_hit <= 0;
            obstacle_gap <= 6'd42;
            rain_gap <= 6'd6;
            lfsr <= 16'hB6D5;
            scan_active <= 0;
            scan_index <= 0;
            collision_pending <= 0;
            dodge_pending <= 0;
            spawn_due <= 0;
            free_found <= 0;
            free_index <= 0;
            prev_left <= 0;
            prev_right <= 0;
            prev_jump <= 0;
            prev_magnet <= 0;
            left_pending <= 0;
            right_pending <= 0;
            jump_pending <= 0;
            magnet_pending <= 0;
            leaderboard_commit <= 0;
            clear_drops();
        end else begin
            if (leaderboard_commit)
                leaderboard_commit <= 1'b0;
            prev_left <= btn_left;
            prev_right <= btn_right;
            prev_jump <= btn_jump;
            prev_magnet <= btn_magnet;
            if (left_rise) left_pending <= 1'b1;
            if (right_rise) right_pending <= 1'b1;
            if (jump_rise) jump_pending <= 1'b1;
            if (magnet_rise) magnet_pending <= 1'b1;

            if (frame_tick) begin
                left_pending <= 0;
                right_pending <= 0;
                jump_pending <= 0;
                magnet_pending <= 0;
                scan_active <= 0;
                scan_index <= 0;
                collision_pending <= 0;
                dodge_pending <= 0;
                free_found <= 0;
                frame_id <= frame_id + 1'b1;

                if (collect_flash != 0) collect_flash <= collect_flash - 1'b1;
                if (hit_flash != 0) hit_flash <= hit_flash - 1'b1;
                if (inv_timer != 0) inv_timer <= inv_timer - 1'b1;

                case (state)
                    `CF_STATE_TITLE: begin
                        if (start_event)
                            start_run();
                    end

                    `CF_STATE_OVER: begin
                        if (start_event)
                            start_run();
                    end

                    default: begin
                        x_work = player_x;
                        y_work = $signed({1'b0, player_y_q4});
                        vy_work = player_vy_q4;
                        jump_work = jump_count;
                        slide_work = slide_timer;
                        energy_work = energy;
                        score_work = score +
                            (flight_timer != 0 ? 20'd2 : 20'd1);
                        obstacle_cleared = 0;
                        obstacle_x_work = obstacle_x;

                        if (btn_left && btn_right) begin
                            if (home_hold != 6'd63)
                                home_hold <= home_hold + 1'b1;
                        end else begin
                            home_hold <= 0;
                        end

                        if (flight_timer != 0) begin
                            if (btn_left && !btn_right) begin
                                if (x_work > `CF_FLIGHT_X_MIN + 3)
                                    x_work = x_work - 3;
                                else
                                    x_work = `CF_FLIGHT_X_MIN;
                            end else if (btn_right && !btn_left) begin
                                if (x_work < `CF_FLIGHT_X_MAX - 3)
                                    x_work = x_work + 3;
                                else
                                    x_work = `CF_FLIGHT_X_MAX;
                            end

                            slide_work = 0;
                            vy_work = 0;
                            jump_work = 0;

                            if (flight_timer > 9'd330) begin
                                if (y_work >
                                    $signed({1'b0, FLIGHT_Q4}) + 13'sd32)
                                    y_work = y_work - 13'sd32;
                                else
                                    y_work = $signed({1'b0, FLIGHT_Q4});
                            end else if (flight_timer <= LANDING_TIME) begin
                                if (y_work <
                                    $signed({1'b0, GROUND_Q4}) - 13'sd16)
                                    y_work = y_work + 13'sd16;
                                else
                                    y_work = $signed({1'b0, GROUND_Q4});
                                if (x_work > `CF_PLAYER_X_MAX + 4)
                                    x_work = x_work - 4;
                            end else begin
                                y_work = $signed({1'b0, FLIGHT_Q4});
                            end

                            flight_timer <= flight_timer - 1'b1;
                            penalty_timer <= 0;
                            obstacle_active <= 0;
                            obstacle_gap <= 6'd30;
                            magnet_age <= 0;
                            if (frame_id[2:0] == 0 &&
                                magnet_meter < MAGNET_MAX)
                                magnet_meter <= magnet_meter + 1'b1;

                            if (rain_gap == 0) begin
                                spawn_due <= 1;
                                rain_gap <= 6'd8;
                            end else begin
                                rain_gap <= rain_gap - 1'b1;
                                spawn_due <= 0;
                            end

                            if (flight_timer == 1) begin
                                flight_timer <= 0;
                                y_work = $signed({1'b0, GROUND_Q4});
                                if (x_work > `CF_PLAYER_X_MAX)
                                    x_work = `CF_PLAYER_X_MAX;
                                clear_drops();
                            end
                        end else begin
                            if (penalty_timer != 0)
                                penalty_timer <= penalty_timer - 1'b1;

                            if (move_left && !move_right) begin
                                if (x_work > `CF_PLAYER_X_MIN + 2)
                                    x_work = x_work - 2;
                                else
                                    x_work = `CF_PLAYER_X_MIN;
                            end else if (move_right && !move_left) begin
                                if (x_work < `CF_PLAYER_X_MAX - 2)
                                    x_work = x_work + 2;
                                else
                                    x_work = `CF_PLAYER_X_MAX;
                            end

                            slide_work =
                                btn_slide &&
                                y_work >= $signed({1'b0, GROUND_Q4})
                                    ? 6'd63 : 6'd0;

                            if (jump_event) begin
                                if (y_work >=
                                    $signed({1'b0, GROUND_Q4})) begin
                                    vy_work = slow_on
                                        ? -9'sd64 : -9'sd88;
                                    jump_work = 1;
                                    slide_work = 0;
                                end else if (jump_work == 1) begin
                                    vy_work = slow_on
                                        ? -9'sd56 : -9'sd76;
                                    jump_work = 2;
                                end
                            end

                            if (slow_on) begin
                                if (btn_jump && vy_work < 0)
                                    vy_work = vy_work + 9'sd2;
                                else
                                    vy_work = vy_work + 9'sd3;
                            end else if (btn_jump && vy_work < 0) begin
                                vy_work = vy_work + 9'sd3;
                            end else begin
                                vy_work = vy_work + 9'sd6;
                            end
                            if (vy_work > 9'sd112)
                                vy_work = 9'sd112;
                            y_work = y_work + vy_work;

                            if (y_work >=
                                $signed({1'b0, GROUND_Q4})) begin
                                y_work = $signed({1'b0, GROUND_Q4});
                                vy_work = 0;
                                jump_work = 0;
                                slide_work = btn_slide ? 6'd63 : 6'd0;
                            end

                            if (magnet_on) begin
                                magnet_meter <= magnet_meter - 1'b1;
                                if (magnet_age != 5'd31)
                                    magnet_age <= magnet_age + 1'b1;
                            end else begin
                                magnet_age <= 0;
                                if (frame_id[2:0] == 0 &&
                                    magnet_meter < MAGNET_MAX)
                                    magnet_meter <= magnet_meter + 1'b1;
                            end

                            if (frame_id[6:0] == 7'd127 && energy_work != 0)
                                energy_work = energy_work - 1'b1;

                            if (obstacle_active) begin
                                if (obstacle_x_work > speed)
                                    obstacle_x_work =
                                        obstacle_x_work - speed;
                                else
                                    obstacle_x_work = 0;
                                obstacle_x <= obstacle_x_work;

                                if (!obstacle_hit &&
                                    obstacle_x >= x_work + 9'd5 &&
                                    obstacle_x_work < x_work + 9'd5)
                                    obstacle_cleared = 1;

                                if (obstacle_x_work < 9'd4) begin
                                    obstacle_active <= 0;
                                    obstacle_gap <=
                                        6'd34 + {3'd0, lfsr[2:0]};
                                end
                            end else if (obstacle_gap != 0) begin
                                obstacle_gap <= obstacle_gap - 1'b1;
                            end else if (travel > 16'd80) begin
                                obstacle_active <= 1;
                                obstacle_x <= 9'd319;
                                obstacle_hit <= 0;
                                obstacle_type <= lfsr[1:0];
                            end

                            if (rain_gap == 0) begin
                                spawn_due <= 1;
                                if (storm_on)
                                    rain_gap <=
                                        6'd2 + {3'd0, lfsr[2:0]};
                                else if (travel >= 16'd2400)
                                    rain_gap <=
                                        6'd4 + {2'd0, lfsr[3:0]};
                                else if (travel >= 16'd700)
                                    rain_gap <=
                                        6'd6 + {2'd0, lfsr[3:0]};
                                else
                                    rain_gap <=
                                        6'd8 + {2'd0, lfsr[3:0]};
                            end else begin
                                rain_gap <= rain_gap - 1'b1;
                                spawn_due <= 0;
                            end
                        end

                        if (combo_clock != 0)
                            combo_clock <= combo_clock - 1'b1;
                        else if (combo != 0)
                            combo <= combo - 1'b1;

                        travel <= travel + speed;
                        scroll <= scroll + speed;
                        lfsr <= {lfsr[14:0],
                                 lfsr[15] ^ lfsr[13] ^
                                 lfsr[12] ^ lfsr[10]};
                        player_x <= x_work;
                        player_y_q4 <= y_work[11:0];
                        player_vy_q4 <= vy_work;
                        jump_count <= jump_work;
                        slide_timer <= slide_work;
                        energy <= energy_work;
                        score <= score_work;

                        if (btn_left && btn_right && home_hold >= 6'd44) begin
                            state <= `CF_STATE_TITLE;
                            scan_active <= 0;
                            home_hold <= 0;
                            record_score();
                            clear_drops();
                        end else begin
                            collision_pending <= 1;
                            dodge_pending <= obstacle_cleared;
                        end
                    end
                endcase
            end else if (collision_pending) begin
                collision_pending <= 0;
                dodge_pending <= 0;
                obstacle_collision = 0;
                energy_work = energy;
                score_work = score;
                player_y_work = player_y_q4[11:4];
                player_top_work = player_y_work +
                    (slide_timer != 0 ? 8'd15 : 8'd2);
                player_bottom_work = player_y_work + 8'd31;

                if (!obstacle_hit && obstacle_active &&
                    player_x + 9'd27 > obstacle_x &&
                    player_x + 9'd5 < obstacle_x + 9'd24) begin
                    case (obstacle_type)
                        `CF_OBS_SIGN: obstacle_collision =
                            player_bottom_work > 8'd140 &&
                            player_top_work < 8'd178;
                        `CF_OBS_SPIKES: obstacle_collision =
                            player_bottom_work > 8'd188;
                        `CF_OBS_TOWER: obstacle_collision =
                            player_bottom_work > 8'd126;
                        default: obstacle_collision =
                            player_bottom_work > 8'd172;
                    endcase
                end

                if (obstacle_collision && inv_timer == 0) begin
                    obstacle_hit <= 1;
                    inv_timer <= 7'd54;
                    hit_flash <= 5'd10;
                    combo <= 0;
                    combo_clock <= 0;
                    if (energy_work <= 7'd14)
                        energy_work = 0;
                    else
                        energy_work = energy_work - 7'd14;
                end else if (dodge_pending) begin
                    score_work = score_work + 20'd100 +
                                 {13'd0, combo};
                    combo <= combo < 7'd99 ? combo + 1'b1 : combo;
                    combo_clock <= 8'd120;
                end

                energy <= energy_work;
                score <= score_work;
                if (energy_work == 0) begin
                    state <= `CF_STATE_OVER;
                    scan_active <= 0;
                    record_score();
                end else begin
                    scan_active <= 1;
                    scan_index <= 0;
                end
            end else if (scan_active) begin
                if (scan_index < `CF_DROP_SLOTS) begin
                    slot_remove = 0;
                    if (!drop_valid[scan_index]) begin
                        if (!free_found) begin
                            free_found <= 1;
                            free_index <= scan_index[2:0];
                        end
                    end else begin
                        slot_x_work = $signed({2'd0, drop_x[scan_index]});
                        slot_y_work = $signed({2'd0, drop_y[scan_index]});
                        player_center_x = player_x + 9'd16;
                        player_center_y = player_y_q4[11:4] + 8'd16;

                        if (magnet_on &&
                            (repulse_on ||
                             !drop_type[scan_index][2]) &&
                            slot_x_work >= $signed({2'd0, player_x}) - 11'sd88 &&
                            slot_x_work <= $signed({2'd0, player_x}) + 11'sd120 &&
                            slot_y_work >= $signed({2'd0, player_y_q4[11:4]}) - 10'sd72 &&
                            slot_y_work <= $signed({2'd0, player_y_q4[11:4]}) + 10'sd72) begin
                            if (repulse_on) begin
                                if (slot_x_work <
                                    $signed({2'd0, player_center_x}))
                                    slot_x_work = slot_x_work - 3;
                                else
                                    slot_x_work = slot_x_work + 3;
                                if (slot_y_work <
                                    $signed({2'd0, player_center_y}))
                                    slot_y_work = slot_y_work - 2;
                                else
                                    slot_y_work = slot_y_work + 3;
                            end else begin
                                if (slot_x_work <
                                    $signed({2'd0, player_center_x}))
                                    slot_x_work = slot_x_work + 3;
                                else if (slot_x_work >
                                    $signed({2'd0, player_center_x}))
                                    slot_x_work = slot_x_work - 3;
                                if (slot_y_work <
                                    $signed({2'd0, player_center_y}))
                                    slot_y_work = slot_y_work + 3;
                                else if (slot_y_work >
                                    $signed({2'd0, player_center_y}))
                                    slot_y_work = slot_y_work - 2;
                            end
                        end else begin
                            if (flight_timer == 0)
                                slot_x_work =
                                    slot_x_work + $signed(wind);
                            slot_y_work = slot_y_work +
                                (flight_timer != 0 ? 10'sd2 :
                                 storm_on ? 10'sd3 : 10'sd1);
                        end

                        player_left = player_x + 9'd6;
                        player_right = player_x + 9'd27;
                        player_top = player_y_q4[11:4] +
                            (slide_timer != 0 ? 8'd14 : 8'd3);
                        player_bottom = player_y_q4[11:4] + 8'd31;
                        slot_overlap =
                            slot_x_work + 11'sd7 >= $signed({2'd0, player_left}) &&
                            slot_x_work <= $signed({2'd0, player_right}) &&
                            slot_y_work + 10'sd7 >= $signed({2'd0, player_top}) &&
                            slot_y_work <= $signed({2'd0, player_bottom});

                        if (slot_overlap) begin
                            slot_remove = 1;
                            if (drop_type[scan_index][2]) begin
                                penalty_kind <=
                                    drop_type[scan_index][1:0];
                                penalty_timer <= 8'hFF;
                                hit_flash <= 5'd8;
                                combo <= 0;
                                combo_clock <= 0;
                            end else begin
                                combo_next = combo < 7'd99 ? combo + 1'b1 : combo;
                                combo <= combo_next;
                                combo_clock <= 8'd120;
                                collect_flash <= 5'd8;
                                pickup_points = drop_type[scan_index] == `CF_DROP_GOLD
                                    ? 10'd50 :
                                    drop_type[scan_index] == `CF_DROP_FLIGHT
                                    ? 10'd100 :
                                    drop_type[scan_index] == `CF_DROP_ENERGY
                                    ? 10'd25 : 10'd10;
                                if (combo_next >= 7'd20)
                                    pickup_points = pickup_points << 2;
                                else if (combo_next >= 7'd10)
                                    pickup_points = pickup_points << 1;
                                if (magnet_on && !repulse_on &&
                                    magnet_age <= 5'd10) begin
                                    pickup_points = pickup_points + 10'd20;
                                end
                                score <= score + {10'd0, pickup_points};

                                if (drop_type[scan_index] ==
                                    `CF_DROP_FLIGHT) begin
                                    flight_timer <= FLIGHT_TIME;
                                    flight_step <= 0;
                                    penalty_timer <= 0;
                                    obstacle_active <= 0;
                                    obstacle_gap <= 6'd30;
                                    rain_gap <= 0;
                                    inv_timer <= 7'd30;
                                    energy <= energy <= ENERGY_MAX-7'd14
                                        ? energy + 7'd14 : ENERGY_MAX;
                                    magnet_meter <=
                                        magnet_meter <= MAGNET_MAX-7'd12
                                            ? magnet_meter + 7'd12
                                            : MAGNET_MAX;
                                    drop_valid <= 0;
                                    scan_active <= 0;
                                end else if (drop_type[scan_index] ==
                                    `CF_DROP_ENERGY) begin
                                    energy <= energy <= ENERGY_MAX-7'd20
                                        ? energy + 7'd20 : ENERGY_MAX;
                                end else begin
                                    coin_total <= coin_total + 1'b1;
                                    magnet_meter <= magnet_meter <= MAGNET_MAX-7'd3
                                        ? magnet_meter + 7'd3 : MAGNET_MAX;
                                end
                            end
                        end else if (slot_y_work > 10'sd198 ||
                                     slot_x_work < 0 || slot_x_work > 11'sd311) begin
                            slot_remove = 1;
                            if (flight_timer == 0 &&
                                (drop_type[scan_index] == `CF_DROP_COIN ||
                                 drop_type[scan_index] == `CF_DROP_GOLD)) begin
                                combo <= 0;
                                combo_clock <= 0;
                            end
                        end else begin
                            drop_x[scan_index] <= slot_x_work[8:0];
                            drop_y[scan_index] <= slot_y_work[7:0];
                        end

                        if (slot_remove) begin
                            drop_valid[scan_index] <= 0;
                            if (!free_found) begin
                                free_found <= 1;
                                free_index <= scan_index[2:0];
                            end
                        end
                    end
                    scan_index <= scan_index + 1'b1;
                end else begin
                    if (spawn_due && free_found) begin
                        if (flight_timer != 0) begin
                            case (flight_step)
                                0:spawn_x = 9'd56;
                                1:spawn_x = 9'd96;
                                2:spawn_x = 9'd136;
                                3:spawn_x = 9'd176;
                                4:spawn_x = 9'd216;
                                5:spawn_x = 9'd176;
                                6:spawn_x = 9'd136;
                                default:spawn_x = 9'd96;
                            endcase
                            spawn_type =
                                flight_step == 0 || flight_step == 4
                                    ? `CF_DROP_GOLD : `CF_DROP_COIN;
                            flight_step <= flight_step + 1'b1;
                        end else begin
                            spawn_x = 9'd24 +
                                {1'b0, (lfsr[7:0] ^ lfsr[15:8])};
                            if (travel < 16'd160) begin
                                spawn_type = spawn_roll[2:0] == 0
                                    ? `CF_DROP_GOLD : `CF_DROP_COIN;
                            end else if (travel < 16'd480 ||
                                (obstacle_active &&
                                 obstacle_x > 9'd72 &&
                                 obstacle_x < 9'd232)) begin
                                case (spawn_roll[2:0])
                                    3'd0:
                                        spawn_type = `CF_DROP_FLIGHT;
                                    3'd1:
                                        spawn_type = `CF_DROP_ENERGY;
                                    3'd2, 3'd3:
                                        spawn_type = `CF_DROP_GOLD;
                                    default:
                                        spawn_type = `CF_DROP_COIN;
                                endcase
                            end else begin
                                casez (spawn_roll)
                                    5'b0????, 5'b100??:
                                        spawn_type = `CF_DROP_COIN;
                                    5'b101??:
                                        spawn_type = `CF_DROP_GOLD;
                                    5'b1100?:
                                        spawn_type = `CF_DROP_FLIGHT;
                                    5'b1101?:
                                        spawn_type = `CF_DROP_ENERGY;
                                    default:
                                        spawn_type =
                                            {1'b1, lfsr[7:6]};
                                endcase
                            end
                        end

                        drop_valid[free_index] <= 1;
                        drop_x[free_index] <= spawn_x;
                        drop_y[free_index] <= flight_timer != 0
                            ? 8'd30
                            : 8'd24 + {4'd0, lfsr[11:8]};
                        drop_type[free_index] <= spawn_type;
                    end
                    spawn_due <= 0;
                    scan_active <= 0;
                end
            end
        end
    end

    // Ranking is intentionally a separate registered transaction. The game
    // frame commits the final score first; this short path inserts it on the
    // following pixel clock instead of chaining collision logic into sorting.
    always @(posedge clk) begin
        if (!resetn) begin
            high_score <= 0;
            rank2_score <= 0;
            rank3_score <= 0;
        end else if (leaderboard_commit) begin
            if (score > high_score) begin
                rank3_score <= rank2_score;
                rank2_score <= high_score;
                high_score <= score;
            end else if (score > rank2_score) begin
                rank3_score <= rank2_score;
                rank2_score <= score;
            end else if (score > rank3_score) begin
                rank3_score <= score;
            end
        end
    end
endmodule

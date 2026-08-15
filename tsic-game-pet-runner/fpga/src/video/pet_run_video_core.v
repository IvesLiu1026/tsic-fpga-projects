`timescale 1ns/1ps

module pet_run_video_core (
    input  wire       clk,
    input  wire       resetn,
    input  wire       btn_jump,
    input  wire       btn_slide,
    input  wire       btn_pause,
    output wire [23:0] rgb,
    output reg        de,
    output reg        hsync_n,
    output reg        vsync_n
);
    wire [9:0] pixel_x;
    wire [8:0] pixel_y;
    wire timing_active, timing_hsync_n, timing_vsync_n, frame_tick;

    video_timing_640x480 u_timing (
        .clk(clk),.resetn(resetn),.x(pixel_x),.y(pixel_y),
        .active(timing_active),.hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n),.frame_tick(frame_tick)
    );

    wire [1:0] state;
    wire [15:0] frame_id;
    wire [11:0] player_y_q4;
    wire signed [8:0] player_vy_q4;
    wire [1:0] jump_count;
    wire [5:0] air_frames, slide_timer;
    wire [6:0] inv_timer;
    wire shield;
    wire [8:0] magnet_timer, double_timer;
    wire [4:0] spin_timer;
    wire [13:0] energy_q4;
    wire [11:0] jelly_total;
    wire [6:0] combo;
    wire [23:0] score, high_score;
    wire [15:0] travel;
    wire [9:0] scroll;
    wire [4:0] collect_flash, hit_flash;
    wire [6:0] pattern_flash;
    wire pattern_active;
    wire [3:0] pattern_id;
    wire signed [11:0] pattern_origin;
    wire [17:0] jelly_collected;
    wire [2:0] hazard_hit;
    wire power_present, power_got, food_present, food_got;
    wire [1:0] power_kind, tier;
    wire [2:0] speed;
    wire [8:0] core_width, total_width, power_xoff, food_xoff;
    wire [2:0] route_valid, hazard_valid;
    wire [26:0] route_base_bus, hazard_x_bus;
    wire [14:0] route_count_bus;
    wire [11:0] route_profile_bus;
    wire [4:0] pattern_jelly_count;
    wire [8:0] hazard_type_bus;
    wire [20:0] hazard_width_bus;

    pet_run_state u_state (
        .clk(clk),.resetn(resetn),.frame_tick(frame_tick),
        .btn_jump(btn_jump),.btn_slide(btn_slide),.btn_pause(btn_pause),
        .state(state),.frame_id(frame_id),.player_y_q4(player_y_q4),
        .player_vy_q4(player_vy_q4),.jump_count(jump_count),.air_frames(air_frames),
        .slide_timer(slide_timer),.inv_timer(inv_timer),.shield(shield),
        .magnet_timer(magnet_timer),.double_timer(double_timer),.spin_timer(spin_timer),
        .energy_q4(energy_q4),.jelly_total(jelly_total),.combo(combo),
        .score(score),.high_score(high_score),.travel(travel),.scroll(scroll),
        .collect_flash(collect_flash),.hit_flash(hit_flash),.pattern_flash(pattern_flash),
        .pattern_active(pattern_active),.pattern_id(pattern_id),.pattern_origin(pattern_origin),
        .jelly_collected(jelly_collected),.hazard_hit(hazard_hit),
        .power_present(power_present),.power_kind(power_kind),.power_got(power_got),
        .food_present(food_present),.food_got(food_got),
        .core_width(core_width),.total_width(total_width),.route_valid(route_valid),
        .route_base_bus(route_base_bus),.route_count_bus(route_count_bus),
        .route_profile_bus(route_profile_bus),.pattern_jelly_count(pattern_jelly_count),
        .hazard_valid(hazard_valid),.hazard_type_bus(hazard_type_bus),
        .hazard_x_bus(hazard_x_bus),.hazard_width_bus(hazard_width_bus),
        .power_xoff(power_xoff),.food_xoff(food_xoff),.tier(tier),.speed(speed)
    );

    wire [27:0] score_bcd;
    wire [11:0] jelly_bcd;
    wire score_busy, jelly_busy;
    wire score_done, jelly_done;
    bin2bcd_seq #(.BIN_BITS(24),.DIGITS(7),.COUNT_BITS(5)) u_score_bcd (
        .clk(clk),.resetn(resetn),.start(frame_tick),.binary(score),
        .bcd(score_bcd),.busy(score_busy),.done(score_done)
    );
    bin2bcd_seq #(.BIN_BITS(12),.DIGITS(3),.COUNT_BITS(4)) u_jelly_bcd (
        .clk(clk),.resetn(resetn),.start(frame_tick),.binary(jelly_total),
        .bcd(jelly_bcd),.busy(jelly_busy),.done(jelly_done)
    );

    pet_run_renderer u_renderer (
        .clk(clk),.resetn(resetn),.pixel_x(pixel_x),.pixel_y(pixel_y),
        .state(state),.frame_id(frame_id),.player_y_q4(player_y_q4),
        .player_vy_q4(player_vy_q4),.jump_count(jump_count),.slide_timer(slide_timer),
        .inv_timer(inv_timer),.shield(shield),.magnet_timer(magnet_timer),
        .double_timer(double_timer),.spin_timer(spin_timer),.energy_q4(energy_q4),
        .combo(combo),.score_bcd(score_bcd),.jelly_bcd(jelly_bcd),
        .scroll(scroll),.collect_flash(collect_flash),.hit_flash(hit_flash),
        .pattern_flash(pattern_flash),.pattern_active(pattern_active),.pattern_id(pattern_id),
        .pattern_origin(pattern_origin),.jelly_collected(jelly_collected),
        .hazard_hit(hazard_hit),.power_present(power_present),.power_kind(power_kind),
        .power_got(power_got),.food_present(food_present),.food_got(food_got),
        .route_valid(route_valid),.route_base_bus(route_base_bus),
        .route_count_bus(route_count_bus),.route_profile_bus(route_profile_bus),
        .hazard_valid(hazard_valid),.hazard_type_bus(hazard_type_bus),
        .hazard_x_bus(hazard_x_bus),.hazard_width_bus(hazard_width_bus),
        .power_xoff(power_xoff),.food_xoff(food_xoff),.rgb(rgb)
    );

    // Descriptor selection adds a third renderer pipeline clock.
    reg de_d1, de_d2, hsync_d1, hsync_d2, vsync_d1, vsync_d2;
    always @(posedge clk) begin
        if(!resetn) begin
            de_d1<=1'b0;
            de_d2<=1'b0;
            hsync_d1<=1'b1;
            hsync_d2<=1'b1;
            vsync_d1<=1'b1;
            vsync_d2<=1'b1;
            de<=1'b0;
            hsync_n<=1'b1;
            vsync_n<=1'b1;
        end else begin
            de_d1<=timing_active;
            de_d2<=de_d1;
            hsync_d1<=timing_hsync_n;
            hsync_d2<=hsync_d1;
            vsync_d1<=timing_vsync_n;
            vsync_d2<=vsync_d1;
            de<=de_d2;
            hsync_n<=hsync_d2;
            vsync_n<=vsync_d2;
        end
    end
endmodule

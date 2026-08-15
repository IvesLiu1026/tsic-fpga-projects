`timescale 1ns/1ps

// Simulation and hardware share this exact core.  Hardware top.v only adds
// clock generation, button synchronization/debounce and TMDS serialization.
module bit_nut_video_core (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        btn_jump,
    input  wire        btn_bank,
    input  wire        btn_menu,
    output reg  [23:0] rgb,
    output reg         de,
    output reg         hsync_n,
    output reg         vsync_n,
    output wire        frame_tick_out,
    output wire [1:0]  debug_mode,
    output wire [1:0]  debug_hp,
    output wire [6:0]  debug_risk,
    output wire [19:0] debug_score,
    output wire [6:0]  debug_seconds
);
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire frame_tick;
    wire timing_de;
    wire timing_hsync_n;
    wire timing_vsync_n;

    bit_nut_video_timing_640x480 u_timing (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .de(timing_de),
        .hsync_n(timing_hsync_n),
        .vsync_n(timing_vsync_n),
        .frame_tick(frame_tick)
    );
    assign frame_tick_out = frame_tick;

    wire [1:0] mode;
    wire [8:0] player_x;
    wire [7:0] player_y;
    wire [1:0] jump_stage;
    wire player_falling;
    wire [1:0] hp;
    wire [19:0] banked;
    wire [19:0] unbanked;
    wire [19:0] total_score;
    wire [6:0] risk;
    wire [5:0] combo;
    wire shield;
    wire [8:0] flight_timer;
    wire [8:0] magnet_timer;
    wire [8:0] clone_timer;
    wire [8:0] ghost_timer;
    wire [8:0] double_timer;
    wire [8:0] mirror_timer;
    wire [8:0] invert_timer;
    wire [6:0] inv_timer;
    wire [6:0] seconds_left;
    wire [31:0] frame_counter;
    wire [3:0] last_pickup;
    wire last_pickup_valid;
    wire [4:0] collect_flash;
    wire [4:0] hit_flash;
    wire [4:0] bank_flash;
    wire [7:0] slot_valid;
    wire [71:0] slot_x_packed;
    wire [63:0] slot_y_packed;
    wire [31:0] slot_type_packed;
    wire [7:0] slot_scattered;
    wire obstacle_active;
    wire [8:0] obstacle_x;
    wire [1:0] obstacle_type;
    wire terrain_active;
    wire [9:0] terrain_x;
    wire [9:0] terrain_left;
    wire [1:0] terrain_type;

    bit_nut_state u_state (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(btn_left),
        .btn_right(btn_right),
        .btn_jump(btn_jump),
        .btn_bank(btn_bank),
        .btn_menu(btn_menu),
        .mode(mode),
        .player_x(player_x),
        .player_y(player_y),
        .jump_stage(jump_stage),
        .player_falling(player_falling),
        .hp(hp),
        .banked(banked),
        .unbanked(unbanked),
        .total_score(total_score),
        .risk(risk),
        .combo(combo),
        .shield(shield),
        .flight_timer(flight_timer),
        .magnet_timer(magnet_timer),
        .clone_timer(clone_timer),
        .ghost_timer(ghost_timer),
        .double_timer(double_timer),
        .mirror_timer(mirror_timer),
        .invert_timer(invert_timer),
        .inv_timer(inv_timer),
        .seconds_left(seconds_left),
        .frame_counter(frame_counter),
        .last_pickup(last_pickup),
        .last_pickup_valid(last_pickup_valid),
        .collect_flash(collect_flash),
        .hit_flash(hit_flash),
        .bank_flash(bank_flash),
        .slot_valid(slot_valid),
        .slot_x_packed(slot_x_packed),
        .slot_y_packed(slot_y_packed),
        .slot_type_packed(slot_type_packed),
        .slot_scattered(slot_scattered),
        .obstacle_active(obstacle_active),
        .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .terrain_active(terrain_active),
        .terrain_x(terrain_x),
        .terrain_left(terrain_left),
        .terrain_type(terrain_type)
    );

    wire [23:0] total_bcd;
    wire [23:0] banked_bcd;
    wire [7:0] seconds_bcd;
    bit_nut_hud_bcd u_bcd (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .total_score(total_score),
        .banked_score(banked),
        .seconds_left(seconds_left),
        .total_bcd(total_bcd),
        .banked_bcd(banked_bcd),
        .seconds_bcd(seconds_bcd)
    );

    wire [3:0] scene_color_index;
    wire sprite_squirrel_hit;
    wire [12:0] sprite_squirrel_address;
    wire sprite_squirrel_clone;
    wire sprite_squirrel_flash;
    wire sprite_item_hit;
    wire [11:0] sprite_item_address;
    wire sprite_item_flash;
    wire sprite_obstacle_hit;
    wire [11:0] sprite_obstacle_address;
    bit_nut_renderer u_renderer (
        .clk(clk),
        .resetn(resetn),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .de(timing_de),
        .mode(mode),
        .player_x(player_x),
        .player_y(player_y),
        .jump_stage(jump_stage),
        .player_falling(player_falling),
        .hp(hp),
        .risk(risk),
        .shield(shield),
        .flight_timer(flight_timer),
        .magnet_timer(magnet_timer),
        .clone_timer(clone_timer),
        .ghost_timer(ghost_timer),
        .double_timer(double_timer),
        .mirror_timer(mirror_timer),
        .invert_timer(invert_timer),
        .inv_timer(inv_timer),
        .unbanked(unbanked),
        .total_bcd(total_bcd),
        .banked_bcd(banked_bcd),
        .seconds_bcd(seconds_bcd),
        .frame_counter(frame_counter),
        .last_pickup(last_pickup),
        .last_pickup_valid(last_pickup_valid),
        .hit_flash(hit_flash),
        .slot_valid(slot_valid),
        .slot_x_packed(slot_x_packed),
        .slot_y_packed(slot_y_packed),
        .slot_type_packed(slot_type_packed),
        .slot_scattered(slot_scattered),
        .obstacle_active(obstacle_active),
        .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .terrain_active(terrain_active),
        .terrain_x(terrain_x),
        .terrain_left(terrain_left),
        .terrain_type(terrain_type),
        .sprite_squirrel_hit(sprite_squirrel_hit),
        .sprite_squirrel_address(sprite_squirrel_address),
        .sprite_squirrel_clone(sprite_squirrel_clone),
        .sprite_squirrel_flash(sprite_squirrel_flash),
        .sprite_item_hit(sprite_item_hit),
        .sprite_item_address(sprite_item_address),
        .sprite_item_flash(sprite_item_flash),
        .sprite_obstacle_hit(sprite_obstacle_hit),
        .sprite_obstacle_address(sprite_obstacle_address),
        .rgb(scene_color_index)
    );

    wire [3:0] color_index;
    bit_nut_sprite_overlay u_sprite_overlay (
        .clk(clk),
        .resetn(resetn),
        .scene_color(scene_color_index),
        .squirrel_hit(sprite_squirrel_hit),
        .squirrel_address(sprite_squirrel_address),
        .squirrel_clone(sprite_squirrel_clone),
        .squirrel_flash(sprite_squirrel_flash),
        .item_hit(sprite_item_hit),
        .item_address(sprite_item_address),
        .item_flash(sprite_item_flash),
        .obstacle_hit(sprite_obstacle_hit),
        .obstacle_address(sprite_obstacle_address),
        .color(color_index)
    );

    // The sprite ROM/compositor is the first registered color stage and the
    // output RGB register is the second.  Video metadata receives the same
    // two-clock delay, keeping the new synchronous BSRAM pixels aligned.
    wire [23:0] palette_rgb;
    bit_nut_palette u_palette (
        .index(color_index),
        .rgb(palette_rgb)
    );
    reg de_q;
    reg de_d;
    reg hsync_q;
    reg hsync_d;
    reg vsync_q;
    reg vsync_d;
    always @(posedge clk) begin
        if (!resetn) begin
            rgb <= 24'h0B1026;
            de_q <= 1'b0;
            de_d <= 1'b0;
            de <= 1'b0;
            hsync_q <= 1'b1;
            hsync_d <= 1'b1;
            hsync_n <= 1'b1;
            vsync_q <= 1'b1;
            vsync_d <= 1'b1;
            vsync_n <= 1'b1;
        end else begin
            rgb <= palette_rgb;
            de_q <= timing_de;
            de_d <= de_q;
            de <= de_d;
            hsync_q <= timing_hsync_n;
            hsync_d <= hsync_q;
            hsync_n <= hsync_d;
            vsync_q <= timing_vsync_n;
            vsync_d <= vsync_q;
            vsync_n <= vsync_d;
        end
    end

    assign debug_mode = mode;
    assign debug_hp = hp;
    assign debug_risk = risk;
    assign debug_score = total_score;
    assign debug_seconds = seconds_left;
endmodule

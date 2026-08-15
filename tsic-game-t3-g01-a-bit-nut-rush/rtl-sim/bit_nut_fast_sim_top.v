`timescale 1ns/1ps

// Simulation-only timing wrapper.  It evaluates one representative pixel from
// each hardware 2x2 block and explicitly runs the eight horizontal-blanking
// descriptor cycles.  Gameplay state, BCD and renderer are the production RTL.
module bit_nut_fast_sim_top (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_1,
    input  wire        btn_2,
    input  wire        btn_3,
    output reg  [23:0] rgb,
    output reg         pixel_valid,
    output wire [1:0]  debug_mode,
    output wire [1:0]  debug_hp,
    output wire [6:0]  debug_risk,
    output wire [19:0] debug_score,
    output wire [6:0]  debug_seconds,
    output wire        debug_chord_active,
    output wire [5:0]  debug_chord_frames,
    output wire        debug_bank_event,
    output wire        debug_menu_event
);
    localparam [1:0] PH_FRAME = 2'd0;
    localparam [1:0] PH_SCAN_INIT = 2'd1;
    localparam [1:0] PH_SCAN_SLOT = 2'd2;
    localparam [1:0] PH_ACTIVE = 2'd3;

    reg [1:0] phase;
    reg [7:0] logical_y;
    reg [8:0] logical_x;
    reg [2:0] scan_slot;

    wire frame_tick = phase == PH_FRAME;
    wire source_valid = phase == PH_ACTIVE;
    wire [9:0] scan_y = (logical_y == 0) ?
                         10'd524 :
                         {1'b0, logical_y, 1'b0} - 10'd1;
    wire [9:0] pixel_x =
        (phase == PH_SCAN_INIT) ? 10'd640 :
        (phase == PH_SCAN_SLOT) ? 10'd641 + {7'd0, scan_slot} :
        (phase == PH_ACTIVE) ? {logical_x, 1'b0} : 10'd0;
    wire [9:0] pixel_y =
        (phase == PH_ACTIVE) ? {1'b0, logical_y, 1'b0} :
        (phase == PH_FRAME) ? 10'd0 : scan_y;

    wire semantic_left;
    wire semantic_right;
    wire semantic_jump;
    wire semantic_bank;
    wire semantic_menu;
    bit_nut_three_button_adapter u_three_button (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_1_pressed(btn_1),
        .btn_2_pressed(btn_2),
        .btn_3_pressed(btn_3),
        .left(semantic_left),
        .right(semantic_right),
        .jump(semantic_jump),
        .bank(semantic_bank),
        .menu(semantic_menu),
        .chord_active_out(debug_chord_active),
        .chord_frames_out(debug_chord_frames)
    );
    assign debug_bank_event = semantic_bank;
    assign debug_menu_event = semantic_menu;

    always @(posedge clk) begin
        if (!resetn) begin
            phase <= PH_FRAME;
            logical_y <= 0;
            logical_x <= 0;
            scan_slot <= 0;
        end else begin
            case (phase)
                PH_FRAME: begin
                    logical_y <= 0;
                    logical_x <= 0;
                    scan_slot <= 0;
                    phase <= PH_SCAN_INIT;
                end
                PH_SCAN_INIT: begin
                    scan_slot <= 0;
                    phase <= PH_SCAN_SLOT;
                end
                PH_SCAN_SLOT: begin
                    if (scan_slot == 3'd7) begin
                        logical_x <= 0;
                        phase <= PH_ACTIVE;
                    end else begin
                        scan_slot <= scan_slot + 1'b1;
                    end
                end
                default: begin
                    if (logical_x == 9'd319) begin
                        logical_x <= 0;
                        if (logical_y == 8'd239) begin
                            logical_y <= 0;
                            phase <= PH_FRAME;
                        end else begin
                            logical_y <= logical_y + 1'b1;
                            phase <= PH_SCAN_INIT;
                        end
                    end else begin
                        logical_x <= logical_x + 1'b1;
                    end
                end
            endcase
        end
    end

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
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .btn_left(semantic_left), .btn_right(semantic_right),
        .btn_jump(semantic_jump), .btn_bank(semantic_bank),
        .btn_menu(semantic_menu),
        .mode(mode), .player_x(player_x), .player_y(player_y),
        .jump_stage(jump_stage), .player_falling(player_falling), .hp(hp),
        .banked(banked), .unbanked(unbanked), .total_score(total_score),
        .risk(risk), .combo(combo), .shield(shield),
        .flight_timer(flight_timer), .magnet_timer(magnet_timer),
        .clone_timer(clone_timer), .ghost_timer(ghost_timer),
        .double_timer(double_timer), .mirror_timer(mirror_timer),
        .invert_timer(invert_timer), .inv_timer(inv_timer),
        .seconds_left(seconds_left), .frame_counter(frame_counter),
        .last_pickup(last_pickup), .last_pickup_valid(last_pickup_valid),
        .collect_flash(collect_flash), .hit_flash(hit_flash),
        .bank_flash(bank_flash), .slot_valid(slot_valid),
        .slot_x_packed(slot_x_packed), .slot_y_packed(slot_y_packed),
        .slot_type_packed(slot_type_packed),
        .slot_scattered(slot_scattered),
        .obstacle_active(obstacle_active), .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .terrain_active(terrain_active), .terrain_x(terrain_x),
        .terrain_left(terrain_left),
        .terrain_type(terrain_type)
    );

    wire [23:0] total_bcd;
    wire [23:0] banked_bcd;
    wire [7:0] seconds_bcd;
    bit_nut_hud_bcd u_bcd (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .total_score(total_score), .banked_score(banked),
        .seconds_left(seconds_left), .total_bcd(total_bcd),
        .banked_bcd(banked_bcd), .seconds_bcd(seconds_bcd)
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
        .clk(clk), .resetn(resetn),
        .pixel_x(pixel_x), .pixel_y(pixel_y), .de(source_valid),
        .mode(mode), .player_x(player_x), .player_y(player_y),
        .jump_stage(jump_stage), .player_falling(player_falling), .hp(hp),
        .risk(risk), .shield(shield), .flight_timer(flight_timer),
        .magnet_timer(magnet_timer), .clone_timer(clone_timer),
        .ghost_timer(ghost_timer), .double_timer(double_timer),
        .mirror_timer(mirror_timer), .invert_timer(invert_timer),
        .inv_timer(inv_timer), .unbanked(unbanked),
        .total_bcd(total_bcd), .banked_bcd(banked_bcd),
        .seconds_bcd(seconds_bcd), .frame_counter(frame_counter),
        .last_pickup(last_pickup),
        .last_pickup_valid(last_pickup_valid),
        .hit_flash(hit_flash),
        .slot_valid(slot_valid), .slot_x_packed(slot_x_packed),
        .slot_y_packed(slot_y_packed),
        .slot_type_packed(slot_type_packed),
        .slot_scattered(slot_scattered),
        .obstacle_active(obstacle_active), .obstacle_x(obstacle_x),
        .obstacle_type(obstacle_type),
        .terrain_active(terrain_active), .terrain_x(terrain_x),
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
        .clk(clk), .resetn(resetn),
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

    reg valid_d;
    wire [23:0] palette_rgb;
    bit_nut_palette u_palette (
        .index(color_index),
        .rgb(palette_rgb)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            rgb <= 24'h0B1026;
            valid_d <= 0;
            pixel_valid <= 0;
        end else begin
            rgb <= palette_rgb;
            valid_d <= source_valid;
            pixel_valid <= valid_d;
        end
    end

    assign debug_mode = mode;
    assign debug_hp = hp;
    assign debug_risk = risk;
    assign debug_score = total_score;
    assign debug_seconds = seconds_left;
endmodule

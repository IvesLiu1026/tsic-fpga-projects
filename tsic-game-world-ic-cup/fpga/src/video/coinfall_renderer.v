`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

// World IC Cup renderer.
//
// The board still renders at a 320x240 logical resolution and doubles every
// logical pixel to the 640x480 HDMI raster.  The datapath intentionally keeps
// the original three stages: source coordinate register, scene/ROM register,
// and final RGB register.
module coinfall_renderer (
    input  wire        clk,
    input  wire        resetn,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [2:0]  state,
    input  wire [15:0] frame_id,
    input  wire [8:0]  player_x,
    input  wire [2:0]  selected_player,
    input  wire [6:0]  time_left,
    input  wire [11:0] time_bcd,
    input  wire [23:0] score_bcd,
    input  wire [23:0] high_score_bcd,
    input  wire [23:0] rank2_score_bcd,
    input  wire [23:0] rank3_score_bcd,
    input  wire [2:0]  quiz_index,
    input  wire        quiz_choice,
    input  wire        quiz_correct_side,
    input  wire        last_answer_correct,
    input  wire [5:0]  kick_timer,
    input  wire [2:0]  effect_kind,
    input  wire [9:0]  effect_timer,
    input  wire [6:0]  water_level,
    input  wire        flood_active,
    input  wire [5:0]  letter_mask,
    input  wire        easter_complete,
    input  wire [9:0]  skill_cooldown,
    input  wire [9:0]  skill_timer,
    input  wire [5:0]  skill_flash,
    input  wire [2:0]  skill_charge,
    input  wire        roulette_on,
    input  wire [3:0]  roulette_candidate,
    input  wire [3:0]  active_skill,
    input  wire [7:0]  roulette_timer,
    input  wire        roulette_skill_on,
    input  wire [5:0]  roulette_flash,
    input  wire [11:0] roulette_bcd,
    input  wire [7:0]  combo_count,
    input  wire [11:0] combo_bcd,
    input  wire [1:0]  combo_bonus,
    input  wire [3:0]  combo_progress,
    input  wire [5:0]  combo_flash,
    input  wire [`CF_DROP_SLOTS-1:0] drop_valid,
    input  wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus,
    input  wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus,
    input  wire [`CF_DROP_SLOTS*4-1:0] drop_type_bus,
    input  wire [`CF_DROP_SLOTS*3-1:0] drop_letter_bus,
    input  wire [4:0]  collect_flash,
    input  wire [4:0]  hit_flash,
    output reg  [23:0] rgb
);
    localparam [3:0] P_INK    = 4'h0;
    localparam [3:0] P_SKY    = 4'h1;
    localparam [3:0] P_STAND0 = 4'h2;
    localparam [3:0] P_STAND1 = 4'h3;
    localparam [3:0] P_CREAM  = 4'h4;
    localparam [3:0] P_GRASS0 = 4'h5;
    localparam [3:0] P_GRASS1 = 4'h6;
    localparam [3:0] P_LINE   = 4'h7;
    localparam [3:0] P_GOLD   = 4'h8;
    localparam [3:0] P_RED    = 4'h9;
    localparam [3:0] P_BLUE   = 4'hA;
    localparam [3:0] P_CYAN   = 4'hB;
    localparam [3:0] P_ORANGE = 4'hC;
    localparam [3:0] P_PINK   = 4'hD;
    localparam [3:0] P_WATER  = 4'hE;

    function [23:0] scene_palette;
        input [3:0] index;
        begin
            case (index)
                P_INK:    scene_palette = 24'h101629;
                P_SKY:    scene_palette = 24'h4A79B5;
                P_STAND0: scene_palette = 24'h172640;
                P_STAND1: scene_palette = 24'h294369;
                P_CREAM:  scene_palette = 24'hF3ECD9;
                P_GRASS0: scene_palette = 24'h177044;
                P_GRASS1: scene_palette = 24'h249755;
                P_LINE:   scene_palette = 24'hDCE8D7;
                P_GOLD:   scene_palette = 24'hF2C835;
                P_RED:    scene_palette = 24'hD83C38;
                P_BLUE:   scene_palette = 24'h2B83CC;
                P_CYAN:   scene_palette = 24'h76D7CF;
                P_ORANGE: scene_palette = 24'hE77C31;
                P_PINK:   scene_palette = 24'hDE6999;
                P_WATER:  scene_palette = 24'h367EB1;
                default:  scene_palette = 24'h080B14;
            endcase
        end
    endfunction

    // Must match PALETTE in fpga/tools/build_pet_palette.py.
    function [23:0] pet_palette;
        input [3:0] index;
        begin
            case (index)
                4'h1: pet_palette = 24'h16141F;
                4'h2: pet_palette = 24'h432B22;
                4'h3: pet_palette = 24'h9B5A39;
                4'h4: pet_palette = 24'hF1B170;
                4'h5: pet_palette = 24'hF2ECD9;
                4'h6: pet_palette = 24'h8F1F24;
                4'h7: pet_palette = 24'hE33822;
                4'h8: pet_palette = 24'hF2C835;
                4'h9: pet_palette = 24'h16703E;
                4'hA: pet_palette = 24'h31B45A;
                4'hB: pet_palette = 24'h144891;
                4'hC: pet_palette = 24'h2482CE;
                4'hD: pet_palette = 24'hDD6898;
                4'hE: pet_palette = 24'h8591A1;
                4'hF: pet_palette = 24'h6F462D;
                default: pet_palette = 24'h000000;
            endcase
        end
    endfunction

    function [8:0] drop_x_at;
        input [`CF_DROP_SLOTS*9-1:0] value;
        input [2:0] index;
        begin
            case (index)
                0: drop_x_at=value[8:0];
                1: drop_x_at=value[17:9];
                2: drop_x_at=value[26:18];
                3: drop_x_at=value[35:27];
                4: drop_x_at=value[44:36];
                5: drop_x_at=value[53:45];
                6: drop_x_at=value[62:54];
                default: drop_x_at=value[71:63];
            endcase
        end
    endfunction

    function [7:0] drop_y_at;
        input [`CF_DROP_SLOTS*8-1:0] value;
        input [2:0] index;
        begin
            case (index)
                0: drop_y_at=value[7:0];
                1: drop_y_at=value[15:8];
                2: drop_y_at=value[23:16];
                3: drop_y_at=value[31:24];
                4: drop_y_at=value[39:32];
                5: drop_y_at=value[47:40];
                6: drop_y_at=value[55:48];
                default: drop_y_at=value[63:56];
            endcase
        end
    endfunction

    function [3:0] drop_type_at;
        input [`CF_DROP_SLOTS*4-1:0] value;
        input [2:0] index;
        begin
            case (index)
                0: drop_type_at=value[3:0];
                1: drop_type_at=value[7:4];
                2: drop_type_at=value[11:8];
                3: drop_type_at=value[15:12];
                4: drop_type_at=value[19:16];
                5: drop_type_at=value[23:20];
                6: drop_type_at=value[27:24];
                default: drop_type_at=value[31:28];
            endcase
        end
    endfunction

    function [2:0] drop_letter_at;
        input [`CF_DROP_SLOTS*3-1:0] value;
        input [2:0] index;
        begin
            case (index)
                0: drop_letter_at=value[2:0];
                1: drop_letter_at=value[5:3];
                2: drop_letter_at=value[8:6];
                3: drop_letter_at=value[11:9];
                4: drop_letter_at=value[14:12];
                5: drop_letter_at=value[17:15];
                6: drop_letter_at=value[20:18];
                default: drop_letter_at=value[23:21];
            endcase
        end
    endfunction

    // Only these six 8x8 glyphs exist in hardware: I, C, 創, 造, 未, 來.
    // They are also reused on the falling letter tiles.
    function [7:0] slogan_row;
        input [2:0] glyph;
        input [2:0] row;
        begin
            slogan_row = 8'b0;
            case (glyph)
                0: case (row) // I
                    0:slogan_row=8'b00111100; 1:slogan_row=8'b00011000;
                    2:slogan_row=8'b00011000; 3:slogan_row=8'b00011000;
                    4:slogan_row=8'b00011000; 5:slogan_row=8'b00011000;
                    6:slogan_row=8'b00011000; default:slogan_row=8'b00111100;
                endcase
                1: case (row) // C
                    0:slogan_row=8'b00111100; 1:slogan_row=8'b01100110;
                    2:slogan_row=8'b11000000; 3:slogan_row=8'b11000000;
                    4:slogan_row=8'b11000000; 5:slogan_row=8'b11000000;
                    6:slogan_row=8'b01100110; default:slogan_row=8'b00111100;
                endcase
                2: case (row) // 創 (limited camp-title glyph)
                    0:slogan_row=8'b11010111; 1:slogan_row=8'b10110101;
                    2:slogan_row=8'b11110111; 3:slogan_row=8'b10110100;
                    4:slogan_row=8'b11110111; 5:slogan_row=8'b00110101;
                    6:slogan_row=8'b11110111; default:slogan_row=8'b00000100;
                endcase
                3: case (row) // 造
                    0:slogan_row=8'b01010000; 1:slogan_row=8'b11111110;
                    2:slogan_row=8'b01010000; 3:slogan_row=8'b01111100;
                    4:slogan_row=8'b01000100; 5:slogan_row=8'b01111100;
                    6:slogan_row=8'b10000000; default:slogan_row=8'b11111110;
                endcase
                4: case (row) // 未
                    0:slogan_row=8'b00011000; 1:slogan_row=8'b11111111;
                    2:slogan_row=8'b00011000; 3:slogan_row=8'b01111110;
                    4:slogan_row=8'b00111100; 5:slogan_row=8'b01011010;
                    6:slogan_row=8'b10011001; default:slogan_row=8'b00011000;
                endcase
                default: case (row) // 來
                    0:slogan_row=8'b01011010; 1:slogan_row=8'b11111111;
                    2:slogan_row=8'b00011000; 3:slogan_row=8'b01111110;
                    4:slogan_row=8'b01011010; 5:slogan_row=8'b10011001;
                    6:slogan_row=8'b00011000; default:slogan_row=8'b00011000;
                endcase
            endcase
        end
    endfunction

    function [3:0] ball_pixel;
        input [2:0] row;
        input [2:0] column;
        reg [31:0] pixels;
        begin
            case (row)
                0:pixels=32'h00444400;
                1:pixels=32'h04000040;
                2:pixels=32'h40044004;
                3:pixels=32'h40400404;
                4:pixels=32'h40400404;
                5:pixels=32'h40044004;
                6:pixels=32'h04000040;
                default:pixels=32'h00444400;
            endcase
            case (column)
                0:ball_pixel=pixels[31:28]; 1:ball_pixel=pixels[27:24];
                2:ball_pixel=pixels[23:20]; 3:ball_pixel=pixels[19:16];
                4:ball_pixel=pixels[15:12]; 5:ball_pixel=pixels[11:8];
                6:ball_pixel=pixels[7:4]; default:ball_pixel=pixels[3:0];
            endcase
        end
    endfunction

    function [3:0] drop_pixel_at;
        input [3:0] kind;
        input [2:0] letter;
        input [2:0] row;
        input [2:0] column;
        reg [7:0] glyph_bits;
        reg square_edge;
        reg diagonal;
        reg [3:0] object_color;
        begin
            glyph_bits = slogan_row(letter, row);
            square_edge = row == 0 || row == 7 ||
                          column == 0 || column == 7;
            diagonal = row == column || row == 3'd7-column;
            drop_pixel_at = 4'd0;
            case (kind)
                `CF_DROP_PLUS1: object_color = P_GOLD;
                `CF_DROP_PLUS3: object_color = P_ORANGE;
                `CF_DROP_PLUS5: object_color = P_CYAN;
                default: object_color = P_CREAM;
            endcase
            if (kind <= `CF_DROP_PLUS5) begin
                if (square_edge)
                    drop_pixel_at = object_color;
                else if (row == 3 || row == 4 ||
                         column == 3 || column == 4)
                    drop_pixel_at = P_CREAM;
            end else case (kind)
                `CF_DROP_MINUS3: begin
                    if (square_edge) drop_pixel_at = P_RED;
                    if ((row == 3 || row == 4) &&
                        column >= 2 && column <= 5)
                        drop_pixel_at = P_ORANGE;
                end
                `CF_DROP_MINUS5: begin
                    if (square_edge) drop_pixel_at = P_RED;
                    if (diagonal)
                        drop_pixel_at = P_ORANGE;
                end
                `CF_DROP_TIME: begin
                    if (square_edge) drop_pixel_at = P_CREAM;
                    if ((column == 3 && row >= 2 && row <= 4) ||
                        (row == 4 && column >= 3 && column <= 5))
                        drop_pixel_at = P_CYAN;
                end
                `CF_DROP_SPONGE: begin
                    if (row == 0 || row == 7 ||
                        column == 0 || column == 7)
                        drop_pixel_at = P_GOLD;
                    else if (row[0] == column[0])
                        drop_pixel_at = P_ORANGE;
                end
                `CF_DROP_RED_CARD: begin
                    drop_pixel_at = square_edge ? P_RED : P_GOLD;
                end
                `CF_DROP_CHARGE: begin
                    if (square_edge || diagonal)
                        drop_pixel_at = P_CYAN;
                    if ((column == 3 || column == 4) &&
                        row >= 2 && row <= 5)
                        drop_pixel_at = P_ORANGE;
                end
                default: begin
                    if (letter < 6 && glyph_bits[3'd7-column])
                        drop_pixel_at = P_GOLD;
                end
            endcase
        end
    endfunction

    function [3:0] bcd6_at;
        input [23:0] value;
        input [2:0] index;
        begin
            case (index)
                0:bcd6_at=value[23:20]; 1:bcd6_at=value[19:16];
                2:bcd6_at=value[15:12]; 3:bcd6_at=value[11:8];
                4:bcd6_at=value[7:4]; default:bcd6_at=value[3:0];
            endcase
        end
    endfunction

    function [3:0] bcd3_at;
        input [11:0] value;
        input [1:0] index;
        begin
            case (index)
                0:bcd3_at=value[11:8];
                1:bcd3_at=value[7:4];
                default:bcd3_at=value[3:0];
            endcase
        end
    endfunction

    // Scan the eight falling objects during horizontal blanking.  Active
    // video then needs only four tiny line descriptors instead of eight full
    // object comparisons on every pixel.
    wire [9:0] scan_offset = pixel_x - 10'd641;
    wire [2:0] scan_slot = scan_offset[2:0];
    wire [8:0] scan_drop_x = drop_x_at(drop_x_bus, scan_slot);
    wire [7:0] scan_drop_y = drop_y_at(drop_y_bus, scan_slot);
    wire [3:0] scan_drop_type = drop_type_at(drop_type_bus, scan_slot);
    wire [2:0] scan_drop_letter = drop_letter_at(drop_letter_bus, scan_slot);
    wire [9:0] next_scan_target = (pixel_y + 10'd1) >> 1;

    reg [7:0] scan_target_y;
    wire [7:0] scan_row_delta = scan_target_y - scan_drop_y;
    reg [2:0] line_count;
    reg [3:0] line_valid;
    reg [8:0] line_x0, line_x1, line_x2, line_x3;
    reg [3:0] line_type0, line_type1, line_type2, line_type3;
    reg [2:0] line_letter0, line_letter1, line_letter2, line_letter3;
    reg [2:0] line_row0, line_row1, line_row2, line_row3;

    always @(posedge clk) begin
        if (!resetn) begin
            scan_target_y <= 0;
            line_count <= 0;
            line_valid <= 0;
            line_x0 <= 0; line_x1 <= 0; line_x2 <= 0; line_x3 <= 0;
            line_type0 <= 0; line_type1 <= 0; line_type2 <= 0; line_type3 <= 0;
            line_letter0 <= 0; line_letter1 <= 0;
            line_letter2 <= 0; line_letter3 <= 0;
            line_row0 <= 0; line_row1 <= 0; line_row2 <= 0; line_row3 <= 0;
        end else if (pixel_x == 10'd640) begin
            scan_target_y <= pixel_y == 10'd524
                ? 8'd0 : next_scan_target[7:0];
            line_count <= 0;
            line_valid <= 0;
        end else if (pixel_x >= 10'd641 && pixel_x < 10'd649) begin
            if (drop_valid[scan_slot] &&
                scan_target_y >= scan_drop_y &&
                {1'b0, scan_target_y} < {1'b0, scan_drop_y} + 9'd8) begin
                if (line_count < 3'd4) begin
                    case (line_count)
                        0: begin
                            line_x0 <= scan_drop_x; line_type0 <= scan_drop_type;
                            line_letter0 <= scan_drop_letter;
                            line_row0 <= scan_row_delta[2:0];
                            line_valid[0] <= 1'b1;
                        end
                        1: begin
                            line_x1 <= scan_drop_x; line_type1 <= scan_drop_type;
                            line_letter1 <= scan_drop_letter;
                            line_row1 <= scan_row_delta[2:0];
                            line_valid[1] <= 1'b1;
                        end
                        2: begin
                            line_x2 <= scan_drop_x; line_type2 <= scan_drop_type;
                            line_letter2 <= scan_drop_letter;
                            line_row2 <= scan_row_delta[2:0];
                            line_valid[2] <= 1'b1;
                        end
                        default: begin
                            line_x3 <= scan_drop_x; line_type3 <= scan_drop_type;
                            line_letter3 <= scan_drop_letter;
                            line_row3 <= scan_row_delta[2:0];
                            line_valid[3] <= 1'b1;
                        end
                    endcase
                    line_count <= line_count + 1'b1;
                end else if (scan_drop_type == `CF_DROP_RED_CARD) begin
                    line_x3 <= scan_drop_x; line_type3 <= scan_drop_type;
                    line_letter3 <= scan_drop_letter;
                    line_row3 <= scan_row_delta[2:0];
                    line_valid[3] <= 1'b1;
                end
            end
        end
    end

    // Stage zero: physical-to-logical coordinate register.
    wire [8:0] source_lx = pixel_x[9:1];
    wire [7:0] source_ly = pixel_y[8:1];
    reg [8:0] lx_s0;
    reg [7:0] ly_s0;
    wire [8:0] lx = lx_s0;
    wire [7:0] ly = ly_s0;

    reg [3:0] scene_color;
    reg [8:0] center_dx;
    reg [7:0] center_dy;
    reg [7:0] water_top;
    reg [6:0] quiz_definition_message;
    reg [6:0] quiz_correct_message;
    reg [6:0] quiz_wrong_message;
    reg [6:0] quiz_left_message;
    reg [6:0] quiz_right_message;
    reg [6:0] effect_message;
    reg [6:0] skill_message;
    reg [6:0] skill_state_message;
    reg [6:0] roulette_message;
    reg [7:0] skill_progress_width;
    reg [5:0] kick_phase;
    reg [8:0] ball_x;
    reg [7:0] ball_y;
    reg [3:0] ball_color;

    reg drop_hit;
    reg [3:0] drop_kind;
    reg [2:0] drop_letter;
    reg [2:0] drop_dx;
    reg [8:0] drop_dx_wide;
    reg [2:0] drop_row;
    reg [3:0] drop_pixel_color;
    reg [8:0] ball_dx_wide;
    reg [7:0] ball_dy_wide;

    reg text_request;
    reg text_mode_font;
    reg [6:0] text_message;
    reg [3:0] text_index;
    reg [2:0] text_gx;
    reg [2:0] text_gy;
    reg [3:0] text_request_color;
    reg [5:0] font_slot;

    localparam [1:0] TEXT_MESSAGE = 2'd0;
    localparam [1:0] TEXT_DIGITS6 = 2'd1;
    localparam [1:0] TEXT_DIGITS3 = 2'd2;
    reg        text_desc_valid;
    reg [1:0]  text_desc_kind;
    reg        text_desc_scale1;
    reg [6:0]  text_desc_message;
    reg [23:0] text_desc_value;
    reg [8:0]  text_desc_ox;
    reg [7:0]  text_desc_oy;
    reg [3:0]  text_desc_color;
    reg [8:0]  text_rx;
    reg [7:0]  text_ry;

    reg pet_hit;
    reg [3:0] pet_frame;
    reg [4:0] pet_src_x;
    reg [4:0] pet_src_y;
    reg [13:0] pet_addr;
    reg        pet_desc_valid;
    reg [2:0]  pet_desc_player;
    reg        pet_desc_pose;
    reg        pet_desc_flip;
    reg [8:0]  pet_desc_ox;
    reg [7:0]  pet_desc_oy;
    reg [8:0]  pet_dx_wide;
    reg [7:0]  pet_dy_wide;

    reg        slogan_desc_valid;
    reg [8:0]  slogan_desc_ox;
    reg [7:0]  slogan_desc_oy;
    reg [5:0]  slogan_desc_mask;
    reg [8:0]  slogan_dx_wide;
    reg [7:0]  slogan_dy_wide;
    reg        slogan_glyph_valid;
    reg [2:0]  slogan_glyph;
    reg        slogan_present;
    reg [8:0]  slogan_local_x_wide;
    reg [3:0]  slogan_local_x;
    reg [7:0]  slogan_row_bits;
    wire [3:0] pet_index;
    wire [4:0] font_row_bits;
    wire [4:0] message_row_bits;

    reg [3:0] scene_color_d;
    reg pet_hit_d;
    reg text_request_d;
    reg text_mode_font_d;
    reg [2:0] text_gx_d;
    reg [3:0] text_color_d;

    wire text_on = text_request_d &&
        (text_mode_font_d
            ? font_row_bits[3'd4-text_gx_d]
            : message_row_bits[3'd4-text_gx_d]);

    pet_index_rom u_pet_rom (
        .clk(clk),
        .addr(pet_addr),
        .data(pet_index)
    );
    font5x7_rom u_font_rom (
        .clk(clk),
        .glyph_slot(font_slot),
        .row(text_gy),
        .row_bits(font_row_bits)
    );
    message_row_rom u_message_rom (
        .clk(clk),
        .message(text_message),
        .index(text_index),
        .row(text_gy),
        .row_bits(message_row_bits)
    );

    // State-specific scheduling below selects at most one descriptor for the
    // current scan pixel.  These tasks only fill that compact descriptor; all
    // glyph geometry is evaluated once after the scene case statement.
    task select_message;
        input [6:0] message;
        input [8:0] ox;
        input [7:0] oy;
        input scale1;
        input [3:0] color;
        begin
            text_desc_valid = 1'b1;
            text_desc_kind = TEXT_MESSAGE;
            text_desc_scale1 = scale1;
            text_desc_message = message;
            text_desc_ox = ox;
            text_desc_oy = oy;
            text_desc_color = color;
        end
    endtask

    task select_digits6;
        input [23:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [3:0] color;
        begin
            text_desc_valid = 1'b1;
            text_desc_kind = TEXT_DIGITS6;
            text_desc_scale1 = 1'b0;
            text_desc_value = value;
            text_desc_ox = ox;
            text_desc_oy = oy;
            text_desc_color = color;
        end
    endtask

    task select_digits3;
        input [11:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [3:0] color;
        begin
            text_desc_valid = 1'b1;
            text_desc_kind = TEXT_DIGITS3;
            text_desc_scale1 = 1'b0;
            text_desc_value = {12'b0,value};
            text_desc_ox = ox;
            text_desc_oy = oy;
            text_desc_color = color;
        end
    endtask

    task select_pet;
        input [2:0] player;
        input pose;
        input flip;
        input [8:0] ox;
        input [7:0] oy;
        begin
            pet_desc_valid = 1'b1;
            pet_desc_player = player;
            pet_desc_pose = pose;
            pet_desc_flip = flip;
            pet_desc_ox = ox;
            pet_desc_oy = oy;
        end
    endtask

    task select_slogan;
        input [8:0] ox;
        input [7:0] oy;
        input [5:0] mask;
        begin
            slogan_desc_valid = 1'b1;
            slogan_desc_ox = ox;
            slogan_desc_oy = oy;
            slogan_desc_mask = mask;
        end
    endtask

    task offer_player_card;
        input [2:0] player;
        input [8:0] card_left;
        begin
            if (lx >= card_left && lx < card_left + 9'd58 &&
                ly >= 8'd58 && ly < 8'd108) begin
                if (lx == card_left || lx == card_left + 9'd57 ||
                    ly == 8'd58 || ly == 8'd107)
                    scene_color = selected_player == player
                        ? P_GOLD : P_STAND1;
            end
        end
    endtask

    always @* begin
        // Shared stadium: blue sky, compact stands, and a procedural pitch.
        scene_color = P_SKY;
        center_dx = lx >= 9'd160 ? lx-9'd160 : 9'd160-lx;
        center_dy = ly >= 8'd160 ? ly-8'd160 : 8'd160-ly;
        water_top = 8'd240;
        if (ly >= 8'd30 && ly < 8'd92)
            scene_color = ly[4] ? P_STAND0 : P_STAND1;
        if (ly >= 8'd38 && ly < 8'd86 &&
            ((lx[3:0] + ly[3:0] + frame_id[3:0]) & 4'hF) == 4'h4)
            scene_color = lx[4] ? P_CREAM : P_GOLD;
        if (ly >= 8'd92)
            scene_color = lx[5] ? P_GRASS0 : P_GRASS1;
        if (ly >= 8'd104 && ly <= 8'd228 && lx >= 9'd10 && lx <= 9'd309) begin
            if (lx == 9'd10 || lx == 9'd309 || ly == 8'd104 || ly == 8'd228 ||
                lx == 9'd159 || lx == 9'd160)
                scene_color = P_LINE;
            if (center_dx + center_dy >= 9'd29 &&
                center_dx + center_dy <= 9'd31)
                scene_color = P_LINE;
            if (((lx == 9'd10 || lx == 9'd62 || lx == 9'd257 || lx == 9'd309) &&
                 ly >= 8'd136 && ly <= 8'd196) ||
                ((ly == 8'd136 || ly == 8'd196) &&
                 ((lx >= 9'd10 && lx <= 9'd62) ||
                  (lx >= 9'd257 && lx <= 9'd309))))
                scene_color = P_LINE;
        end
        if (ly < 8'd30)
            scene_color = P_INK;
        if (ly == 8'd29)
            scene_color = P_GOLD;

        text_request = 1'b0;
        text_mode_font = 1'b0;
        text_message = 0;
        text_index = 0;
        text_gx = 0;
        text_gy = 0;
        text_request_color = P_CREAM;
        font_slot = 0;
        text_desc_valid = 1'b0;
        text_desc_kind = TEXT_MESSAGE;
        text_desc_scale1 = 1'b0;
        text_desc_message = 0;
        text_desc_value = 0;
        text_desc_ox = 0;
        text_desc_oy = 0;
        text_desc_color = P_CREAM;
        text_rx = 0;
        text_ry = 0;

        pet_hit = 1'b0;
        pet_frame = 0;
        pet_src_x = 0;
        pet_src_y = 0;
        pet_desc_valid = 1'b0;
        pet_desc_player = 0;
        pet_desc_pose = 1'b0;
        pet_desc_flip = 1'b0;
        pet_desc_ox = 0;
        pet_desc_oy = 0;
        pet_dx_wide = 0;
        pet_dy_wide = 0;

        slogan_desc_valid = 1'b0;
        slogan_desc_ox = 0;
        slogan_desc_oy = 0;
        slogan_desc_mask = 0;
        slogan_dx_wide = 0;
        slogan_dy_wide = 0;
        slogan_glyph_valid = 1'b0;
        slogan_glyph = 0;
        slogan_present = 1'b0;
        slogan_local_x_wide = 0;
        slogan_local_x = 0;
        slogan_row_bits = 0;

        drop_hit = 1'b0;
        drop_kind = 0;
        drop_letter = 0;
        drop_dx = 0;
        drop_dx_wide = 0;
        drop_row = 0;
        drop_pixel_color = 0;
        ball_dx_wide = 0;
        ball_dy_wide = 0;

        quiz_definition_message = 6'd16;
        quiz_correct_message = 6'd10;
        quiz_wrong_message = 6'd7;
        case (quiz_index)
            0: begin
                quiz_definition_message=6'd16;
                quiz_correct_message=6'd10; quiz_wrong_message=6'd7;
            end
            1: begin
                quiz_definition_message=6'd17;
                quiz_correct_message=6'd7; quiz_wrong_message=6'd10;
            end
            2: begin
                quiz_definition_message=6'd18;
                quiz_correct_message=6'd3; quiz_wrong_message=6'd5;
            end
            3: begin
                quiz_definition_message=6'd19;
                quiz_correct_message=6'd5; quiz_wrong_message=6'd12;
            end
            4: begin
                quiz_definition_message=6'd20;
                quiz_correct_message=6'd12; quiz_wrong_message=6'd3;
            end
            5: begin
                quiz_definition_message=6'd21;
                quiz_correct_message=6'd10; quiz_wrong_message=6'd12;
            end
            6: begin
                quiz_definition_message=6'd22;
                quiz_correct_message=6'd7; quiz_wrong_message=6'd5;
            end
            default: begin
                quiz_definition_message=6'd23;
                quiz_correct_message=6'd3; quiz_wrong_message=6'd10;
            end
        endcase
        if (quiz_correct_side) begin
            quiz_left_message = quiz_wrong_message;
            quiz_right_message = quiz_correct_message;
        end else begin
            quiz_left_message = quiz_correct_message;
            quiz_right_message = quiz_wrong_message;
        end

        case (effect_kind)
            `CF_EFFECT_THROW_IN: effect_message=6'd32;
            `CF_EFFECT_VAR_SLOW: effect_message=6'd33;
            `CF_EFFECT_GOAL_FRAME: effect_message=6'd34;
            `CF_EFFECT_VAR_REVERSAL: effect_message=6'd35;
            `CF_EFFECT_FLOOD: effect_message=6'd36;
            default: effect_message=6'd37;
        endcase

        case (selected_player)
            0: skill_message=6'd48;
            1: skill_message=6'd49;
            2: skill_message=6'd50;
            3: skill_message=6'd51;
            default: skill_message=6'd52;
        endcase
        roulette_message = 7'd56 +
            {3'b000,(roulette_on ? roulette_candidate : active_skill)};
        if (skill_timer != 0)
            skill_state_message=6'd54;
        else if (skill_cooldown == 0)
            skill_state_message=6'd53;
        else
            skill_state_message=6'd55;
        if (skill_cooldown == 0)
            skill_progress_width=8'd112;
        else if (skill_cooldown[9:3] >= 7'd112)
            skill_progress_width=8'd0;
        else
            skill_progress_width=8'd112-{1'b0,skill_cooldown[9:3]};

        kick_phase = kick_timer <= 6'd30 ? 6'd30-kick_timer : 6'd0;
        if (quiz_choice) begin
            ball_x = 9'd164 + {2'b0,kick_phase,1'b0};
            ball_y = 8'd188 - {1'b0,kick_phase,1'b0};
        end else begin
            ball_x = 9'd140 - {2'b0,kick_phase,1'b0};
            ball_y = 8'd188 - {1'b0,kick_phase,1'b0};
        end
        ball_color = 0;

        case (state)
            `CF_STATE_SELECT: begin
                // Five visible cards plus selected player's real name and the
                // proposal's football-position / IC-industry pairing.
                if (ly >= 8'd58 && ly < 8'd108)
                    scene_color = P_STAND0;
                offer_player_card(3'd0, 9'd5);
                offer_player_card(3'd1, 9'd68);
                offer_player_card(3'd2, 9'd131);
                offer_player_card(3'd3, 9'd194);
                offer_player_card(3'd4, 9'd257);
                if (ly >= 8'd70 && ly < 8'd102) begin
                    if (lx < 9'd68)
                        select_pet(3'd0, 1'b0, 1'b0, 9'd18, 8'd70);
                    else if (lx < 9'd131)
                        select_pet(3'd1, 1'b0, 1'b0, 9'd81, 8'd70);
                    else if (lx < 9'd194)
                        select_pet(3'd2, 1'b0, 1'b0, 9'd144, 8'd70);
                    else if (lx < 9'd257)
                        select_pet(3'd3, 1'b0, 1'b0, 9'd207, 8'd70);
                    else
                        select_pet(3'd4, 1'b0, 1'b0, 9'd270, 8'd70);
                end
                if (lx >= 9'd52 && lx <= 9'd267 && ly >= 8'd112 && ly <= 8'd169)
                    scene_color = P_INK;
                if ((lx == 9'd52 || lx == 9'd267) && ly >= 8'd112 && ly <= 8'd169)
                    scene_color = P_GOLD;
                if ((ly == 8'd112 || ly == 8'd169) && lx >= 9'd52 && lx <= 9'd267)
                    scene_color = P_GOLD;

                if (ly >= 8'd8 && ly < 8'd22)
                    select_message(6'd0, 9'd64, 8'd8, 1'b1, P_GOLD);
                else if (ly >= 8'd39 && ly < 8'd46)
                    select_message(6'd1, 9'd108, 8'd39, 1'b0, P_CREAM);
                else if (ly >= 8'd118 && ly < 8'd125)
                    select_message(6'd24 + {3'b0,selected_player},
                                   9'd104, 8'd118, 1'b0, P_CYAN);
                else if (ly >= 8'd132 && ly < 8'd139) begin
                    case (selected_player)
                        0: select_message(6'd2, 9'd112, 8'd132, 1'b0, P_GOLD);
                        1: select_message(6'd4, 9'd112, 8'd132, 1'b0, P_GOLD);
                        2: select_message(6'd6, 9'd112, 8'd132, 1'b0, P_GOLD);
                        3: select_message(6'd8, 9'd112, 8'd132, 1'b0, P_GOLD);
                        default:
                           select_message(6'd11, 9'd104, 8'd132, 1'b0, P_GOLD);
                    endcase
                end else if (ly >= 8'd146 && ly < 8'd153) begin
                    if (selected_player == 3'd3 && lx >= 9'd192)
                        select_message(6'd10, 9'd192, 8'd146, 1'b0, P_CYAN);
                    else begin
                        case (selected_player)
                            0: select_message(6'd3, 9'd104, 8'd146, 1'b0, P_CREAM);
                            1: select_message(6'd5, 9'd104, 8'd146, 1'b0, P_CREAM);
                            2: select_message(6'd7, 9'd104, 8'd146, 1'b0, P_CREAM);
                            3: select_message(6'd9, 9'd104, 8'd146, 1'b0, P_CREAM);
                            default:
                               select_message(6'd12, 9'd104, 8'd146, 1'b0, P_CREAM);
                        endcase
                    end
                end else if (ly >= 8'd158 && ly < 8'd165) begin
                    select_message(skill_message, 9'd116, 8'd158, 1'b0,
                                   P_CYAN);
                end else if (ly >= 8'd180 && ly < 8'd187)
                    select_message(6'd13, 9'd96, 8'd180, 1'b0, P_GOLD);
                else if (ly >= 8'd194 && ly < 8'd201)
                    select_message(6'd14, 9'd108, 8'd194, 1'b0, P_CREAM);
            end

            `CF_STATE_PLAY: begin
                // Live object raster from the four blanking-time descriptors.
                if (line_valid[0] && lx >= line_x0 && lx < line_x0 + 9'd8) begin
                    drop_hit=1; drop_kind=line_type0; drop_letter=line_letter0;
                    drop_dx_wide=lx-line_x0;
                    drop_dx=drop_dx_wide[2:0]; drop_row=line_row0;
                end
                if (line_valid[1] && lx >= line_x1 && lx < line_x1 + 9'd8) begin
                    drop_hit=1; drop_kind=line_type1; drop_letter=line_letter1;
                    drop_dx_wide=lx-line_x1;
                    drop_dx=drop_dx_wide[2:0]; drop_row=line_row1;
                end
                if (line_valid[2] && lx >= line_x2 && lx < line_x2 + 9'd8) begin
                    drop_hit=1; drop_kind=line_type2; drop_letter=line_letter2;
                    drop_dx_wide=lx-line_x2;
                    drop_dx=drop_dx_wide[2:0]; drop_row=line_row2;
                end
                if (line_valid[3] && lx >= line_x3 && lx < line_x3 + 9'd8) begin
                    drop_hit=1; drop_kind=line_type3; drop_letter=line_letter3;
                    drop_dx_wide=lx-line_x3;
                    drop_dx=drop_dx_wide[2:0]; drop_row=line_row3;
                end
                drop_pixel_color = drop_pixel_at(drop_kind, drop_letter,
                                                 drop_row, drop_dx);
                if (drop_hit && drop_pixel_color != 0)
                    scene_color = drop_pixel_color;

                // Persistent flood is independent from whichever timed effect
                // is currently active.  The state ends the run at level 42.
                water_top = water_level >= 7'd120
                    ? 8'd120 : 8'd240-water_level;
                if (flood_active && water_level != 0 && ly >= water_top)
                    scene_color = (lx[3:0] + frame_id[3:0]) < 4'd3
                        ? P_CYAN : P_WATER;

                select_pet(selected_player, 1'b0, 1'b0,
                           player_x, `CF_PLAYER_Y);

                // Compact character-skill strip.  A shrinking cooldown bar
                // keeps the new abilities readable without covering play.
                if (lx >= 9'd4 && lx <= 9'd163 &&
                    ly >= 8'd68 && ly <= 8'd94)
                    scene_color = P_INK;
                if (((lx == 9'd4 || lx == 9'd163) &&
                     ly >= 8'd68 && ly <= 8'd94) ||
                    ((ly == 8'd68 || ly == 8'd94) &&
                     lx >= 9'd4 && lx <= 9'd163))
                    scene_color = (skill_flash != 0 && frame_id[2])
                        ? P_CREAM : skill_timer != 0 ? P_CYAN : P_GOLD;
                if (ly >= 8'd90 && ly <= 8'd92 && lx >= 9'd8 &&
                    lx < 9'd8 + {1'b0,skill_progress_width})
                    scene_color = skill_timer != 0 ? P_CYAN : P_GOLD;

                // The automatic roulette has a separate right-hand panel so
                // ACTION/character status and charge-driven skills remain
                // visible at the same time.
                if (lx >= 9'd168 && lx <= 9'd316 &&
                    ly >= 8'd68 && ly <= 8'd102)
                    scene_color = P_INK;
                if (((lx == 9'd168 || lx == 9'd316) &&
                     ly >= 8'd68 && ly <= 8'd102) ||
                    ((ly == 8'd68 || ly == 8'd102) &&
                     lx >= 9'd168 && lx <= 9'd316))
                    scene_color = (roulette_flash != 0 && frame_id[2])
                        ? P_CREAM : roulette_on ? P_GOLD :
                          roulette_skill_on ? P_CYAN :
                          combo_flash != 0 ? P_ORANGE : P_STAND1;

                // Five energy cells and the ten-catch milestone meter use
                // tiny procedural bars instead of another bitmap resource.
                if (ly >= 8'd89 && ly <= 8'd95 &&
                    lx >= 9'd224 && lx < 9'd304) begin
                    center_dx = lx - 9'd224;
                    if (center_dx[3:0] < 4'd12)
                        scene_color = center_dx[6:4] < skill_charge
                            ? (roulette_on ? P_GOLD : P_CYAN) : P_STAND0;
                end
                if (ly >= 8'd98 && ly <= 8'd100 &&
                    lx >= 9'd232 && lx < 9'd312) begin
                    center_dx = lx - 9'd232;
                    if (center_dx[2:0] < 3'd6)
                        scene_color = center_dx[6:3] < combo_progress
                            ? P_GOLD : P_STAND0;
                end

                // HUD: score, raw countdown converted by the shared BCD unit,
                // collected camp-title glyphs, and the current formal effect.
                select_slogan(9'd136, 8'd34, letter_mask);

                if (ly >= 8'd9 && ly < 8'd16) begin
                    if (lx < 9'd56)
                        select_message(6'd38, 9'd8, 8'd9, 1'b0, P_GOLD);
                    else if (lx < 9'd224)
                        select_digits6(score_bcd, 9'd56, 8'd9, P_CREAM);
                    else if (lx < 9'd264)
                        select_message(6'd39, 9'd224, 8'd9, 1'b0, P_GOLD);
                    else
                        select_digits3(time_bcd, 9'd264, 8'd9,
                                       time_left <= 7'd10 ? P_RED : P_CREAM);
                end else if (ly >= 8'd38 && ly < 8'd45)
                    select_message(6'd43, 9'd8, 8'd38, 1'b0, P_CREAM);
                else if (flood_active && ly >= 8'd54 && ly < 8'd61 &&
                         lx < 9'd184)
                    select_message(6'd36, 9'd8, 8'd54, 1'b0, P_CYAN);
                else if (effect_timer != 0 && ly >= 8'd52 && ly < 8'd59)
                    select_message(effect_message, 9'd184, 8'd52, 1'b0,
                                   effect_kind < `CF_EFFECT_FLOOD ? P_CYAN : P_RED);
                else if (ly >= 8'd71 && ly < 8'd79) begin
                    if (lx < 9'd168 && ly >= 8'd72)
                        select_message(skill_message, 9'd8, 8'd72, 1'b0,
                                       skill_timer != 0 ? P_CYAN : P_CREAM);
                    else if (lx >= 9'd168 && lx < 9'd284 &&
                             (roulette_on || roulette_skill_on ||
                              roulette_flash != 0))
                        select_message(roulette_message, 9'd172, 8'd71,
                                       1'b0,
                                       roulette_on ? P_GOLD : P_CYAN);
                    else if (lx >= 9'd284 && roulette_skill_on)
                        select_digits3(roulette_bcd, 9'd288, 8'd71,
                                       roulette_timer <= 8'd3
                                           ? P_RED : P_CREAM);
                end else if (ly >= 8'd80 && ly < 8'd88) begin
                    if (lx < 9'd168 && ly >= 8'd81)
                        select_message(skill_state_message, 9'd8, 8'd81,
                                       1'b0,
                                       skill_cooldown == 0 ? P_GOLD :
                                       skill_timer != 0 ? P_CYAN : P_CREAM);
                    else if (lx >= 9'd168 && lx < 9'd216)
                        select_message(7'd67, 9'd172, 8'd80, 1'b0,
                                       combo_flash != 0
                                           ? (combo_bonus != 0
                                               ? P_GOLD : P_RED)
                                           : combo_count != 0
                                               ? P_CYAN : P_CREAM);
                    else if (lx < 9'd244)
                        select_digits3(combo_bcd, 9'd216, 8'd80, P_CREAM);
                    else if (combo_bonus != `CF_BONUS_NONE)
                        select_message(7'd67 + {5'd0,combo_bonus},
                                       9'd244, 8'd80, 1'b0, P_GOLD);
                end else if (ly >= 8'd89 && ly < 8'd96 && lx >= 9'd168)
                    select_message(7'd71, 9'd172, 8'd89, 1'b0, P_GOLD);

                if (effect_timer != 0) begin
                    if (ly >= 8'd63 && ly <= 8'd65 && lx >= 9'd184 &&
                        lx < 9'd184 + {2'b0,effect_timer[9:3]})
                        scene_color = effect_kind < `CF_EFFECT_FLOOD ? P_CYAN : P_RED;
                end

                // A small edge marker makes the proposal's 邊線長傳 wrap
                // readable even when the teleport happens between frames.
                if (effect_timer != 0 && effect_kind == `CF_EFFECT_THROW_IN &&
                    ly >= 8'd150 && ly <= 8'd182 &&
                    (lx < 9'd7 || lx > 9'd312))
                    scene_color = (ly[1:0] + frame_id[1:0]) != 2'd0
                        ? P_CYAN : P_GOLD;
            end

            `CF_STATE_QUIZ,
            `CF_STATE_KICK: begin
                if (lx >= 9'd12 && lx <= 9'd148 && ly >= 8'd86 && ly <= 8'd132)
                    scene_color = P_INK;
                if (lx >= 9'd172 && lx <= 9'd307 && ly >= 8'd86 && ly <= 8'd132)
                    scene_color = P_INK;
                if (((lx == 9'd12 || lx == 9'd148) && ly >= 8'd86 && ly <= 8'd132) ||
                    ((ly == 8'd86 || ly == 8'd132) && lx >= 9'd12 && lx <= 9'd148))
                    scene_color = !quiz_choice ? P_GOLD : P_STAND1;
                if (((lx == 9'd172 || lx == 9'd307) && ly >= 8'd86 && ly <= 8'd132) ||
                    ((ly == 8'd86 || ly == 8'd132) && lx >= 9'd172 && lx <= 9'd307))
                    scene_color = quiz_choice ? P_GOLD : P_STAND1;

                if (ly >= 8'd8 && ly < 8'd22)
                    select_message(6'd15, 9'd64, 8'd8, 1'b1, P_GOLD);
                else if (ly >= 8'd48 && ly < 8'd55)
                    select_message(quiz_definition_message, 9'd96, 8'd48,
                                   1'b0, P_CREAM);
                else if (ly >= 8'd102 && ly < 8'd109) begin
                    if (lx < 9'd180)
                        select_message(quiz_left_message, 9'd20, 8'd102,
                                       1'b0,
                                       !quiz_choice ? P_GOLD : P_CREAM);
                    else
                        select_message(quiz_right_message, 9'd180, 8'd102,
                                       1'b0,
                                       quiz_choice ? P_GOLD : P_CREAM);
                end else if (ly >= 8'd139 && ly < 8'd146) begin
                    if (lx < 9'd212)
                        select_message(6'd45, 9'd28, 8'd139, 1'b0, P_CYAN);
                    else
                        select_message(6'd46, 9'd212, 8'd139, 1'b0, P_CYAN);
                end else if (ly >= 8'd220 && ly < 8'd227)
                    select_message(6'd29, 9'd108, 8'd220, 1'b0, P_CREAM);

                select_pet(selected_player, state == `CF_STATE_KICK,
                           !quiz_choice, 9'd144, 8'd164);
                if (state == `CF_STATE_QUIZ) begin
                    ball_x = quiz_choice ? 9'd164 : 9'd140;
                    ball_y = 8'd188;
                end
                if (lx >= ball_x && lx < ball_x + 9'd8 &&
                    ly >= ball_y && ly < ball_y + 8'd8) begin
                    ball_dx_wide = lx-ball_x;
                    ball_dy_wide = ly-ball_y;
                    ball_color = ball_pixel(ball_dy_wide[2:0],
                                            ball_dx_wide[2:0]);
                    if (ball_color != 0)
                        scene_color = ball_color;
                end
            end

            `CF_STATE_EFFECT: begin
                if (lx >= 9'd40 && lx <= 9'd279 && ly >= 8'd42 && ly <= 8'd130)
                    scene_color = P_INK;
                if (((lx == 9'd40 || lx == 9'd279) && ly >= 8'd42 && ly <= 8'd130) ||
                    ((ly == 8'd42 || ly == 8'd130) && lx >= 9'd40 && lx <= 9'd279))
                    scene_color = last_answer_correct ? P_CYAN : P_RED;
                if (ly >= 8'd54 && ly < 8'd68)
                    select_message(last_answer_correct ? 6'd30 : 6'd31,
                                   last_answer_correct ? 9'd104 : 9'd120,
                                   8'd54, 1'b1,
                                   last_answer_correct ? P_CYAN : P_RED);
                else if (ly >= 8'd98 && ly < 8'd112)
                    select_message(effect_message, 9'd40, 8'd98,
                                   1'b1, P_GOLD);

                case (effect_kind)
                    `CF_EFFECT_THROW_IN: begin
                        if (lx < 9'd160)
                            select_pet(selected_player, 1'b0, 1'b0,
                                       9'd16, 8'd174);
                        else
                            select_pet(selected_player, 1'b0, 1'b0,
                                       9'd272, 8'd174);
                        if (ly >= 8'd184 && ly <= 8'd194 &&
                            (lx < 9'd64 || lx > 9'd255) && lx[2:0] < 3)
                            scene_color = P_CYAN;
                    end
                    `CF_EFFECT_VAR_SLOW: begin
                        center_dx = lx >= 9'd160 ? lx-9'd160 : 9'd160-lx;
                        center_dy = ly >= 8'd184 ? ly-8'd184 : 8'd184-ly;
                        if (center_dx + center_dy >= 9'd28 &&
                            center_dx + center_dy <= 9'd31)
                            scene_color = P_CYAN;
                        if ((lx == 9'd160 && ly >= 8'd158 && ly <= 8'd184) ||
                            (ly == 8'd184 && lx >= 9'd160 && lx <= 9'd180))
                            scene_color = P_GOLD;
                    end
                    `CF_EFFECT_GOAL_FRAME: begin
                        if ((ly >= 8'd154 && ly <= 8'd158 && lx >= 9'd88 && lx <= 9'd232) ||
                            (lx >= 9'd88 && lx <= 9'd92 && ly >= 8'd154 && ly <= 8'd220) ||
                            (lx >= 9'd228 && lx <= 9'd232 && ly >= 8'd154 && ly <= 8'd220))
                            scene_color = P_CREAM;
                        if (ly > 8'd158 && ly < 8'd220 && lx >= 9'd92 && lx <= 9'd228 &&
                            (lx[3:0] + ly[3:0]) == 4'd0)
                            scene_color = P_LINE;
                    end
                    `CF_EFFECT_VAR_REVERSAL: begin
                        if (ly >= 8'd154 && ly <= 8'd218 &&
                            ((lx + ly >= 9'd300 && lx + ly <= 9'd306) ||
                             (lx >= ly-8'd24 && lx <= ly-8'd18)))
                            scene_color = P_CYAN;
                    end
                    `CF_EFFECT_FLOOD: begin
                        if (ly >= 8'd158)
                            scene_color = (lx[3:0] + frame_id[3:0]) < 4'd3
                                ? P_CYAN : P_WATER;
                    end
                    default: begin
                        if (lx >= 9'd138 && lx <= 9'd181 &&
                            ly >= 8'd150 && ly <= 8'd220)
                            scene_color = P_RED;
                        if ((lx == 9'd138 || lx == 9'd181 ||
                             ly == 8'd150 || ly == 8'd220) &&
                            lx >= 9'd136 && lx <= 9'd183 &&
                            ly >= 8'd148 && ly <= 8'd222)
                            scene_color = P_GOLD;
                    end
                endcase
            end

            default: begin // CF_STATE_OVER
                if (lx >= 9'd40 && lx <= 9'd279 && ly >= 8'd42 && ly <= 8'd184)
                    scene_color = P_INK;
                if (((lx == 9'd40 || lx == 9'd279) && ly >= 8'd42 && ly <= 8'd184) ||
                    ((ly == 8'd42 || ly == 8'd184) && lx >= 9'd40 && lx <= 9'd279))
                    scene_color = easter_complete ? P_CYAN : P_GOLD;
                if (ly >= 8'd8 && ly < 8'd22)
                    select_message(6'd41, 9'd88, 8'd8, 1'b1, P_RED);
                else if (ly >= 8'd58 && ly < 8'd65) begin
                    if (lx < 9'd120)
                        select_message(6'd38, 9'd64, 8'd58, 1'b0, P_GOLD);
                    else
                        select_digits6(score_bcd, 9'd120, 8'd58, P_CREAM);
                end else if (ly >= 8'd82 && ly < 8'd89) begin
                    if (lx < 9'd120)
                        select_message(6'd40, 9'd64, 8'd82, 1'b0, P_GOLD);
                    else
                        select_digits6(high_score_bcd, 9'd120, 8'd82, P_CREAM);
                end else if (ly >= 8'd102 && ly < 8'd109)
                    select_digits6(rank2_score_bcd, 9'd120, 8'd102, P_CYAN);
                else if (ly >= 8'd118 && ly < 8'd125)
                    select_digits6(rank3_score_bcd, 9'd120, 8'd118, P_CYAN);
                else if (ly >= 8'd140 && ly < 8'd147)
                    select_message(easter_complete ? 6'd42 : 6'd43,
                                   9'd96, 8'd140, 1'b0,
                                   easter_complete ? P_CYAN : P_CREAM);
                select_slogan(9'd124, 8'd158,
                              easter_complete ? 6'h3F : letter_mask);
                if (ly >= 8'd204 && ly < 8'd211)
                    select_message(6'd13, 9'd96, 8'd204, 1'b0, P_GOLD);
            end
        endcase

        // The current scene selects at most one sprite descriptor per pixel;
        // all nine possible player placements share this address geometry.
        if (pet_desc_valid && pet_desc_player < 3'd5 &&
            lx >= pet_desc_ox && lx < pet_desc_ox + 9'd32 &&
            ly >= pet_desc_oy && ly < pet_desc_oy + 8'd32) begin
            pet_dx_wide = lx - pet_desc_ox;
            pet_dy_wide = ly - pet_desc_oy;
            pet_hit = 1'b1;
            pet_frame = {pet_desc_player,1'b0} + {3'b0,pet_desc_pose};
            pet_src_x = pet_desc_flip
                ? 5'd31-pet_dx_wide[4:0] : pet_dx_wide[4:0];
            pet_src_y = pet_dy_wide[4:0];
        end

        // Likewise, PLAY and OVER share one six-glyph slogan rasterizer.  The
        // two-pixel gaps are explicitly excluded to preserve the old image.
        if (slogan_desc_valid &&
            lx >= slogan_desc_ox && lx < slogan_desc_ox + 9'd70 &&
            ly >= slogan_desc_oy && ly < slogan_desc_oy + 8'd12) begin
            slogan_dx_wide = lx - slogan_desc_ox;
            slogan_dy_wide = ly - slogan_desc_oy;
            if (slogan_dx_wide < 9'd10) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd0;
                slogan_present = slogan_desc_mask[0];
                slogan_local_x_wide = slogan_dx_wide;
            end else if (slogan_dx_wide >= 9'd12 &&
                         slogan_dx_wide < 9'd22) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd1;
                slogan_present = slogan_desc_mask[1];
                slogan_local_x_wide = slogan_dx_wide - 9'd12;
            end else if (slogan_dx_wide >= 9'd24 &&
                         slogan_dx_wide < 9'd34) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd2;
                slogan_present = slogan_desc_mask[2];
                slogan_local_x_wide = slogan_dx_wide - 9'd24;
            end else if (slogan_dx_wide >= 9'd36 &&
                         slogan_dx_wide < 9'd46) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd3;
                slogan_present = slogan_desc_mask[3];
                slogan_local_x_wide = slogan_dx_wide - 9'd36;
            end else if (slogan_dx_wide >= 9'd48 &&
                         slogan_dx_wide < 9'd58) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd4;
                slogan_present = slogan_desc_mask[4];
                slogan_local_x_wide = slogan_dx_wide - 9'd48;
            end else if (slogan_dx_wide >= 9'd60 &&
                         slogan_dx_wide < 9'd70) begin
                slogan_glyph_valid = 1'b1;
                slogan_glyph = 3'd5;
                slogan_present = slogan_desc_mask[5];
                slogan_local_x_wide = slogan_dx_wide - 9'd60;
            end
            slogan_local_x = slogan_local_x_wide[3:0];
            if (slogan_glyph_valid) begin
                slogan_row_bits = slogan_row(
                    slogan_glyph, slogan_dy_wide[2:0]-3'd2);
                if (slogan_local_x == 4'd0 || slogan_local_x == 4'd9 ||
                    slogan_dy_wide == 8'd1 || slogan_dy_wide == 8'd10)
                    scene_color = slogan_present ? P_GOLD : P_STAND1;
                if (slogan_present && slogan_local_x >= 4'd1 &&
                    slogan_local_x <= 4'd8 && slogan_dy_wide >= 8'd2 &&
                    slogan_dy_wide <= 8'd9 &&
                    slogan_row_bits[3'd7-(slogan_local_x[2:0]-3'd1)])
                    scene_color = P_CREAM;
            end
        end

        // One shared message/digit geometry path replaces the former geometry
        // expansion at every call site.  The scheduler has already narrowed
        // this pixel to at most one row descriptor.
        if (text_desc_valid && lx >= text_desc_ox && ly >= text_desc_oy) begin
            text_rx = lx - text_desc_ox;
            text_ry = ly - text_desc_oy;
            case (text_desc_kind)
                TEXT_MESSAGE: begin
                    if (text_desc_scale1) begin
                        if (text_rx[8:4] < 5'd16 && text_ry < 8'd14 &&
                            text_rx[3:1] < 3'd5) begin
                            text_request = 1'b1;
                            text_mode_font = 1'b0;
                            text_message = text_desc_message;
                            text_index = text_rx[7:4];
                            text_gx = text_rx[3:1];
                            text_gy = text_ry[3:1];
                            text_request_color = text_desc_color;
                        end
                    end else if (text_rx[8:3] < 6'd16 &&
                                 text_ry < 8'd7 &&
                                 text_rx[2:0] < 3'd5) begin
                        text_request = 1'b1;
                        text_mode_font = 1'b0;
                        text_message = text_desc_message;
                        text_index = text_rx[6:3];
                        text_gx = text_rx[2:0];
                        text_gy = text_ry[2:0];
                        text_request_color = text_desc_color;
                    end
                end
                TEXT_DIGITS6: begin
                    if (text_rx[8:3] < 6'd6 && text_ry < 8'd7 &&
                        text_rx[2:0] < 3'd5) begin
                        text_request = 1'b1;
                        text_mode_font = 1'b1;
                        text_gx = text_rx[2:0];
                        text_gy = text_ry[2:0];
                        font_slot = 6'd1 +
                            {2'b0,bcd6_at(text_desc_value,text_rx[5:3])};
                        text_request_color = text_desc_color;
                    end
                end
                default: begin // TEXT_DIGITS3
                    if (text_rx[8:3] < 6'd3 && text_ry < 8'd7 &&
                        text_rx[2:0] < 3'd5) begin
                        text_request = 1'b1;
                        text_mode_font = 1'b1;
                        text_gx = text_rx[2:0];
                        text_gy = text_ry[2:0];
                        font_slot = 6'd1 +
                            {2'b0,bcd3_at(text_desc_value[11:0],text_rx[4:3])};
                        text_request_color = text_desc_color;
                    end
                end
            endcase
        end

        // Collection/hit feedback remains local, avoiding a full-frame flash
        // that would hide the educational screen on slow HDMI captures.
        if (collect_flash != 0 &&
            (lx[4:0] + ly[4:0] + {1'b0,frame_id[3:0]}) == 5'd0)
            scene_color = P_GOLD;
        if (hit_flash != 0 &&
            (lx[3:0] + ly[3:0] + frame_id[3:0]) == 4'd0)
            scene_color = P_RED;

        pet_addr = {pet_frame,10'b0} + {4'b0,pet_src_y,5'b0} +
                   {9'b0,pet_src_x};
    end

    // Stage one (scene/ROM metadata), then stage two (RGB output).
    always @(posedge clk) begin
        if (!resetn) begin
            lx_s0 <= 0;
            ly_s0 <= 0;
            scene_color_d <= P_INK;
            pet_hit_d <= 0;
            text_request_d <= 0;
            text_mode_font_d <= 0;
            text_gx_d <= 0;
            text_color_d <= P_CREAM;
            rgb <= 24'h000000;
        end else begin
            lx_s0 <= source_lx;
            ly_s0 <= source_ly;
            scene_color_d <= scene_color;
            pet_hit_d <= pet_hit;
            text_request_d <= text_request;
            text_mode_font_d <= text_mode_font;
            text_gx_d <= text_gx;
            text_color_d <= text_request_color;

            if (text_on)
                rgb <= scene_palette(text_color_d);
            else if (pet_hit_d && pet_index != 0)
                rgb <= pet_palette(pet_index);
            else
                rgb <= scene_palette(scene_color_d);
        end
    end
endmodule

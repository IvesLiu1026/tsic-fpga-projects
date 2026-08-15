`timescale 1ns/1ps

// SPIDER SURVIVAL production streaming renderer.
//
// The input raster is exact 640x480 timing, while scene evaluation uses the
// upper coordinate bits as a 320x240 logical pixel. Large rain/city surfaces
// stay procedural rather than becoming a framebuffer. Character and object
// art uses synchronous shared-palette 4bpp atlases; index zero is transparent
// and the video metadata carries the matching one-clock delay.
module spider_renderer #(
    parameter integer MAX_OBJ = 4,
    parameter integer USE_INDEXED_SPRITES = 1
) (
    input  wire                     clk,
    input  wire                     resetn,
    input  wire [9:0]               pixel_x,
    input  wire [9:0]               pixel_y,
    input  wire                     active,
    input  wire                     hsync_n_in,
    input  wire                     vsync_n_in,

    input  wire [1:0]               game_state,
    input  wire                     mode_spider,
    input  wire [8:0]               player_x,
    input  wire [7:0]               player_y,
    input  wire [15:0]              score,
    input  wire [6:0]               time_left,
    input  wire [2:0]               health,
    input  wire                     shield_on,
    input  wire [3:0]               hormone,
    input  wire [5:0]               combo,
    input  wire [7:0]               obstacle_count,
    input  wire [1:0]               aim_step,
    input  wire [5:0]               web_charge,
    input  wire                     web_attached,
    input  wire [8:0]               anchor_x,
    input  wire [7:0]               anchor_y,
    input  wire [6:0]               spider_time,
    input  wire [MAX_OBJ-1:0]       obj_valid_bus,
    input  wire [MAX_OBJ*3-1:0]     obj_kind_bus,
    input  wire [MAX_OBJ*9-1:0]     obj_x_bus,
    input  wire [MAX_OBJ*8-1:0]     obj_y_bus,
    input  wire                     hit_pulse,
    input  wire                     pickup_pulse,
    input  wire                     mode_pulse,

    output reg  [23:0]              rgb,
    output reg                      de,
    output reg                      hsync_n,
    output reg                      vsync_n
);
    localparam [1:0] STATE_TITLE  = 2'd0;
    localparam [1:0] STATE_PLAY   = 2'd1;
    localparam [1:0] STATE_RESULT = 2'd2;

    wire [8:0] lx = pixel_x[9:1];
    wire [7:0] ly = pixel_y[8:1];
    wire frame_origin = (pixel_x == 10'd0) && (pixel_y == 10'd0);

    function [23:0] scene_palette;
        input [3:0] index;
        begin
            case (index)
                4'h0: scene_palette = 24'h02040B; // rain-black
                4'h1: scene_palette = 24'h070C19; // ink indigo
                4'h2: scene_palette = 24'h0D1730; // distant building
                4'h3: scene_palette = 24'h182449; // near building
                4'h4: scene_palette = 24'h364469; // steel/window
                4'h5: scene_palette = 24'h7584A8; // rain silver
                4'h6: scene_palette = 24'h111624; // asphalt/roof
                4'h7: scene_palette = 24'h222C43; // wet reflection
                4'h8: scene_palette = 24'hE8FAFF; // web white
                4'h9: scene_palette = 24'h63E6F2; // E.V. cyan
                4'hA: scene_palette = 24'hFFC34D; // warning amber
                4'hB: scene_palette = 24'hFF425F; // hit red
                4'hC: scene_palette = 24'hD9344D; // hero red
                4'hD: scene_palette = 24'h2855A0; // hero blue
                4'hE: scene_palette = 24'hE7B38C; // Peter skin
                default: scene_palette = 24'hFFFFFF;
            endcase
        end
    endfunction

    // Must remain identical to tools/build_sprite_atlases.py::PALETTE.
    // Index zero is transparent and is never selected as an opaque pixel.
    function [23:0] sprite_palette;
        input [3:0] index;
        begin
            case (index)
                4'h1: sprite_palette = 24'h030611;
                4'h2: sprite_palette = 24'h0B1020;
                4'h3: sprite_palette = 24'h1C2340;
                4'h4: sprite_palette = 24'h303A5C;
                4'h5: sprite_palette = 24'h59647B;
                4'h6: sprite_palette = 24'h9AA3B3;
                4'h7: sprite_palette = 24'hF4F6F2;
                4'h8: sprite_palette = 24'h153AA5;
                4'h9: sprite_palette = 24'h2A6DDD;
                4'hA: sprite_palette = 24'h8A1538;
                4'hB: sprite_palette = 24'hE23A45;
                4'hC: sprite_palette = 24'hF3A177;
                4'hD: sprite_palette = 24'hFFD33D;
                4'hE: sprite_palette = 24'h39D9ED;
                4'hF: sprite_palette = 24'h9B44E8;
                default: sprite_palette = 24'h030611;
            endcase
        end
    endfunction

    function [34:0] glyph;
        input [7:0] ch;
        begin
            case (ch)
                "A":glyph={5'b01110,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "B":glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10001,5'b10001,5'b11110};
                "C":glyph={5'b01111,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b01111};
                "D":glyph={5'b11110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b11110};
                "E":glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b11111};
                "F":glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b10000};
                "G":glyph={5'b01111,5'b10000,5'b10000,5'b10111,5'b10001,5'b10001,5'b01111};
                "H":glyph={5'b10001,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "I":glyph={5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b11111};
                "J":glyph={5'b00111,5'b00010,5'b00010,5'b00010,5'b10010,5'b10010,5'b01100};
                "K":glyph={5'b10001,5'b10010,5'b10100,5'b11000,5'b10100,5'b10010,5'b10001};
                "L":glyph={5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b11111};
                "M":glyph={5'b10001,5'b11011,5'b10101,5'b10101,5'b10001,5'b10001,5'b10001};
                "N":glyph={5'b10001,5'b11001,5'b10101,5'b10011,5'b10001,5'b10001,5'b10001};
                "O":glyph={5'b01110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "P":glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10000,5'b10000,5'b10000};
                "Q":glyph={5'b01110,5'b10001,5'b10001,5'b10001,5'b10101,5'b10010,5'b01101};
                "R":glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10100,5'b10010,5'b10001};
                "S":glyph={5'b01111,5'b10000,5'b10000,5'b01110,5'b00001,5'b00001,5'b11110};
                "T":glyph={5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100};
                "U":glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "V":glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01010,5'b00100};
                "W":glyph={5'b10001,5'b10001,5'b10001,5'b10101,5'b10101,5'b10101,5'b01010};
                "X":glyph={5'b10001,5'b10001,5'b01010,5'b00100,5'b01010,5'b10001,5'b10001};
                "Y":glyph={5'b10001,5'b10001,5'b01010,5'b00100,5'b00100,5'b00100,5'b00100};
                "Z":glyph={5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b10000,5'b11111};
                "0":glyph={5'b01110,5'b10001,5'b10011,5'b10101,5'b11001,5'b10001,5'b01110};
                "1":glyph={5'b00100,5'b01100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "2":glyph={5'b01110,5'b10001,5'b00001,5'b00010,5'b00100,5'b01000,5'b11111};
                "3":glyph={5'b11110,5'b00001,5'b00001,5'b01110,5'b00001,5'b00001,5'b11110};
                "4":glyph={5'b00010,5'b00110,5'b01010,5'b10010,5'b11111,5'b00010,5'b00010};
                "5":glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b00001,5'b00001,5'b11110};
                "6":glyph={5'b01110,5'b10000,5'b10000,5'b11110,5'b10001,5'b10001,5'b01110};
                "7":glyph={5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b01000,5'b01000};
                "8":glyph={5'b01110,5'b10001,5'b10001,5'b01110,5'b10001,5'b10001,5'b01110};
                "9":glyph={5'b01110,5'b10001,5'b10001,5'b01111,5'b00001,5'b00001,5'b01110};
                ":":glyph={5'b00000,5'b00100,5'b00100,5'b00000,5'b00100,5'b00100,5'b00000};
                "/":glyph={5'b00001,5'b00010,5'b00010,5'b00100,5'b01000,5'b01000,5'b10000};
                "-":glyph={5'b00000,5'b00000,5'b00000,5'b11111,5'b00000,5'b00000,5'b00000};
                default:glyph=35'd0;
            endcase
        end
    endfunction

    function font_pixel;
        input [7:0] ch;
        input [2:0] gx;
        input [2:0] gy;
        reg [34:0] shape;
        reg [4:0] row;
        begin
            shape = glyph(ch);
            case (gy)
                3'd0: row = shape[34:30];
                3'd1: row = shape[29:25];
                3'd2: row = shape[24:20];
                3'd3: row = shape[19:15];
                3'd4: row = shape[14:10];
                3'd5: row = shape[9:5];
                3'd6: row = shape[4:0];
                default: row = 5'd0;
            endcase
            case (gx)
                3'd0: font_pixel = row[4];
                3'd1: font_pixel = row[3];
                3'd2: font_pixel = row[2];
                3'd3: font_pixel = row[1];
                3'd4: font_pixel = row[0];
                default: font_pixel = 1'b0;
            endcase
        end
    endfunction

    function [7:0] message_char;
        input [4:0] message;
        input [5:0] index;
        begin
            message_char = " ";
            case (message)
                0: case(index) // SPIDER SURVIVAL
                    0:message_char="S";1:message_char="P";2:message_char="I";3:message_char="D";
                    4:message_char="E";5:message_char="R";7:message_char="S";8:message_char="U";
                    9:message_char="R";10:message_char="V";11:message_char="I";12:message_char="V";
                    13:message_char="A";14:message_char="L";default:message_char=" ";endcase
                1: case(index) // PETER TO SPIDER
                    0:message_char="P";1:message_char="E";2:message_char="T";3:message_char="E";
                    4:message_char="R";6:message_char="T";7:message_char="O";9:message_char="S";
                    10:message_char="P";11:message_char="I";12:message_char="D";13:message_char="E";
                    14:message_char="R";default:message_char=" ";endcase
                2: case(index) // A    ACTION    D
                    0:message_char="A";5:message_char="A";6:message_char="C";7:message_char="T";
                    8:message_char="I";9:message_char="O";10:message_char="N";15:message_char="D";
                    default:message_char=" ";endcase
                3: case(index) // PRESS ACTION
                    0:message_char="P";1:message_char="R";2:message_char="E";3:message_char="S";
                    4:message_char="S";6:message_char="A";7:message_char="C";8:message_char="T";
                    9:message_char="I";10:message_char="O";11:message_char="N";default:message_char=" ";endcase
                4: case(index) // PETER STREET
                    0:message_char="P";1:message_char="E";2:message_char="T";3:message_char="E";
                    4:message_char="R";6:message_char="S";7:message_char="T";8:message_char="R";
                    9:message_char="E";10:message_char="E";11:message_char="T";default:message_char=" ";endcase
                5: case(index) // SPIDER SWING
                    0:message_char="S";1:message_char="P";2:message_char="I";3:message_char="D";
                    4:message_char="E";5:message_char="R";7:message_char="S";8:message_char="W";
                    9:message_char="I";10:message_char="N";11:message_char="G";default:message_char=" ";endcase
                6: case(index) // RUN OVER
                    0:message_char="R";1:message_char="U";2:message_char="N";4:message_char="O";
                    5:message_char="V";6:message_char="E";7:message_char="R";default:message_char=" ";endcase
                7: case(index) // FINAL SCORE
                    0:message_char="F";1:message_char="I";2:message_char="N";3:message_char="A";
                    4:message_char="L";6:message_char="S";7:message_char="C";8:message_char="O";
                    9:message_char="R";10:message_char="E";default:message_char=" ";endcase
                8: case(index) // OBSTACLES
                    0:message_char="O";1:message_char="B";2:message_char="S";3:message_char="T";
                    4:message_char="A";5:message_char="C";6:message_char="L";7:message_char="E";
                    8:message_char="S";default:message_char=" ";endcase
                9: case(index) // ACTION RETRY
                    0:message_char="A";1:message_char="C";2:message_char="T";3:message_char="I";
                    4:message_char="O";5:message_char="N";7:message_char="R";8:message_char="E";
                    9:message_char="T";10:message_char="R";11:message_char="Y";default:message_char=" ";endcase
                10: case(index) 0:message_char="E";1:message_char="V";default:message_char=" ";endcase
                11: case(index) // L AIM R
                    0:message_char="L";2:message_char="A";3:message_char="I";
                    4:message_char="M";6:message_char="R";default:message_char=" ";endcase
                12: case(index) 0:message_char="S";default:message_char=" ";endcase
                13: case(index) 0:message_char="C";default:message_char=" ";endcase
                14: case(index) 0:message_char="T";default:message_char=" ";endcase
                15: case(index) 0:message_char="O";default:message_char=" ";endcase
                default: message_char = " ";
            endcase
        end
    endfunction

    // Character cells are 8x8 or 16x16.  Power-of-two cell dimensions keep
    // the active pixel path free of division/modulo hardware.
    function message_pixel;
        input [4:0] message;
        input [5:0] length;
        input [8:0] px;
        input [7:0] py;
        input [8:0] sx;
        input [7:0] sy;
        input       scale2;
        integer rx, ry, ci;
        reg [2:0] gx, gy;
        reg [7:0] ch;
        begin
            message_pixel = 1'b0;
            if ((px >= sx) && (py >= sy)) begin
                rx = px - sx;
                ry = py - sy;
                if (scale2) begin
                    ci = rx >> 4;
                    gx = (rx & 15) >> 1;
                    gy = (ry & 15) >> 1;
                    if ((ci < length) && (ry < 16)) begin
                        ch = message_char(message, ci[5:0]);
                        message_pixel = font_pixel(ch, gx, gy);
                    end
                end else begin
                    ci = rx >> 3;
                    gx = rx & 7;
                    gy = ry & 7;
                    if ((ci < length) && (ry < 8)) begin
                        ch = message_char(message, ci[5:0]);
                        message_pixel = font_pixel(ch, gx, gy);
                    end
                end
            end
        end
    endfunction

    function [3:0] bcd_digit;
        input [19:0] digits;
        input [2:0] index;
        begin
            case (index)
                0: bcd_digit = digits[19:16];
                1: bcd_digit = digits[15:12];
                2: bcd_digit = digits[11:8];
                3: bcd_digit = digits[7:4];
                default: bcd_digit = digits[3:0];
            endcase
        end
    endfunction

    function number_pixel;
        input [19:0] digits;
        input [2:0] first_digit;
        input [2:0] count;
        input [8:0] px;
        input [7:0] py;
        input [8:0] sx;
        input [7:0] sy;
        integer rx, ry, ci;
        reg [2:0] gx, gy;
        reg [3:0] digit;
        begin
            number_pixel = 1'b0;
            if ((px >= sx) && (py >= sy)) begin
                rx = px - sx;
                ry = py - sy;
                ci = rx >> 3;
                gx = rx & 7;
                gy = ry & 7;
                if ((ci < count) && (ry < 8)) begin
                    digit = bcd_digit(digits, first_digit + ci);
                    number_pixel = font_pixel("0" + digit, gx, gy);
                end
            end
        end
    endfunction

    wire [19:0] score_bcd;
    wire [19:0] time_bcd;
    wire [19:0] combo_bcd;
    wire [19:0] obstacle_bcd;
    reg [5:0] rain_phase;
    spider_bcd4 u_display_bcd(
        .clk(clk),.resetn(resetn),.start(frame_origin),
        .score_value(score),.time_value({9'd0,time_left}),
        .combo_value({10'd0,combo}),.obstacle_value({8'd0,obstacle_count}),
        .score_digits(score_bcd),.time_digits(time_bcd),
        .combo_digits(combo_bcd),.obstacle_digits(obstacle_bcd)
    );

    // One shared glyph decoder serves every fixed label and dynamic number.
    // Selecting the active text region first avoids synthesizing a complete
    // alphabet/digit decoder for every message_pixel call.
    reg       text_region;
    reg       text_dynamic;
    reg [4:0] text_message;
    reg [5:0] text_index;
    reg [2:0] text_digit_index;
    reg [19:0] text_digits;
    reg [2:0] text_gx;
    reg [2:0] text_gy;
    reg [7:0] text_ch;
    reg [3:0] text_color;
    reg [8:0] text_rx;
    reg [7:0] text_ry;
    always @* begin
        text_region = 1'b0;
        text_dynamic = 1'b0;
        text_message = 5'd0;
        text_index = 6'd0;
        text_digit_index = 3'd0;
        text_digits = 20'd0;
        text_gx = 3'd0;
        text_gy = 3'd0;
        text_ch = " ";
        text_color = 4'hF;
        text_rx = 9'd0;
        text_ry = 8'd0;

        if (game_state == STATE_TITLE) begin
            if (lx >= 40 && lx < 280 && ly >= 38 && ly < 54) begin
                text_rx = lx - 40; text_ry = ly - 38;
                text_region = 1'b1; text_message = 0;
                text_index = text_rx >> 4;
                text_gx = text_rx[3:1]; text_gy = text_ry[3:1];
                text_color = 4'hF;
            end else if (lx >= 100 && lx < 220 && ly >= 69 && ly < 77) begin
                text_rx = lx - 100; text_ry = ly - 69;
                text_region = 1'b1; text_message = 1;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'h9;
            end else if (lx >= 96 && lx < 224 && ly >= 207 && ly < 215) begin
                text_rx = lx - 96; text_ry = ly - 207;
                text_region = 1'b1; text_message = 2;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'h5;
            end else if (lx >= 112 && lx < 208 && ly >= 221 && ly < 229) begin
                text_rx = lx - 112; text_ry = ly - 221;
                text_region = 1'b1; text_message = 3;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = rain_phase[4] ? 4'h8 : 4'h9;
            end
        end else if (game_state == STATE_RESULT) begin
            if (lx >= 96 && lx < 224 && ly >= 55 && ly < 71) begin
                text_rx = lx - 96; text_ry = ly - 55;
                text_region = 1'b1; text_message = 6;
                text_index = text_rx >> 4;
                text_gx = text_rx[3:1]; text_gy = text_ry[3:1];
                text_color = 4'hF;
            end else if (lx >= 76 && lx < 164 && ly >= 95 && ly < 103) begin
                text_rx = lx - 76; text_ry = ly - 95;
                text_region = 1'b1; text_message = 7;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'h5;
            end else if (lx >= 180 && lx < 220 && ly >= 95 && ly < 103) begin
                text_rx = lx - 180; text_ry = ly - 95;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = score_bcd; text_digit_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'h8;
            end else if (lx >= 76 && lx < 148 && ly >= 119 && ly < 127) begin
                text_rx = lx - 76; text_ry = ly - 119;
                text_region = 1'b1; text_message = 8;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'h5;
            end else if (lx >= 180 && lx < 204 && ly >= 119 && ly < 127) begin
                text_rx = lx - 180; text_ry = ly - 119;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = obstacle_bcd;
                text_digit_index = 3'd2 + (text_rx >> 3);
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = 4'hA;
            end else if (lx >= 112 && lx < 208 && ly >= 166 && ly < 174) begin
                text_rx = lx - 112; text_ry = ly - 166;
                text_region = 1'b1; text_message = 9;
                text_index = text_rx >> 3;
                text_gx = text_rx[2:0]; text_gy = text_ry[2:0];
                text_color = rain_phase[4] ? 4'h8 : 4'h9;
            end
        end else begin
            if (lx >= 4 && lx < 20 && ly >= 5 && ly < 13) begin
                text_rx = lx - 4; text_ry = ly - 5;
                text_region = 1'b1; text_message = 10;
                text_index = text_rx >> 3; text_color = 4'h9;
            end else if (lx >= 24 && lx < 32 && ly >= 5 && ly < 13) begin
                text_rx = lx - 24; text_ry = ly - 5;
                text_region = 1'b1; text_message = 12;
                text_index = text_rx >> 3; text_color = 4'h5;
            end else if (lx >= 34 && lx < 74 && ly >= 5 && ly < 13) begin
                text_rx = lx - 34; text_ry = ly - 5;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = score_bcd; text_digit_index = text_rx >> 3;
                text_color = 4'h8;
            end else if (lx >= 78 && lx < 86 && ly >= 5 && ly < 13) begin
                text_rx = lx - 78; text_ry = ly - 5;
                text_region = 1'b1; text_message = 13;
                text_index = text_rx >> 3; text_color = 4'h5;
            end else if (lx >= 88 && lx < 104 && ly >= 5 && ly < 13) begin
                text_rx = lx - 88; text_ry = ly - 5;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = combo_bcd; text_digit_index = 3'd3 + (text_rx >> 3);
                text_color = 4'hA;
            end else if (lx >= 108 && lx < 116 && ly >= 5 && ly < 13) begin
                text_rx = lx - 108; text_ry = ly - 5;
                text_region = 1'b1; text_message = 14;
                text_index = text_rx >> 3; text_color = 4'h5;
            end else if (lx >= 118 && lx < 134 && ly >= 5 && ly < 13) begin
                text_rx = lx - 118; text_ry = ly - 5;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = time_bcd; text_digit_index = 3'd3 + (text_rx >> 3);
                text_color = 4'h8;
            end else if (lx >= 138 && lx < 146 && ly >= 5 && ly < 13) begin
                text_rx = lx - 138; text_ry = ly - 5;
                text_region = 1'b1; text_message = 15;
                text_index = text_rx >> 3; text_color = 4'h5;
            end else if (lx >= 148 && lx < 172 && ly >= 5 && ly < 13) begin
                text_rx = lx - 148; text_ry = ly - 5;
                text_region = 1'b1; text_dynamic = 1'b1;
                text_digits = obstacle_bcd;
                text_digit_index = 3'd2 + (text_rx >> 3);
                text_color = 4'hA;
            end else if (mode_spider && lx >= 6 && lx < 102 &&
                         ly >= 22 && ly < 30) begin
                text_rx = lx - 6; text_ry = ly - 22;
                text_region = 1'b1; text_message = 5;
                text_index = text_rx >> 3; text_color = 4'h8;
            end else if (!mode_spider && lx >= 6 && lx < 102 &&
                         ly >= 22 && ly < 30) begin
                text_rx = lx - 6; text_ry = ly - 22;
                text_region = 1'b1; text_message = 4;
                text_index = text_rx >> 3; text_color = 4'h9;
            end else if (mode_spider && lx >= 210 && lx < 266 &&
                         ly >= 22 && ly < 30) begin
                text_rx = lx - 210; text_ry = ly - 22;
                text_region = 1'b1; text_message = 11;
                text_index = text_rx >> 3; text_color = 4'h5;
            end

            text_gx = text_rx[2:0];
            text_gy = text_ry[2:0];
        end

        if (text_region) begin
            if (text_dynamic)
                text_ch = "0" + bcd_digit(text_digits,text_digit_index);
            else
                text_ch = message_char(text_message,text_index);
        end
    end

    reg [2:0] hit_fx;
    reg [2:0] pickup_fx;
    reg [3:0] mode_fx;
    always @(posedge clk) begin
        if (!resetn) begin
            rain_phase <= 0;
            hit_fx <= 0;
            pickup_fx <= 0;
            mode_fx <= 0;
        end else begin
            if (hit_pulse) hit_fx <= 3'd6;
            else if (frame_origin && hit_fx != 0) hit_fx <= hit_fx - 1'b1;
            if (pickup_pulse) pickup_fx <= 3'd4;
            else if (frame_origin && pickup_fx != 0) pickup_fx <= pickup_fx - 1'b1;
            if (mode_pulse) mode_fx <= 4'd12;
            else if (frame_origin && mode_fx != 0) mode_fx <= mode_fx - 1'b1;
            if (frame_origin) rain_phase <= rain_phase + 1'b1;
        end
    end

    reg [3:0] color_index;
    reg [3:0] base_color_index;
    reg       cable_hit;
    reg [3:0] cable_color;
    reg       effect_hit;
    reg [3:0] effect_color;
    reg       hud_hit;
    reg [3:0] hud_color;
    reg [8:0] roof_y;
    reg [8:0] moon_dx;
    reg [7:0] moon_dy;
    reg [8:0] px_local;
    reg [7:0] py_local;
    reg player_shape;
    reg [3:0] player_color;
    reg [8:0] ox;
    reg [7:0] oy;
    reg [2:0] okind;
    reg [8:0] odx;
    reg [7:0] ody;
    reg [7:0] line_dy;
    reg [8:0] ray_x;
    reg ray_hit;
    reg [8:0] anchor_dx;
    reg [7:0] anchor_dy;
    reg [8:0] line_offset;
    reg       line_right;
    reg [8:0] hero_cx;
    reg [7:0] hero_cy;
    reg       sprite_character_hit;
    reg [2:0] sprite_character_frame;
    reg [4:0] sprite_character_local_x;
    reg [5:0] sprite_character_local_y;
    reg [12:0] sprite_character_addr;
    reg       sprite_object_hit;
    reg [2:0] sprite_object_frame;
    reg [4:0] sprite_object_local_x;
    reg [4:0] sprite_object_local_y;
    reg [12:0] sprite_object_addr;
    integer i;

    wire [3:0] character_sprite_pixel;
    wire [3:0] object_sprite_pixel;
    spider_sprite_rom u_sprite_rom (
        .clk(clk),
        .character_addr(sprite_character_addr),
        .object_addr(sprite_object_addr),
        .character_pixel(character_sprite_pixel),
        .object_pixel(object_sprite_pixel)
    );

    always @* begin
        base_color_index = 4'h0;
        cable_hit = 1'b0;
        cable_color = 4'h8;
        effect_hit = 1'b0;
        effect_color = 4'h8;
        roof_y = 9'd150;
        moon_dx = 0;
        moon_dy = 0;
        px_local = 0;
        py_local = 0;
        player_shape = 1'b0;
        player_color = 4'hF;
        ox = 0;
        oy = 0;
        okind = 0;
        odx = 0;
        ody = 0;
        line_dy = 0;
        ray_x = 0;
        ray_hit = 1'b0;
        anchor_dx = 0;
        anchor_dy = 0;
        line_offset = 0;
        line_right = 1'b0;
        hero_cx = player_x + 9'd12;
        hero_cy = player_y + 8'd16;
        sprite_character_hit = 1'b0;
        sprite_character_frame = 3'd0;
        sprite_character_local_x = 5'd0;
        sprite_character_local_y = 6'd0;
        sprite_character_addr = 13'd0;
        sprite_object_hit = 1'b0;
        sprite_object_frame = 3'd0;
        sprite_object_local_x = 5'd0;
        sprite_object_local_y = 5'd0;
        sprite_object_addr = 13'd0;

        if (game_state == STATE_TITLE) begin
            // Full-canvas rainy poster: one skyline, one white web, one hero.
            base_color_index = (ly < 8'd168) ? 4'h1 : 4'h6;
            if (ly >= (8'd92 + {lx[7:5],3'b000}) && ly < 8'd184)
                base_color_index = lx[5] ? 4'h2 : 4'h3;
            if ((ly > 8'd108) && (ly < 8'd176) &&
                (lx[3:1] == 3'b010) && (ly[4:2] == 3'b011))
                base_color_index = 4'hA;
            if ((((lx + rain_phase + ly + (ly << 1)) & 9'd31) < 2) && ly[2:0] < 4)
                base_color_index = 4'h5;
            // Web diagonal and central crouched silhouette.
            if ((ly > 8'd20) && (ly < 8'd158) &&
                (lx >= (9'd252 - ((ly - 8'd20) >> 1))) &&
                (lx <= (9'd254 - ((ly - 8'd20) >> 1))))
                base_color_index = 4'h8;
            if ((lx >= 9'd146) && (lx < 9'd174) && (ly >= 8'd137) && (ly < 8'd190)) begin
                if (ly < 8'd150) base_color_index = 4'hC;
                else if ((lx < 9'd153) || (lx > 9'd166)) base_color_index = 4'hD;
                else base_color_index = 4'hC;
            end
        end else if (game_state == STATE_RESULT) begin
            base_color_index = (ly < 8'd188) ? 4'h1 : 4'h6;
            if (ly >= (8'd100 + {lx[7:5],3'b000}) && ly < 8'd190)
                base_color_index = lx[5] ? 4'h2 : 4'h3;
            if ((((lx + rain_phase + ly + (ly << 1)) & 9'd31) < 2) && ly[2:0] < 4)
                base_color_index = 4'h5;
            if ((lx >= 9'd52) && (lx <= 9'd267) && (ly >= 8'd41) && (ly <= 8'd193)) begin
                if ((lx == 9'd52) || (lx == 9'd267) || (ly == 8'd41) || (ly == 8'd193))
                    base_color_index = 4'h9;
                else if ((lx < 9'd55) || (lx > 9'd264))
                    base_color_index = 4'h2;
            end
        end else begin
            // Peter keeps the eye low on wet asphalt.  Spider mode opens the
            // composition upward and replaces the street with one roof edge.
            if (!mode_spider) begin
                base_color_index = (ly < 8'd174) ? 4'h1 : 4'h6;
                if (lx < 45) roof_y = 9'd88;
                else if (lx < 92) roof_y = 9'd112;
                else if (lx < 145) roof_y = 9'd74;
                else if (lx < 205) roof_y = 9'd103;
                else if (lx < 264) roof_y = 9'd82;
                else roof_y = 9'd118;
                if ((ly >= roof_y[7:0]) && (ly < 8'd174))
                    base_color_index = lx[5] ? 4'h2 : 4'h3;
                if ((ly > roof_y + 12) && (ly < 8'd164) &&
                    (lx[4:2] == 3'b010) && (ly[4:2] == 3'b011))
                    base_color_index = (lx[6] ^ ly[5]) ? 4'hA : 4'h4;
                if ((ly >= 8'd174) && (ly < 8'd181)) base_color_index = 4'h7;
                if ((ly >= 8'd208) && (lx[5:2] == 4'b0011)) base_color_index = 4'h4;
                if ((ly >= 8'd184) && (ly < 8'd190) && (lx[6:3] == 4'b1001)) base_color_index = 4'hA;
            end else begin
                base_color_index = (ly < 8'd194) ? 4'h1 : 4'h6;
                if (lx < 64) roof_y = 9'd132;
                else if (lx < 119) roof_y = 9'd154;
                else if (lx < 182) roof_y = 9'd116;
                else if (lx < 251) roof_y = 9'd145;
                else roof_y = 9'd125;
                if ((ly >= roof_y[7:0]) && (ly < 8'd194))
                    base_color_index = lx[5] ? 4'h2 : 4'h3;
                if ((ly > roof_y + 10) && (ly < 8'd187) &&
                    (lx[4:2] == 3'b101) && (ly[4:2] == 3'b010))
                    base_color_index = 4'h4;
                if (lx > 9'd252) moon_dx = lx - 9'd252; else moon_dx = 9'd252 - lx;
                if (ly > 8'd50) moon_dy = ly - 8'd50; else moon_dy = 8'd50 - ly;
                if ((moon_dx + moon_dy) < 22) base_color_index = 4'h5;
                if ((moon_dx + moon_dy) < 18) base_color_index = 4'h8;
                if ((ly >= 8'd194) && (ly < 8'd200)) base_color_index = 4'h7;
            end

            // Rain is restrained to short silver strokes so white web events
            // remain the dominant moving line.
            if ((((lx + rain_phase + ly + (ly << 1)) & 9'd31) < 2) &&
                ((ly + rain_phase) & 7) < 4 && ly > 20)
                base_color_index = 4'h5;

            // The visible cable always uses the state-owned anchor. A folded
            // set of shift-only slopes approximates the segment from anchor
            // to hero; this keeps the line attached during the pendulum while
            // avoiding runtime multiply/divide or a framebuffer.
            if (mode_spider && hero_cy > anchor_y &&
                ly >= anchor_y && ly <= hero_cy) begin
                anchor_dy = hero_cy - anchor_y;
                line_dy = ly - anchor_y;
                if (hero_cx >= anchor_x) begin
                    anchor_dx = hero_cx - anchor_x;
                    line_right = 1'b1;
                end else begin
                    anchor_dx = anchor_x - hero_cx;
                    line_right = 1'b0;
                end
                if (anchor_dx < (anchor_dy >> 3))
                    line_offset = 0;
                else if (anchor_dx < (anchor_dy >> 1))
                    line_offset = line_dy >> 2;
                else if (anchor_dx < anchor_dy)
                    line_offset = line_dy >> 1;
                else
                    line_offset = line_dy;
                ray_x = line_right ? anchor_x + line_offset
                                   : anchor_x - line_offset;
                ray_hit = (lx >= ray_x) && (lx <= ray_x + 1'b1) &&
                          (web_attached || (((line_dy + web_charge) & 7) < 3));
                if (ray_hit) begin
                    cable_hit = 1'b1;
                    cable_color = web_attached ? 4'h8 : 4'h9;
                end
            end
            if (mode_spider && web_attached &&
                (lx >= anchor_x - 3) && (lx <= anchor_x + 3) &&
                (ly >= anchor_y - 3) && (ly <= anchor_y + 3) &&
                ((lx == anchor_x) || (ly == anchor_y))) begin
                cable_hit = 1'b1;
                cable_color = 4'hF;
            end
            // The quantized shift-only ray can stop a few pixels from the
            // sprite at shallow slopes.  This endpoint makes attachment
            // visually continuous without adding a multiplier/divider.
            if (mode_spider && web_attached &&
                lx >= hero_cx - 2 && lx <= hero_cx + 2 &&
                ly >= hero_cy - 3 && ly <= hero_cy) begin
                cable_hit = 1'b1;
                cable_color = 4'h8;
            end

            // Every object and its gameplay hitbox use the same complete 24x24
            // atlas cell: no invisible collision tails or cropped pickups.
            for (i = 0; i < MAX_OBJ; i = i + 1) begin
                ox = obj_x_bus[i*9 +: 9];
                oy = obj_y_bus[i*8 +: 8];
                okind = obj_kind_bus[i*3 +: 3];
                if (obj_valid_bus[i] && lx >= ox && lx < ox + 9'd24 &&
                    ly >= oy && ly < oy + 8'd24) begin
                    odx = lx - ox;
                    ody = ly - oy;
                    sprite_object_hit = 1'b1;
                    sprite_object_frame = okind;
                    sprite_object_local_x = odx[4:0];
                    sprite_object_local_y = ody[4:0];
                    // frame*576 + row*24 + column, using shift/add.
                    sprite_object_addr =
                        ({10'd0,okind} << 9) + ({10'd0,okind} << 6) +
                        ({8'd0,ody[4:0]} << 4) + ({8'd0,ody[4:0]} << 3) +
                        {8'd0,odx[4:0]};
                end
            end

            // Procedural Peter/Spider silhouette.  This stays readable before
            // the generated shared-palette character atlas is integrated.
            if (lx >= player_x && lx < player_x + 24 &&
                ly >= player_y && ly < player_y + 32) begin
                px_local = lx - player_x;
                py_local = ly - player_y;
                sprite_character_hit = 1'b1;
                sprite_character_local_x = px_local[4:0];
                sprite_character_local_y = py_local[5:0];
                if (mode_spider) begin
                    if (web_attached)
                        sprite_character_frame = rain_phase[3] ? 3'd6 : 3'd7;
                    else if (aim_step < 2)
                        sprite_character_frame = 3'd4;
                    else
                        sprite_character_frame = 3'd5;
                end else if (player_y < 8'd184) begin
                    sprite_character_frame = 3'd3;
                end else begin
                    sprite_character_frame = rain_phase[3] ? 3'd1 : 3'd2;
                end
                // frame*768 + row*24 + column, using shift/add.
                sprite_character_addr =
                    ({10'd0,sprite_character_frame} << 9) +
                    ({10'd0,sprite_character_frame} << 8) +
                    ({7'd0,py_local[5:0]} << 4) +
                    ({7'd0,py_local[5:0]} << 3) +
                    {8'd0,px_local[4:0]};
                if (!mode_spider) begin
                    player_shape = ((py_local < 8 && px_local >= 8 && px_local <= 15) ||
                                    (py_local >= 8 && py_local < 23 && px_local >= 6 && px_local <= 17) ||
                                    (py_local >= 13 && py_local < 19 &&
                                     (px_local < 7 || px_local > 16)) ||
                                    (py_local >= 23 &&
                                     ((px_local >= 5 && px_local <= 10) ||
                                      (px_local >= 14 && px_local <= 19))));
                    if (py_local < 8) player_color = 4'hE;
                    else if (py_local < 22) player_color = 4'hC;
                    else player_color = 4'hD;
                end else begin
                    player_shape = ((py_local < 9 && px_local >= 7 && px_local <= 16) ||
                                    (py_local >= 8 && py_local < 23 && px_local >= 6 && px_local <= 17) ||
                                    ((px_local + py_local >= 15) && (px_local + py_local <= 19)) ||
                                    ((px_local + (31-py_local) >= 15) &&
                                     (px_local + (31-py_local) <= 19)));
                    if (py_local < 9 || (px_local >= 9 && px_local <= 14))
                        player_color = 4'hC;
                    else
                        player_color = 4'hD;
                end
                if (!USE_INDEXED_SPRITES && player_shape)
                    begin effect_hit = 1'b1; effect_color = player_color; end
                if (!USE_INDEXED_SPRITES && mode_spider && py_local >= 3 && py_local <= 5 &&
                    ((px_local >= 9 && px_local <= 10) || (px_local >= 13 && px_local <= 14)))
                    begin effect_hit = 1'b1; effect_color = 4'hF; end
            end

            // A single mode wipe and crisp pickup snap; no particle field.
            if (mode_fx != 0) begin
                if (((lx + ly + {5'd0,mode_fx}) & 9'd15) < 2) begin
                    effect_hit = 1'b1;
                    effect_color = 4'h8;
                end
            end else if (pickup_fx != 0 &&
                         ((lx == player_x - pickup_fx) ||
                          (lx == player_x + 24 + pickup_fx) ||
                          (ly == player_y - pickup_fx))) begin
                effect_hit = 1'b1;
                effect_color = 4'h8;
            end
        end
    end

    // HUD/message logic is independent from the world/cable path. Keeping it
    // as a parallel layer prevents every text priority mux from extending the
    // player-position-to-pixel critical path.
    always @* begin
        hud_hit = 1'b0;
        hud_color = 4'h0;
        if (game_state == STATE_PLAY) begin
            // Sparse E.V. strip is drawn above all scene motion.
            if (ly < 18) begin
                hud_hit = 1'b1;
                hud_color = 4'h0;
                if (ly == 17) hud_color = mode_spider ? 4'hC : 4'h9;
                if (ly >= 6 && ly <= 11) begin
                    if ((lx >= 180 && lx < 186 && health >= 1) ||
                        (lx >= 188 && lx < 194 && health >= 2) ||
                        (lx >= 196 && lx < 202 && health >= 3)) hud_color = 4'hC;
                    if (shield_on && (lx == 177 || lx == 204)) hud_color = 4'h8;
                end
                if (ly >= 6 && ly <= 10 && lx >= 212 && lx < 244) begin
                    if (((lx - 212) >> 2) < hormone) hud_color = 4'h9;
                    else if (((lx - 212) & 9'd3) == 0) hud_color = 4'h4;
                end
            end

            if (mode_spider) begin
                if (ly >= 22 && ly <= 28 && lx >= 270 && lx < 303) begin
                    if (lx < 270 + {3'd0,web_charge}) begin
                        hud_hit = 1'b1; hud_color = 4'h8;
                    end else if (ly == 22 || ly == 28 || lx == 302) begin
                        hud_hit = 1'b1; hud_color = 4'h4;
                    end
                end
                if (ly == 31 && lx >= 6 && lx < 6 + {2'd0,spider_time,1'b0}) begin
                    hud_hit = 1'b1; hud_color = 4'hC;
                end
            end
        end
    end

    wire damage_hit = (hit_fx != 0) && active &&
                      (lx < 3 || lx > 316 || ly < 3 || ly > 236);

    // Register independent layer results before the final priority mux. This
    // cuts the anchor/cable geometry away from the text/HUD composition path.
    reg [3:0] base_layer_pipe;
    reg       cable_hit_layer_pipe;
    reg [3:0] cable_color_layer_pipe;
    reg       effect_hit_layer_pipe;
    reg [3:0] effect_color_layer_pipe;
    reg       hud_hit_layer_pipe;
    reg [3:0] hud_color_layer_pipe;
    reg       text_region_layer_pipe;
    reg [7:0] text_ch_layer_pipe;
    reg [2:0] text_gx_layer_pipe;
    reg [2:0] text_gy_layer_pipe;
    reg [3:0] text_color_layer_pipe;
    reg       damage_hit_layer_pipe;
    wire text_pixel_layer = text_region_layer_pipe &&
                            font_pixel(text_ch_layer_pipe,
                                       text_gx_layer_pipe,
                                       text_gy_layer_pipe);
    always @* begin
        casez ({damage_hit_layer_pipe,text_pixel_layer,
                hud_hit_layer_pipe,effect_hit_layer_pipe,
                cable_hit_layer_pipe})
            5'b1????: color_index = 4'hB;
            5'b01???: color_index = text_color_layer_pipe;
            5'b001??: color_index = hud_color_layer_pipe;
            5'b0001?: color_index = effect_color_layer_pipe;
            5'b00001: color_index = cable_color_layer_pipe;
            default: color_index = base_layer_pipe;
        endcase
    end

    // Pipeline: layer snapshot, then final mux + synchronous-ROM pixel, then
    // RGB output. Character wins over an overlapping object.
    reg [3:0] scene_index_pipe;
    reg [3:0] character_sprite_pixel_pipe;
    reg [3:0] object_sprite_pixel_pipe;
    reg character_hit_layer_pipe;
    reg object_hit_layer_pipe;
    reg character_hit_pipe;
    reg object_hit_pipe;
    reg active_layer_pipe;
    reg hsync_layer_pipe;
    reg vsync_layer_pipe;
    reg active_pipe;
    reg hsync_pipe;
    reg vsync_pipe;
    always @(posedge clk) begin
        if (!resetn) begin
            base_layer_pipe <= 4'd0;
            cable_hit_layer_pipe <= 1'b0;
            cable_color_layer_pipe <= 4'd0;
            effect_hit_layer_pipe <= 1'b0;
            effect_color_layer_pipe <= 4'd0;
            hud_hit_layer_pipe <= 1'b0;
            hud_color_layer_pipe <= 4'd0;
            text_region_layer_pipe <= 1'b0;
            text_ch_layer_pipe <= " ";
            text_gx_layer_pipe <= 3'd0;
            text_gy_layer_pipe <= 3'd0;
            text_color_layer_pipe <= 4'd0;
            damage_hit_layer_pipe <= 1'b0;
            scene_index_pipe <= 4'd0;
            character_sprite_pixel_pipe <= 4'd0;
            object_sprite_pixel_pipe <= 4'd0;
            character_hit_layer_pipe <= 1'b0;
            object_hit_layer_pipe <= 1'b0;
            character_hit_pipe <= 1'b0;
            object_hit_pipe <= 1'b0;
            active_layer_pipe <= 1'b0;
            hsync_layer_pipe <= 1'b1;
            vsync_layer_pipe <= 1'b1;
            active_pipe <= 1'b0;
            hsync_pipe <= 1'b1;
            vsync_pipe <= 1'b1;
            rgb <= 24'h000000;
            de <= 1'b0;
            hsync_n <= 1'b1;
            vsync_n <= 1'b1;
        end else begin
            base_layer_pipe <= base_color_index;
            cable_hit_layer_pipe <= cable_hit;
            cable_color_layer_pipe <= cable_color;
            effect_hit_layer_pipe <= effect_hit;
            effect_color_layer_pipe <= effect_color;
            hud_hit_layer_pipe <= hud_hit;
            hud_color_layer_pipe <= hud_color;
            text_region_layer_pipe <= text_region;
            text_ch_layer_pipe <= text_ch;
            text_gx_layer_pipe <= text_gx;
            text_gy_layer_pipe <= text_gy;
            text_color_layer_pipe <= text_color;
            damage_hit_layer_pipe <= damage_hit;
            character_hit_layer_pipe <= sprite_character_hit;
            object_hit_layer_pipe <= sprite_object_hit;
            active_layer_pipe <= active;
            hsync_layer_pipe <= hsync_n_in;
            vsync_layer_pipe <= vsync_n_in;

            scene_index_pipe <= color_index;
            character_sprite_pixel_pipe <= character_sprite_pixel;
            object_sprite_pixel_pipe <= object_sprite_pixel;
            character_hit_pipe <= character_hit_layer_pipe;
            object_hit_pipe <= object_hit_layer_pipe;
            active_pipe <= active_layer_pipe;
            hsync_pipe <= hsync_layer_pipe;
            vsync_pipe <= vsync_layer_pipe;
            if (!active_pipe)
                rgb <= 24'h000000;
            else if (USE_INDEXED_SPRITES && character_hit_pipe &&
                     character_sprite_pixel_pipe != 0)
                rgb <= sprite_palette(character_sprite_pixel_pipe);
            else if (USE_INDEXED_SPRITES && object_hit_pipe &&
                     object_sprite_pixel_pipe != 0)
                rgb <= sprite_palette(object_sprite_pixel_pipe);
            else
                rgb <= scene_palette(scene_index_pipe);
            de <= active_pipe;
            hsync_n <= hsync_pipe;
            vsync_n <= vsync_pipe;
        end
    end
endmodule

// One frame-snapshot shift/add-3 datapath converts all four HUD values in 64
// pixel clocks. A 60 Hz frame leaves ample blank cycles, so four parallel
// converters would only waste LUTs and registers.
module spider_bcd4 (
    input  wire        clk,
    input  wire        resetn,
    input  wire        start,
    input  wire [15:0] score_value,
    input  wire [15:0] time_value,
    input  wire [15:0] combo_value,
    input  wire [15:0] obstacle_value,
    output reg  [19:0] score_digits,
    output reg  [19:0] time_digits,
    output reg  [19:0] combo_digits,
    output reg  [19:0] obstacle_digits
);
    reg [35:0] work;
    reg [4:0] step;
    reg busy;
    reg [1:0] target;
    reg [15:0] time_latched;
    reg [15:0] combo_latched;
    reg [15:0] obstacle_latched;
    reg [35:0] adjusted;
    integer j;
    always @* begin
        adjusted = work;
        for (j = 0; j < 5; j = j + 1)
            if (adjusted[16+j*4 +: 4] >= 5)
                adjusted[16+j*4 +: 4] =
                    adjusted[16+j*4 +: 4] + 4'd3;
    end
    always @(posedge clk) begin
        if (!resetn) begin
            work <= 0;
            step <= 0;
            busy <= 1'b0;
            target <= 0;
            time_latched <= 0;
            combo_latched <= 0;
            obstacle_latched <= 0;
            score_digits <= 0;
            time_digits <= 0;
            combo_digits <= 0;
            obstacle_digits <= 0;
        end else if (start) begin
            work <= {20'd0,score_value};
            step <= 0;
            target <= 0;
            busy <= 1'b1;
            time_latched <= time_value;
            combo_latched <= combo_value;
            obstacle_latched <= obstacle_value;
        end else if (busy) begin
            if (step == 15) begin
                case (target)
                    2'd0: score_digits <= {adjusted[34:16],adjusted[15]};
                    2'd1: time_digits <= {adjusted[34:16],adjusted[15]};
                    2'd2: combo_digits <= {adjusted[34:16],adjusted[15]};
                    default: obstacle_digits <= {adjusted[34:16],adjusted[15]};
                endcase
                if (target == 2'd3) begin
                    busy <= 1'b0;
                end else begin
                    target <= target + 1'b1;
                    step <= 0;
                    case (target)
                        2'd0: work <= {20'd0,time_latched};
                        2'd1: work <= {20'd0,combo_latched};
                        default: work <= {20'd0,obstacle_latched};
                    endcase
                end
            end else begin
                work <= adjusted << 1;
                step <= step + 1'b1;
            end
        end
    end
endmodule

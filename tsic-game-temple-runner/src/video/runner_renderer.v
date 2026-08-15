`timescale 1ns/1ps
`include "game/runner_defs.vh"

module runner_renderer #(
    parameter integer ROWS = `RUNNER_ROWS
) (
    input  wire                 clk,
    input  wire                 resetn,
    input  wire [9:0]           pixel_x,
    input  wire [8:0]           pixel_y,
    input  wire [1:0]           state,
    input  wire [1:0]           player_lane,
    input  wire [5:0]           jump_timer,
    input  wire [5:0]           slide_timer,
    input  wire [1:0]           health,
    input  wire [5:0]           invuln_timer,
    input  wire [4:0]           hit_flash,
    input  wire [3:0]           collect_flash,
    input  wire [4:0]           phase_timer,
    input  wire [4:0]           phase_energy,
    input  wire [3:0]           combo,
    input  wire [27:0]          score_bcd,
    input  wire [27:0]          high_score_bcd,
    input  wire [9:0]           scroll,
    input  wire signed [5:0]    curve,
    input  wire [ROWS-1:0]      row_valid_bus,
    input  wire [ROWS*3-1:0]    row_coin_bus,
    input  wire [ROWS*3-1:0]    row_obstacle_bus,
    input  wire [ROWS-1:0]      row_kind_bus,
    input  wire [ROWS*8-1:0]    row_y_bus,
    input  wire [ROWS*8-1:0]    row_spread_bus,
    input  wire [ROWS*4-1:0]    row_scale_bus,
    output reg  [23:0]          rgb
);
    wire [8:0] source_lx = pixel_x[9:1];
    wire [7:0] source_ly = pixel_y[8:1];
    wire [1:0] phase_charges = phase_energy[4:3];
    // A one-bit chorus of all projected rows drives the echo-gate glint. Besides
    // giving nearby traffic a subtle world reaction, this is an explicit visual
    // consumer of the shared projector even on scanlines with no billboard.
    wire projection_chorus = ^row_y_bus;

    function [23:0] palette;
        input [3:0] index;
        begin
            case (index)
                4'h0: palette = 24'h050711; // void
                4'h1: palette = 24'h080B18; // deep sky
                4'h2: palette = 24'h11172D; // sky
                4'h3: palette = 24'h475875; // fog
                4'h4: palette = 24'h0A1820; // jungle
                4'h5: palette = 24'h15192C; // road A
                4'h6: palette = 24'h1D2338; // road B
                4'h7: palette = 24'h283049; // road texture
                4'h8: palette = 24'h31445C; // edge
                4'h9: palette = 24'h50F2D0; // echo cyan
                4'hA: palette = 24'h1BB7A2; // deep cyan
                4'hB: palette = 24'hFFCE55; // amber
                4'hC: palette = 24'hFF5D9E; // magenta
                4'hD: palette = 24'hEAFCF7; // white
                4'hE: palette = 24'hFF496D; // hit
                default: palette = 24'h452F32;
            endcase
        end
    endfunction

    function signed [8:0] curve_at;
        input [7:0] fy;
        input signed [5:0] fc;
        reg [7:0] rr;
        begin
            if (fy < `RUNNER_HORIZON) begin
                curve_at = 0;
            end else begin
                rr = fy - `RUNNER_HORIZON;
                if (rr < 22)      curve_at = fc >>> 3;
                else if (rr < 48) curve_at = fc >>> 2;
                else if (rr < 82) curve_at = fc >>> 1;
                else              curve_at = fc;
            end
        end
    endfunction

    function [5:0] jump_height;
        input [5:0] timer;
        begin
            if (timer == 0)       jump_height = 0;
            else if (timer > 36)  jump_height = 8;
            else if (timer > 30)  jump_height = 20;
            else if (timer > 24)  jump_height = 31;
            else if (timer > 18)  jump_height = 39;
            else if (timer > 12)  jump_height = 34;
            else if (timer > 6)   jump_height = 22;
            else                  jump_height = 8;
        end
    endfunction

    function [34:0] glyph;
        input [7:0] ch;
        begin
            case (ch)
                "A": glyph={5'b01110,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "B": glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10001,5'b10001,5'b11110};
                "C": glyph={5'b01111,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b01111};
                "D": glyph={5'b11110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b11110};
                "E": glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b11111};
                "F": glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b10000};
                "G": glyph={5'b01111,5'b10000,5'b10000,5'b10111,5'b10001,5'b10001,5'b01111};
                "H": glyph={5'b10001,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "I": glyph={5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b11111};
                "J": glyph={5'b00111,5'b00010,5'b00010,5'b00010,5'b10010,5'b10010,5'b01100};
                "K": glyph={5'b10001,5'b10010,5'b10100,5'b11000,5'b10100,5'b10010,5'b10001};
                "L": glyph={5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b11111};
                "M": glyph={5'b10001,5'b11011,5'b10101,5'b10101,5'b10001,5'b10001,5'b10001};
                "N": glyph={5'b10001,5'b11001,5'b10101,5'b10011,5'b10001,5'b10001,5'b10001};
                "O": glyph={5'b01110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "P": glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10000,5'b10000,5'b10000};
                "Q": glyph={5'b01110,5'b10001,5'b10001,5'b10001,5'b10101,5'b10010,5'b01101};
                "R": glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10100,5'b10010,5'b10001};
                "S": glyph={5'b01111,5'b10000,5'b10000,5'b01110,5'b00001,5'b00001,5'b11110};
                "T": glyph={5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100};
                "U": glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "V": glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01010,5'b00100};
                "W": glyph={5'b10001,5'b10001,5'b10001,5'b10101,5'b10101,5'b10101,5'b01010};
                "X": glyph={5'b10001,5'b10001,5'b01010,5'b00100,5'b01010,5'b10001,5'b10001};
                "Y": glyph={5'b10001,5'b10001,5'b01010,5'b00100,5'b00100,5'b00100,5'b00100};
                "Z": glyph={5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b10000,5'b11111};
                "0": glyph={5'b01110,5'b10001,5'b10011,5'b10101,5'b11001,5'b10001,5'b01110};
                "1": glyph={5'b00100,5'b01100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "2": glyph={5'b01110,5'b10001,5'b00001,5'b00010,5'b00100,5'b01000,5'b11111};
                "3": glyph={5'b11110,5'b00001,5'b00001,5'b01110,5'b00001,5'b00001,5'b11110};
                "4": glyph={5'b00010,5'b00110,5'b01010,5'b10010,5'b11111,5'b00010,5'b00010};
                "5": glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b00001,5'b00001,5'b11110};
                "6": glyph={5'b01110,5'b10000,5'b10000,5'b11110,5'b10001,5'b10001,5'b01110};
                "7": glyph={5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b01000,5'b01000};
                "8": glyph={5'b01110,5'b10001,5'b10001,5'b01110,5'b10001,5'b10001,5'b01110};
                "9": glyph={5'b01110,5'b10001,5'b10001,5'b01111,5'b00001,5'b00001,5'b01110};
                "/": glyph={5'b00001,5'b00010,5'b00010,5'b00100,5'b01000,5'b01000,5'b10000};
                "-": glyph={5'b00000,5'b00000,5'b00000,5'b11111,5'b00000,5'b00000,5'b00000};
                ":": glyph={5'b00000,5'b00100,5'b00100,5'b00000,5'b00100,5'b00100,5'b00000};
                default: glyph=35'd0;
            endcase
        end
    endfunction

    function font_pixel;
        input [7:0] ch;
        input [2:0] gx;
        input [2:0] gy;
        reg [34:0] shape;
        integer bit_index;
        begin
            shape = glyph(ch);
            bit_index = 34 - gy * 5 - gx;
            if ((gx < 5) && (gy < 7)) font_pixel = shape[bit_index];
            else font_pixel = 1'b0;
        end
    endfunction

    function [7:0] message_char;
        input [3:0] message;
        input [5:0] index;
        begin
            message_char = " ";
            case (message)
                4'd0: case (index) // TSIC ARCADE
                    0:message_char="T";1:message_char="S";2:message_char="I";3:message_char="C";
                    5:message_char="A";6:message_char="R";7:message_char="C";8:message_char="A";
                    9:message_char="D";10:message_char="E"; default:message_char=" "; endcase
                4'd1: case (index) // RUNEWAY
                    0:message_char="R";1:message_char="U";2:message_char="N";3:message_char="E";
                    4:message_char="W";5:message_char="A";6:message_char="Y"; default:message_char=" "; endcase
                4'd2: case (index) // // ECHO VAULT
                    0:message_char="/";1:message_char="/";3:message_char="E";4:message_char="C";
                    5:message_char="H";6:message_char="O";8:message_char="V";9:message_char="A";
                    10:message_char="U";11:message_char="L";12:message_char="T"; default:message_char=" "; endcase
                4'd3: case (index) // PRESS JUMP TO RUN
                    0:message_char="P";1:message_char="R";2:message_char="E";3:message_char="S";
                    4:message_char="S";6:message_char="J";7:message_char="U";8:message_char="M";
                    9:message_char="P";11:message_char="T";12:message_char="O";14:message_char="R";
                    15:message_char="U";16:message_char="N"; default:message_char=" "; endcase
                4'd4: case (index) // FLOW X
                    0:message_char="F";1:message_char="L";2:message_char="O";3:message_char="W";
                    5:message_char="X"; default:message_char=" "; endcase
                4'd5: case (index) // ECHO HELD
                    0:message_char="E";1:message_char="C";2:message_char="H";3:message_char="O";
                    5:message_char="H";6:message_char="E";7:message_char="L";8:message_char="D";
                    default:message_char=" "; endcase
                4'd6: case (index) // SIGNAL LOST
                    0:message_char="S";1:message_char="I";2:message_char="G";3:message_char="N";
                    4:message_char="A";5:message_char="L";7:message_char="L";8:message_char="O";
                    9:message_char="S";10:message_char="T"; default:message_char=" "; endcase
                4'd7: case (index) // BEST
                    0:message_char="B";1:message_char="E";2:message_char="S";3:message_char="T";
                    default:message_char=" "; endcase
                4'd8: case (index) // RUN
                    0:message_char="R";1:message_char="U";2:message_char="N"; default:message_char=" "; endcase
                4'd9: case (index) // ANY ACTION
                    0:message_char="A";1:message_char="N";2:message_char="Y";4:message_char="A";
                    5:message_char="C";6:message_char="T";7:message_char="I";8:message_char="O";
                    9:message_char="N"; default:message_char=" "; endcase
                default: message_char = " ";
            endcase
        end
    endfunction

    function [3:0] bcd_at;
        input [27:0] value;
        input [2:0] index;
        begin
            case (index)
                3'd0: bcd_at=value[27:24]; 3'd1: bcd_at=value[23:20];
                3'd2: bcd_at=value[19:16]; 3'd3: bcd_at=value[15:12];
                3'd4: bcd_at=value[11:8];  3'd5: bcd_at=value[7:4];
                default: bcd_at=value[3:0];
            endcase
        end
    endfunction

    reg [3:0] world_color, scene_color_next, color_next;
    reg [3:0] stage1_color, stage2_color;
    reg [3:0] stage3_color, stage3_text_color;
    reg [8:0] stage1_lx, stage2_lx;
    reg [7:0] stage1_ly, stage2_ly;
    reg stage3_text_active;
    reg [7:0] stage3_text_char;
    reg [2:0] stage3_glyph_x, stage3_glyph_y;
    wire [8:0] lx = stage1_lx;
    wire [7:0] ly = stage1_ly;
    wire [8:0] ui_lx = stage2_lx;
    wire [7:0] ui_ly = stage2_ly;
    reg text_active;
    reg [3:0] text_color;
    reg [7:0] text_char;
    reg [2:0] glyph_x, glyph_y;
    integer lane_index;
    integer object_y, object_spread, object_scale, object_x;
    integer dx, dy;
    integer player_x, player_y;
    integer text_index, text_offset;

    // Horizontal blanking is useful compute time. Scan the eight rows there,
    // retain only the nearest row touching the next scanline, and render just
    // that row during active video. This is painter ordering without 24-way
    // per-pixel object hardware.
    reg [7:0] scan_target_y, scan_best_y;
    reg scan_next_valid, line_valid;
    reg [7:0] scan_next_y, scan_next_spread, line_y, line_spread;
    reg [3:0] scan_next_scale, line_scale;
    reg [2:0] scan_next_coin, scan_next_obstacle, line_coin, line_obstacle;
    reg scan_next_kind, line_kind;
    integer scan_index, scan_y_value, scan_scale_value;
    reg [7:0] road_target_y, road_row_work, road_half_work, road_lane_work;
    reg [8:0] road_center_work;
    reg [3:0] road_edge_work;
    reg line_road_active;
    reg [7:0] line_road_row, line_half;
    reg [3:0] line_edge;
    reg [8:0] line_left, line_right, line_lane_left, line_lane_right;
    reg [8:0] line_outer_left, line_outer_right;

    always @(posedge clk) begin
        if (!resetn) begin
            scan_target_y <= 0;
            scan_best_y <= 0;
            scan_next_valid <= 0;
            line_valid <= 0;
            line_y <= 70;
            line_spread <= 8;
            line_scale <= 1;
            line_coin <= 0;
            line_obstacle <= 0;
            line_kind <= 0;
            road_target_y <= 0;
            road_row_work <= 0;
            road_half_work <= 12;
            road_lane_work <= 4;
            road_center_work <= 160;
            road_edge_work <= 1;
            line_road_active <= 0;
            line_road_row <= 0;
            line_half <= 12;
            line_edge <= 1;
            line_left <= 148;
            line_right <= 172;
            line_lane_left <= 156;
            line_lane_right <= 164;
            line_outer_left <= 147;
            line_outer_right <= 173;
        end else if (pixel_x == 640) begin
            scan_target_y <= (pixel_y == 524) ? 8'd0 : (pixel_y + 1'b1) >> 1;
            scan_best_y <= 0;
            scan_next_valid <= 0;
        end else if ((pixel_x >= 641) && (pixel_x < 641 + ROWS)) begin
            scan_index = pixel_x - 641;
            scan_y_value = row_y_bus[scan_index*8 +: 8];
            scan_scale_value = row_scale_bus[scan_index*4 +: 4];
            if (row_valid_bus[scan_index] &&
                (scan_target_y >= scan_y_value - (scan_scale_value << 3)) &&
                (scan_target_y <= scan_y_value + (scan_scale_value << 1)) &&
                (scan_y_value >= scan_best_y)) begin
                scan_best_y <= scan_y_value;
                scan_next_valid <= 1'b1;
                scan_next_y <= scan_y_value;
                scan_next_spread <= row_spread_bus[scan_index*8 +: 8];
                scan_next_scale <= scan_scale_value;
                scan_next_coin <= row_coin_bus[scan_index*3 +: 3];
                scan_next_obstacle <= row_obstacle_bus[scan_index*3 +: 3];
                scan_next_kind <= row_kind_bus[scan_index];
            end
        end else if (pixel_x == 650) begin
            line_valid <= scan_next_valid;
            line_y <= scan_next_y;
            line_spread <= scan_next_spread;
            line_scale <= scan_next_scale;
            line_coin <= scan_next_coin;
            line_obstacle <= scan_next_obstacle;
            line_kind <= scan_next_kind;
        end else if (pixel_x == 660) begin
            road_target_y <= (pixel_y == 524) ? 8'd0 : (pixel_y + 1'b1) >> 1;
        end else if (pixel_x == 661) begin
            line_road_active <= (road_target_y >= `RUNNER_HORIZON) && (road_target_y < 240);
            road_row_work <= (road_target_y >= `RUNNER_HORIZON) ? road_target_y - `RUNNER_HORIZON : 0;
            road_center_work <= 9'd160 + curve_at(road_target_y, curve);
        end else if (pixel_x == 662) begin
            road_half_work <= 8'd12 + road_row_work + (road_row_work >> 3) + (road_row_work >> 5);
            road_edge_work <= 1 + (road_row_work >> 5);
        end else if (pixel_x == 663) begin
            road_lane_work <= (road_half_work >> 2) + (road_half_work >> 4) + (road_half_work >> 6);
        end else if (pixel_x == 664) begin
            line_road_row <= road_row_work;
            line_half <= road_half_work;
            line_edge <= road_edge_work;
            line_left <= road_center_work - road_half_work;
            line_right <= road_center_work + road_half_work;
            line_lane_left <= road_center_work - road_lane_work;
            line_lane_right <= road_center_work + road_lane_work;
            line_outer_left <= road_center_work - road_half_work - road_edge_work;
            line_outer_right <= road_center_work + road_half_work + road_edge_work;
        end
    end

    // Stage 1: perspective background and road geometry.
    always @* begin
        world_color = 4'h1;

        // Sky, stars, parallax ruins, and the cyan echo gate.
        if (source_ly < 28) world_color = 4'h1;
        else if (source_ly < 55) world_color = 4'h2;
        else world_color = 4'h3;
        if ((source_ly < 62) && (((source_lx + (scroll >> 5)) & 5'h1F) ==
                                 ((source_ly + (source_ly << 1)) & 5'h1F)))
            world_color = (source_lx[4] ^ source_ly[4]) ? 4'h9 : 4'h3;
        if ((source_lx >= 146) && (source_lx < 174) && (source_ly >= 20) && (source_ly < 48)) world_color = 4'h3;
        if ((source_lx >= 150) && (source_lx < 170) && (source_ly >= 24) && (source_ly < 44)) world_color = 4'h2;
        if ((source_lx >= 159) && (source_lx < 161) && (source_ly >= 27) && (source_ly < 43))
            world_color = (projection_chorus ^ (phase_timer[0] && (phase_timer != 0))) ? 4'h9 : 4'hA;
        if ((source_ly >= (58 + ((source_lx + (scroll >> 3)) & 5'h0F))) &&
            (source_ly < `RUNNER_HORIZON)) world_color = 4'h4;
        if ((source_ly >= 62) && (source_ly < 79) &&
            (((source_lx + (scroll >> 2)) & 5'h1F) < 4)) world_color = 4'hA;

        // Scanline road: no framebuffer and no divide-by-three datapath.
        if (line_road_active) begin
            if ((source_lx >= line_left) && (source_lx <= line_right)) begin
                world_color = ((source_ly + (scroll >> 2)) & 8) ? 4'h5 : 4'h6;
                if ((line_road_row > 36) &&
                    (((scroll + source_ly + (source_ly << 1)) & 6'h3F) < 2) &&
                    (((source_lx - line_left) & 6'h3F) < (line_half >> 3)))
                    world_color = 4'h7;
                if ((((scroll + (line_road_row << 1)) & 5'h1F) < (2 + (line_road_row >> 4))) &&
                    (((source_lx >= line_lane_left) &&
                      (source_lx < line_lane_left + line_edge)) ||
                     ((source_lx >= line_lane_right) &&
                      (source_lx < line_lane_right + line_edge))))
                    world_color = (line_road_row < 25) ? 4'h3 : 4'hB;
            end
            if (((source_lx >= line_outer_left) && (source_lx < line_left)) ||
                ((source_lx > line_right) && (source_lx <= line_outer_right)))
                world_color = line_road_row[2] ? 4'h8 : 4'hA;
        end
    end

    always @(posedge clk) begin
        if (!resetn) begin
            stage1_color <= 4'h0;
            stage1_lx <= 0;
            stage1_ly <= 0;
        end else begin
            stage1_color <= world_color;
            stage1_lx <= source_lx;
            stage1_ly <= source_ly;
        end
    end

    // Stage 2: one selected depth row plus the player silhouette.
    always @* begin
        scene_color_next = stage1_color;
        object_y = 0;
        object_spread = 0;
        object_scale = 1;
        object_x = 0;
        dx = 0;
        dy = 0;
        player_x = 160;
        player_y = 207;

        // The blanking-time selector has already resolved far-to-near priority.
        object_y = line_y;
        object_spread = line_spread;
        object_scale = line_scale;
        if (line_valid && (object_y < 229)) begin
            for (lane_index = 0; lane_index < 3; lane_index = lane_index + 1) begin
                if (lane_index == 0)
                    object_x = 160 + curve_at(line_y, curve) - object_spread;
                else if (lane_index == 2)
                    object_x = 160 + curve_at(line_y, curve) + object_spread;
                else
                    object_x = 160 + curve_at(line_y, curve);
                dx = (lx > object_x) ? lx - object_x : object_x - lx;
                dy = (ly > (object_y - object_scale - (object_scale << 1))) ?
                     ly - (object_y - object_scale - (object_scale << 1)) :
                     (object_y - object_scale - (object_scale << 1)) - ly;
                if (line_coin[lane_index] &&
                    (dx <= (object_scale << 1)) &&
                    (dy <= object_scale + (object_scale << 1)) &&
                    ((dx >= object_scale) || (dy >= (object_scale << 1))))
                    scene_color_next = (object_y < 95) ? 4'hA : 4'h9;
                if (line_obstacle[lane_index]) begin
                    if (!line_kind) begin
                        if ((dx <= (object_scale << 2)) &&
                            (ly >= object_y - (object_scale << 2)) &&
                            (ly <= object_y + (object_scale << 1)))
                            scene_color_next = ((ly < object_y - object_scale - (object_scale << 1)) ||
                                                (dx < object_scale)) ? 4'hB : 4'hF;
                    end else begin
                        if (((dx <= object_scale + (object_scale << 2)) &&
                             (ly >= object_y - (object_scale << 3)) &&
                             (ly <= object_y - object_scale - (object_scale << 2))) ||
                            ((dx >= (object_scale << 2)) &&
                             (dx <= object_scale + (object_scale << 2)) &&
                             (ly >= object_y - (object_scale << 3)) && (ly <= object_y)))
                            scene_color_next = (ly < object_y - (object_scale << 1) - (object_scale << 2)) ? 4'hC : 4'hF;
                    end
                end
            end
        end

        // Player shadow and original KITE courier silhouette.
        player_x = (player_lane == 0) ? 37 : (player_lane == 2) ? 283 : 160;
        player_x = player_x + curve_at(8'd205, curve);
        player_y = 207 - jump_height(jump_timer) + scroll[3];
        dx = (lx > player_x) ? lx - player_x : player_x - lx;
        if ((state != `STATE_TITLE) && (ly >= 210) && (ly <= 213) && (dx <= 12))
            scene_color_next = 4'h0;
        if ((state != `STATE_TITLE) && !(invuln_timer[1] && invuln_timer != 0)) begin
            if (slide_timer != 0) begin
                if ((lx >= player_x - 10) && (lx <= player_x + 9) &&
                    (ly >= player_y - 6) && (ly <= player_y + 2))
                    scene_color_next = (phase_timer != 0) ? 4'hD : 4'hA;
                if ((lx >= player_x + 5) && (lx <= player_x + 10) &&
                    (ly >= player_y - 9) && (ly < player_y - 3)) scene_color_next = 4'hD;
                if ((lx >= player_x - 8) && (lx <= player_x - 1) &&
                    (ly >= player_y + 2) && (ly <= player_y + 4)) scene_color_next = 4'hC;
            end else begin
                if ((lx >= player_x - 7) && (lx <= player_x + 7) &&
                    (ly >= player_y - 18) && (ly <= player_y - 3))
                    scene_color_next = (phase_timer != 0) ? 4'hD : 4'hA;
                if ((lx >= player_x - 9) && (lx <= player_x + 9) &&
                    (ly >= player_y - 16) && (ly <= player_y - 12)) scene_color_next = 4'h9;
                if ((lx >= player_x - 5) && (lx <= player_x + 5) &&
                    (ly >= player_y - 27) && (ly < player_y - 18)) scene_color_next = 4'hD;
                if (((lx >= player_x - 3) && (lx < player_x - 1)) ||
                    ((lx > player_x + 1) && (lx <= player_x + 3)))
                    if ((ly >= player_y - 24) && (ly <= player_y - 23)) scene_color_next = 4'h0;
                if ((lx >= player_x + 5) && (lx <= player_x + 13) &&
                    (ly >= player_y - 19) && (ly <= player_y - 17)) scene_color_next = 4'hC;
                if ((ly >= player_y - 3) && (ly <= player_y + 2) &&
                    (((lx >= player_x - 7) && (lx <= player_x - 2)) ||
                     ((lx >= player_x + 2) && (lx <= player_x + 7)))) scene_color_next = 4'hD;
            end
        end

    end

    always @(posedge clk) begin
        if (!resetn) begin
            stage2_color <= 4'h0;
            stage2_lx <= 0;
            stage2_ly <= 0;
        end else begin
            stage2_color <= scene_color_next;
            stage2_lx <= stage1_lx;
            stage2_ly <= stage1_ly;
        end
    end

    // Stage 3: compact HUD, state overlays, glyph lookup, and palette.
    always @* begin
        color_next = stage2_color;
        text_active = 1'b0;
        text_color = 4'hD;
        text_char = " ";
        glyph_x = 0;
        glyph_y = 0;
        text_index = 0;
        text_offset = 0;

        // Compact HUD and state overlays.
        if (state == `STATE_TITLE) begin
            if ((ui_lx >= 35) && (ui_lx < 285) && (ui_ly >= 31) && (ui_ly < 116)) color_next = 4'h0;
            if ((ui_ly >= 40) && (ui_ly < 47) && (ui_lx >= 116) && (ui_lx < 204)) begin
                text_offset=ui_lx-116; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-40;
                text_char=message_char(0,text_index); text_color=4'h9; text_active=1'b1;
            end
            if ((ui_ly >= 56) && (ui_ly < 70) && (ui_lx >= 104) && (ui_lx < 216)) begin
                text_offset=ui_lx-104; text_index=text_offset>>4; glyph_x=(text_offset>>1)&7; glyph_y=(ui_ly-56)>>1;
                text_char=message_char(1,text_index); text_color=4'hD; text_active=1'b1;
            end
            if ((ui_ly >= 81) && (ui_ly < 88) && (ui_lx >= 108) && (ui_lx < 212)) begin
                text_offset=ui_lx-108; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-81;
                text_char=message_char(2,text_index); text_color=4'hB; text_active=1'b1;
            end
            if (!scroll[5] && (ui_ly >= 176) && (ui_ly < 183) && (ui_lx >= 92) && (ui_lx < 228)) begin
                text_offset=ui_lx-92; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-176;
                text_char=message_char(3,text_index); text_color=4'h9; text_active=1'b1;
            end
            if ((ui_ly >= 220) && (ui_ly < 227) && (ui_lx >= 98) && (ui_lx < 130)) begin
                text_offset=ui_lx-98; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-220;
                text_char=message_char(7,text_index); text_color=4'h3; text_active=1'b1;
            end
            if ((ui_ly >= 220) && (ui_ly < 227) && (ui_lx >= 138) && (ui_lx < 194)) begin
                text_offset=ui_lx-138; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-220;
                text_char="0"+bcd_at(high_score_bcd,text_index[2:0]); text_color=4'h3; text_active=1'b1;
            end
        end else begin
            if (ui_ly < 15) color_next = 4'h0;
            if ((ui_ly >= 4) && (ui_ly < 11) && (ui_lx >= 8) && (ui_lx < 64)) begin
                text_offset=ui_lx-8; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-4;
                text_char="0"+bcd_at(score_bcd,text_index[2:0]); text_color=4'hD; text_active=1'b1;
            end
            if ((ui_ly >= 4) && (ui_ly < 11) && (ui_lx >= 132) && (ui_lx < 188)) begin
                text_offset=ui_lx-132; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-4;
                if (text_index == 6) text_char="1"+{2'b00,combo[3:2]};
                else text_char=message_char(4,text_index); text_color=(combo!=0)?4'h9:4'h3; text_active=1'b1;
            end
            // Three restrained charge cells: each 8 energy enables one phase.
            if ((ui_ly >= 6) && (ui_ly < 12) && (ui_lx >= 240) && (ui_lx < 264)) begin
                text_offset = ui_lx - 240;
                if (text_offset[2:0] < 6)
                    color_next = (phase_charges > text_offset[4:3]) ?
                                 ((phase_timer != 0) ? 4'hD : 4'h9) : 4'h3;
            end
            if ((ui_ly >= 5) && (ui_ly < 12) && (ui_lx >= 286) && (ui_lx < 311)) begin
                text_offset=(ui_lx-286)>>3;
                if (text_offset < health) color_next=4'hC; else color_next=4'hF;
            end
        end

        if (state == `STATE_PAUSE) begin
            if ((ui_lx >= 86) && (ui_lx < 234) && (ui_ly >= 86) && (ui_ly < 145)) color_next=4'h0;
            if ((ui_ly >= 99) && (ui_ly < 106) && (ui_lx >= 124) && (ui_lx < 196)) begin
                text_offset=ui_lx-124; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-99;
                text_char=message_char(5,text_index); text_color=4'hD; text_active=1'b1;
            end
            if ((ui_ly >= 123) && (ui_ly < 130) && (ui_lx >= 120) && (ui_lx < 200)) begin
                text_offset=ui_lx-120; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-123;
                text_char=message_char(9,text_index); text_color=4'h9; text_active=1'b1;
            end
        end

        if (state == `STATE_OVER) begin
            if ((ui_lx >= 54) && (ui_lx < 266) && (ui_ly >= 63) && (ui_ly < 168)) color_next=4'h0;
            if ((ui_ly >= 75) && (ui_ly < 82) && (ui_lx >= 116) && (ui_lx < 204)) begin
                text_offset=ui_lx-116; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-75;
                text_char=message_char(6,text_index); text_color=4'hE; text_active=1'b1;
            end
            if ((ui_ly >= 106) && (ui_ly < 113) && (ui_lx >= 100) && (ui_lx < 124)) begin
                text_offset=ui_lx-100; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-106;
                text_char=message_char(8,text_index); text_color=4'hD; text_active=1'b1;
            end
            if ((ui_ly >= 106) && (ui_ly < 113) && (ui_lx >= 132) && (ui_lx < 188)) begin
                text_offset=ui_lx-132; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-106;
                text_char="0"+bcd_at(score_bcd,text_index[2:0]); text_color=4'hD; text_active=1'b1;
            end
            if ((ui_ly >= 122) && (ui_ly < 129) && (ui_lx >= 100) && (ui_lx < 132)) begin
                text_offset=ui_lx-100; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-122;
                text_char=message_char(7,text_index); text_color=4'hB; text_active=1'b1;
            end
            if ((ui_ly >= 122) && (ui_ly < 129) && (ui_lx >= 140) && (ui_lx < 196)) begin
                text_offset=ui_lx-140; text_index=text_offset>>3; glyph_x=text_offset[2:0]; glyph_y=ui_ly-122;
                text_char="0"+bcd_at(high_score_bcd,text_index[2:0]); text_color=4'hB; text_active=1'b1;
            end
        end

        if ((collect_flash != 0) && (((ui_lx ^ ui_ly ^ scroll) & 5'h1F) == 0)) color_next=4'h9;
        if ((hit_flash != 0) && hit_flash[1] && ((ui_lx[4:0] == 0) || (ui_ly[4:0] == 0))) color_next=4'hE;
    end

    always @(posedge clk) begin
        if (!resetn) begin
            stage3_color <= 4'h0;
            stage3_text_active <= 1'b0;
            stage3_text_color <= 4'hD;
            stage3_text_char <= " ";
            stage3_glyph_x <= 0;
            stage3_glyph_y <= 0;
        end else begin
            stage3_color <= color_next;
            stage3_text_active <= text_active;
            stage3_text_color <= text_color;
            stage3_text_char <= text_char;
            stage3_glyph_x <= glyph_x;
            stage3_glyph_y <= glyph_y;
        end
    end

    reg [3:0] final_color;
    always @* begin
        final_color = stage3_color;
        if (stage3_text_active && font_pixel(stage3_text_char, stage3_glyph_x, stage3_glyph_y))
            final_color = stage3_text_color;
    end

    always @(posedge clk) begin
        if (!resetn) rgb <= 24'h050711;
        else rgb <= palette(final_color);
    end
endmodule

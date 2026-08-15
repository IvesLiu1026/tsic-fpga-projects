`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

// Streaming graybox renderer for LAST SIGNAL.
//
// The game is rendered at 320x240 logical resolution and expanded to 640x480
// by dropping the low bit of each timing coordinate.  During horizontal
// blanking the six projected world rows are reduced to the nearest row that
// touches the following scanline.  Active video therefore draws one row, not
// six parallel copies of the object renderer.
module last_signal_renderer #(
    parameter integer ROWS = `LS_ROWS
) (
    input  wire                    clk,
    input  wire                    resetn,
    input  wire [9:0]              pixel_x,
    input  wire [9:0]              pixel_y,
    input  wire [1:0]              state,
    input  wire [1:0]              player_lane,
    input  wire [5:0]              jump_timer,
    input  wire [1:0]              health,
    input  wire [6:0]              invuln_timer,
    input  wire [4:0]              hit_flash,
    input  wire [4:0]              action_flash,
    input  wire [1:0]              prompt_kind,
    input  wire [2:0]              prompt_slot,
    input  wire [23:0]             score,
    input  wire [23:0]             high_score,
    input  wire [15:0]             run_frames,
    input  wire [1:0]              relay_count,
    input  wire [9:0]              scroll,
    input  wire signed [5:0]       curve,
    input  wire [ROWS-1:0]         row_valid_bus,
    input  wire [ROWS*8-1:0]       row_depth_bus,
    input  wire [ROWS*8-1:0]       row_y_bus,
    input  wire [ROWS*8-1:0]       row_spread_bus,
    input  wire [ROWS*3-1:0]       row_obstacle_bus,
    input  wire [ROWS*3-1:0]       row_pickup_bus,
    input  wire [ROWS*2-1:0]       row_kind_bus,
    input  wire [ROWS-1:0]         row_switched_bus,
    input  wire [ROWS*4-1:0]       row_scale_bus,
    output reg  [23:0]             rgb
);
    wire [8:0] source_lx = pixel_x[9:1];
    wire [7:0] source_ly = pixel_y[8:1];
    // Explicitly fold every serialized projection result into the distant
    // relay glint.  Besides giving the tunnel a tiny world-reactive shimmer,
    // this prevents Gowin from pruning the shared projector when it flattens
    // the variable-indexed blanking selector.
    wire projection_chorus = ^row_y_bus ^ ^row_spread_bus ^ ^row_scale_bus;

    function [23:0] palette;
        input [3:0] index;
        begin
            case (index)
                4'h0: palette = 24'h02050B; // blackout
                4'h1: palette = 24'h050B16; // tunnel void
                4'h2: palette = 24'h0A1424; // tunnel blue
                4'h3: palette = 24'h13233A; // steel blue
                4'h4: palette = 24'h17202D; // rail bed
                4'h5: palette = 24'h222D3C; // sleeper / cart body
                4'h6: palette = 24'h40536A; // rail highlight
                4'h7: palette = 24'h73879D; // muted copy
                4'h8: palette = 24'h075E72; // deep signal cyan
                4'h9: palette = 24'h12D9D0; // live signal cyan
                4'hA: palette = 24'hE9FFFF; // cold white
                4'hB: palette = 24'hFFC247; // warning amber
                4'hC: palette = 24'hFF7A3D; // hot orange
                4'hD: palette = 24'hFF3F5F; // fault red
                4'hE: palette = 24'h64FFF1; // switch-white cyan
                default: palette = 24'h4A1D2A; // spent red
            endcase
        end
    endfunction

    function signed [8:0] curve_at;
        input [7:0] fy;
        input signed [5:0] fc;
        reg [7:0] distance;
        begin
            if (fy < `LS_HORIZON) begin
                curve_at = 0;
            end else begin
                distance = fy - `LS_HORIZON;
                if (distance < 24)       curve_at = fc >>> 3;
                else if (distance < 58)  curve_at = fc >>> 2;
                else if (distance < 104) curve_at = fc >>> 1;
                else                     curve_at = fc;
            end
        end
    endfunction

    function [5:0] jump_height;
        input [5:0] timer;
        begin
            if (timer == 0)       jump_height = 0;
            else if (timer > 36)  jump_height = 7;
            else if (timer > 30)  jump_height = 18;
            else if (timer > 24)  jump_height = 29;
            else if (timer > 18)  jump_height = 36;
            else if (timer > 12)  jump_height = 30;
            else if (timer > 6)   jump_height = 19;
            else                  jump_height = 7;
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
                ":": glyph={5'b00000,5'b00100,5'b00100,5'b00000,5'b00100,5'b00100,5'b00000};
                "-": glyph={5'b00000,5'b00000,5'b00000,5'b11111,5'b00000,5'b00000,5'b00000};
                "/": glyph={5'b00001,5'b00010,5'b00010,5'b00100,5'b01000,5'b01000,5'b10000};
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
                4'd0: case (index) // LAST SIGNAL
                    0:message_char="L";1:message_char="A";2:message_char="S";3:message_char="T";
                    5:message_char="S";6:message_char="I";7:message_char="G";8:message_char="N";
                    9:message_char="A";10:message_char="L"; default:message_char=" "; endcase
                4'd1: case (index) // NIGHT MAINTENANCE
                    0:message_char="N";1:message_char="I";2:message_char="G";3:message_char="H";
                    4:message_char="T";6:message_char="M";7:message_char="A";8:message_char="I";
                    9:message_char="N";10:message_char="T";11:message_char="E";12:message_char="N";
                    13:message_char="A";14:message_char="N";15:message_char="C";16:message_char="E";
                    default:message_char=" "; endcase
                4'd2: case (index) // LEFT ACTION RIGHT
                    0:message_char="L";1:message_char="E";2:message_char="F";3:message_char="T";
                    5:message_char="A";6:message_char="C";7:message_char="T";8:message_char="I";
                    9:message_char="O";10:message_char="N";12:message_char="R";13:message_char="I";
                    14:message_char="G";15:message_char="H";16:message_char="T";
                    default:message_char=" "; endcase
                4'd3: case (index) // PRESS ACTION
                    0:message_char="P";1:message_char="R";2:message_char="E";3:message_char="S";
                    4:message_char="S";6:message_char="A";7:message_char="C";8:message_char="T";
                    9:message_char="I";10:message_char="O";11:message_char="N";
                    default:message_char=" "; endcase
                4'd4: case (index) // SCORE
                    0:message_char="S";1:message_char="C";2:message_char="O";3:message_char="R";
                    4:message_char="E"; default:message_char=" "; endcase
                4'd5: case (index) // BEST
                    0:message_char="B";1:message_char="E";2:message_char="S";3:message_char="T";
                    default:message_char=" "; endcase
                4'd6: case (index) // JUMP
                    0:message_char="J";1:message_char="U";2:message_char="M";3:message_char="P";
                    default:message_char=" "; endcase
                4'd7: case (index) // SWITCH
                    0:message_char="S";1:message_char="W";2:message_char="I";3:message_char="T";
                    4:message_char="C";5:message_char="H"; default:message_char=" "; endcase
                4'd8: case (index) // LINK
                    0:message_char="L";1:message_char="I";2:message_char="N";3:message_char="K";
                    default:message_char=" "; endcase
                4'd9: case (index) // PAUSED
                    0:message_char="P";1:message_char="A";2:message_char="U";3:message_char="S";
                    4:message_char="E";5:message_char="D"; default:message_char=" "; endcase
                4'd10: case (index) // SIGNAL LOST
                    0:message_char="S";1:message_char="I";2:message_char="G";3:message_char="N";
                    4:message_char="A";5:message_char="L";7:message_char="L";8:message_char="O";
                    9:message_char="S";10:message_char="T"; default:message_char=" "; endcase
                4'd11: case (index) // LINE RESTORED
                    0:message_char="L";1:message_char="I";2:message_char="N";3:message_char="E";
                    5:message_char="R";6:message_char="E";7:message_char="S";8:message_char="T";
                    9:message_char="O";10:message_char="R";11:message_char="E";12:message_char="D";
                    default:message_char=" "; endcase
                4'd12: case (index) // ACTION TO RETRY
                    0:message_char="A";1:message_char="C";2:message_char="T";3:message_char="I";
                    4:message_char="O";5:message_char="N";7:message_char="T";8:message_char="O";
                    10:message_char="R";11:message_char="E";12:message_char="T";13:message_char="R";
                    14:message_char="Y"; default:message_char=" "; endcase
                4'd13: case (index) // RELAY
                    0:message_char="R";1:message_char="E";2:message_char="L";3:message_char="A";
                    4:message_char="Y"; default:message_char=" "; endcase
                default: message_char = " ";
            endcase
        end
    endfunction

    function [7:0] hex_char;
        input [3:0] nibble;
        begin
            if (nibble < 10) hex_char = "0" + nibble;
            else hex_char = "A" + (nibble - 10);
        end
    endfunction

    function [3:0] hex_at;
        input [15:0] value;
        input [1:0] index;
        begin
            case (index)
                2'd0: hex_at = value[15:12];
                2'd1: hex_at = value[11:8];
                2'd2: hex_at = value[7:4];
                default: hex_at = value[3:0];
            endcase
        end
    endfunction

    // Blanking-time nearest-row selector.
    reg [7:0] scan_target_y;
    reg [7:0] scan_best_y;
    reg       scan_next_valid;
    reg [7:0] scan_next_depth, scan_next_y, scan_next_spread;
    reg [3:0] scan_next_scale;
    reg [2:0] scan_next_obstacle, scan_next_pickup;
    reg [1:0] scan_next_kind;
    reg       scan_next_switched;
    reg [2:0] scan_next_slot;

    reg       line_valid;
    reg [7:0] line_depth, line_y, line_spread;
    reg [3:0] line_scale;
    reg [2:0] line_obstacle, line_pickup;
    reg [1:0] line_kind;
    reg       line_switched;
    reg [2:0] line_slot;

    integer scan_index;
    integer scan_y_value, scan_scale_value;
    integer scan_top_value, scan_bottom_value;

    // The road geometry is also prepared in blanking so the active-pixel path
    // uses only compares against registered edges.
    reg [7:0] road_target_y, road_row_work, road_half_work, road_lane_work;
    reg signed [9:0] road_center_work;
    reg [3:0] road_edge_work;
    reg       line_road_active;
    reg [7:0] line_road_row, line_half;
    reg [3:0] line_edge;
    reg signed [9:0] line_center;
    reg signed [9:0] line_left, line_right;
    reg signed [9:0] line_lane_left, line_lane_right;
    reg signed [9:0] line_outer_left, line_outer_right;

    always @(posedge clk) begin
        if (!resetn) begin
            scan_target_y <= 0;
            scan_best_y <= 0;
            scan_next_valid <= 0;
            line_valid <= 0;
            line_depth <= 0;
            line_y <= `LS_HORIZON;
            line_spread <= 8;
            line_scale <= 1;
            line_obstacle <= 0;
            line_pickup <= 0;
            line_kind <= `LS_KIND_BLOCK;
            line_switched <= 0;
            line_slot <= 0;
            road_target_y <= 0;
            road_row_work <= 0;
            road_half_work <= 14;
            road_lane_work <= 4;
            road_center_work <= 160;
            road_edge_work <= 1;
            line_road_active <= 0;
            line_road_row <= 0;
            line_half <= 14;
            line_edge <= 1;
            line_center <= 160;
            line_left <= 146;
            line_right <= 174;
            line_lane_left <= 156;
            line_lane_right <= 164;
            line_outer_left <= 145;
            line_outer_right <= 175;
        end else if (pixel_x == 640) begin
            scan_target_y <= (pixel_y == 524) ? 8'd0 : (pixel_y + 1'b1) >> 1;
            scan_best_y <= 0;
            scan_next_valid <= 0;
        end else if ((pixel_x >= 641) && (pixel_x < 641 + ROWS)) begin
            scan_index = pixel_x - 641;
            scan_y_value = row_y_bus[scan_index*8 +: 8];
            scan_scale_value = row_scale_bus[scan_index*4 +: 4];
            scan_top_value = scan_y_value - (scan_scale_value << 3) -
                             (scan_scale_value << 1) - 4;
            scan_bottom_value = scan_y_value + (scan_scale_value << 1) + 3;
            if (row_valid_bus[scan_index] &&
                (scan_target_y >= scan_top_value) &&
                (scan_target_y <= scan_bottom_value) &&
                (scan_y_value >= scan_best_y)) begin
                scan_best_y <= scan_y_value;
                scan_next_valid <= 1'b1;
                scan_next_depth <= row_depth_bus[scan_index*8 +: 8];
                scan_next_y <= scan_y_value[7:0];
                scan_next_spread <= row_spread_bus[scan_index*8 +: 8];
                scan_next_scale <= scan_scale_value[3:0];
                scan_next_obstacle <= row_obstacle_bus[scan_index*3 +: 3];
                scan_next_pickup <= row_pickup_bus[scan_index*3 +: 3];
                scan_next_kind <= row_kind_bus[scan_index*2 +: 2];
                scan_next_switched <= row_switched_bus[scan_index];
                scan_next_slot <= scan_index[2:0];
            end
        end else if (pixel_x == 650) begin
            line_valid <= scan_next_valid;
            line_depth <= scan_next_depth;
            line_y <= scan_next_y;
            line_spread <= scan_next_spread;
            line_scale <= (scan_next_scale == 0) ? 1 : scan_next_scale;
            line_obstacle <= scan_next_obstacle;
            line_pickup <= scan_next_pickup;
            line_kind <= scan_next_kind;
            line_switched <= scan_next_switched;
            line_slot <= scan_next_slot;
        end else if (pixel_x == 660) begin
            road_target_y <= (pixel_y == 524) ? 8'd0 : (pixel_y + 1'b1) >> 1;
        end else if (pixel_x == 661) begin
            line_road_active <= (road_target_y >= `LS_HORIZON) && (road_target_y < 240);
            road_row_work <= (road_target_y >= `LS_HORIZON) ? road_target_y - `LS_HORIZON : 0;
            road_center_work <= 10'sd160 + curve_at(road_target_y, curve);
        end else if (pixel_x == 662) begin
            road_half_work <= 8'd14 + road_row_work - (road_row_work >> 3);
            road_edge_work <= 1 + (road_row_work >> 5);
        end else if (pixel_x == 663) begin
            road_lane_work <= (road_half_work >> 2) + (road_half_work >> 4);
        end else if (pixel_x == 664) begin
            line_road_row <= road_row_work;
            line_half <= road_half_work;
            line_edge <= road_edge_work;
            line_center <= road_center_work;
            line_left <= road_center_work - road_half_work;
            line_right <= road_center_work + road_half_work;
            line_lane_left <= road_center_work - road_lane_work;
            line_lane_right <= road_center_work + road_lane_work;
            line_outer_left <= road_center_work - road_half_work - road_edge_work;
            line_outer_right <= road_center_work + road_half_work + road_edge_work;
        end
    end

    reg [3:0] world_color;
    integer wall_band;
    always @* begin
        world_color = 4'h1;
        wall_band = (source_ly + (scroll >> 3)) & 5'h1F;

        // A single dark tunnel composition: steel ceiling, cyan vanishing
        // signal, and sparse amber maintenance lights.
        if (source_ly < 26) world_color = 4'h0;
        else if (source_ly < `LS_HORIZON) world_color = 4'h2;
        else world_color = 4'h1;
        if ((source_ly < `LS_HORIZON) && (wall_band < 2))
            world_color = 4'h3;
        if ((source_ly >= 34) && (source_ly < 61) &&
            ((((source_lx + (scroll >> 4)) & 6'h3F) < 3) ||
             (((source_lx - (scroll >> 4)) & 6'h3F) > 60)))
            world_color = source_lx[6] ? 4'h8 : 4'h3;
        if ((source_ly >= 44) && (source_ly < 49) &&
            (((source_lx + (scroll >> 2)) & 6'h3F) < 8))
            world_color = 4'hB;

        // Far relay beacon at the vanishing point.
        if ((source_lx >= 153) && (source_lx <= 167) &&
            (source_ly >= 48) && (source_ly <= 69))
            world_color = 4'h0;
        if ((source_lx >= 157) && (source_lx <= 163) &&
            (source_ly >= 52) && (source_ly <= 64))
            world_color = (run_frames[4] ^ projection_chorus) ? 4'h9 : 4'h8;
        if (((source_lx == 160) || (source_ly == 58)) &&
            (source_lx >= 151) && (source_lx <= 169) &&
            (source_ly >= 49) && (source_ly <= 67))
            world_color = 4'h9;

        if (line_road_active) begin
            if (($signed({1'b0, source_lx}) >= line_left) &&
                ($signed({1'b0, source_lx}) <= line_right)) begin
                world_color = line_road_row[3] ? 4'h4 : 4'h5;
                // Perspective sleepers and two lane rails.
                if ((line_road_row > 18) &&
                    (((scroll + source_ly + (source_ly << 1)) & 6'h3F) <
                     (1 + (line_road_row >> 5))))
                    world_color = 4'h6;
                if ((($signed({1'b0, source_lx}) >= line_lane_left) &&
                     ($signed({1'b0, source_lx}) < line_lane_left + line_edge)) ||
                    (($signed({1'b0, source_lx}) >= line_lane_right) &&
                     ($signed({1'b0, source_lx}) < line_lane_right + line_edge)))
                    world_color = ((scroll + source_ly) & 5'h10) ? 4'h7 : 4'hB;
            end
            if ((($signed({1'b0, source_lx}) >= line_outer_left) &&
                 ($signed({1'b0, source_lx}) < line_left)) ||
                (($signed({1'b0, source_lx}) > line_right) &&
                 ($signed({1'b0, source_lx}) <= line_outer_right)))
                world_color = line_road_row[3] ? 4'h9 : 4'h8;
        end
    end

    reg [3:0] stage1_color;
    reg [8:0] stage1_lx;
    reg [7:0] stage1_ly;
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

    // Stage 2: selected row and procedural MUX character.
    reg [3:0] scene_color_next;
    reg [3:0] stage2_color;
    reg [8:0] stage2_lx;
    reg [7:0] stage2_ly;
    integer lane_index;
    integer object_x, object_y, object_scale, object_spread;
    integer dx, dy, pickup_y;
    integer player_x, player_y;
    integer relay_left, relay_right, relay_top;
    reg line_highlight;

    always @* begin
        scene_color_next = stage1_color;
        object_x = 160;
        object_y = line_y;
        object_scale = line_scale;
        object_spread = line_spread;
        dx = 0;
        dy = 0;
        pickup_y = object_y - (object_scale << 2) - object_scale;
        relay_left = 160 - object_spread - (object_scale << 2);
        relay_right = 160 + object_spread + (object_scale << 2);
        relay_top = object_y - (object_scale << 3) - (object_scale << 1);
        line_highlight = line_valid && (line_slot == prompt_slot) &&
                         (prompt_kind == `LS_PROMPT_SWITCH);

        if (line_valid && (object_y < 231)) begin
            // Relay arch spans all lanes but still belongs to the one selected
            // row, so no extra per-pixel depth sorter is needed.
            if (line_kind == `LS_KIND_RELAY) begin
                if (((stage1_lx >= relay_left) &&
                     (stage1_lx < relay_left + object_scale + 1) &&
                     (stage1_ly >= relay_top) && (stage1_ly <= object_y)) ||
                    ((stage1_lx <= relay_right) &&
                     (stage1_lx > relay_right - object_scale - 1) &&
                     (stage1_ly >= relay_top) && (stage1_ly <= object_y)) ||
                    ((stage1_lx >= relay_left) && (stage1_lx <= relay_right) &&
                     (stage1_ly >= relay_top) &&
                     (stage1_ly < relay_top + object_scale + 1)))
                    scene_color_next = line_depth[5] ? 4'h8 : 4'h9;
            end

            for (lane_index = 0; lane_index < 3; lane_index = lane_index + 1) begin
                if (lane_index == 0)
                    object_x = 160 + curve_at(line_y, curve) - object_spread;
                else if (lane_index == 2)
                    object_x = 160 + curve_at(line_y, curve) + object_spread;
                else
                    object_x = 160 + curve_at(line_y, curve);
                dx = (stage1_lx > object_x) ? stage1_lx - object_x : object_x - stage1_lx;
                dy = (stage1_ly > pickup_y) ? stage1_ly - pickup_y : pickup_y - stage1_ly;

                // Signal cells are small bright diamonds floating above the rail.
                if (line_pickup[lane_index] &&
                    ((dx + dy) <= (object_scale << 1) + object_scale + 1))
                    scene_color_next = (dx + dy <= object_scale + 1) ? 4'hA : 4'h9;

                if (line_obstacle[lane_index]) begin
                    case (line_kind)
                        `LS_KIND_JUMP: begin
                            // Low striped maintenance barrier.
                            if ((dx <= (object_scale << 2) + object_scale) &&
                                (stage1_ly >= object_y - (object_scale << 1) - object_scale) &&
                                (stage1_ly <= object_y + object_scale))
                                scene_color_next = ((dx + stage1_ly) &
                                                    (object_scale << 1)) ? 4'hB : 4'hC;
                            if ((dx >= (object_scale << 2)) &&
                                (dx <= (object_scale << 2) + object_scale) &&
                                (stage1_ly > object_y))
                                scene_color_next = 4'h6;
                        end
                        `LS_KIND_SWITCH: begin
                            // A switch row keeps compact blockers and adds a
                            // direction chevron above the selected rail.
                            if ((dx <= (object_scale << 2)) &&
                                (stage1_ly >= object_y - (object_scale << 2)) &&
                                (stage1_ly <= object_y + object_scale))
                                scene_color_next = line_switched ? 4'h8 : 4'h5;
                            if ((dy <= object_scale) &&
                                (((line_switched || run_frames[3]) &&
                                  (stage1_lx >= object_x)) ||
                                 ((!line_switched && !run_frames[3]) &&
                                  (stage1_lx <= object_x))))
                                scene_color_next = line_highlight ? 4'hA : 4'hE;
                        end
                        default: begin
                            // Full-height maintenance cart.
                            if ((dx <= (object_scale << 2) + object_scale) &&
                                (stage1_ly >= object_y - (object_scale << 3)) &&
                                (stage1_ly <= object_y + object_scale)) begin
                                scene_color_next = 4'h5;
                                if ((stage1_ly < object_y - (object_scale << 2) - object_scale) ||
                                    (dx < object_scale))
                                    scene_color_next = 4'hB;
                            end
                            if ((stage1_ly >= object_y - (object_scale << 2)) &&
                                (stage1_ly <= object_y - (object_scale << 1)) &&
                                (dx <= (object_scale << 1)))
                                scene_color_next = 4'hD;
                        end
                    endcase
                end
            end

            // Thin cyan brackets make the context row unmistakable without a
            // translucent overlay or another object plane.
            if (line_highlight &&
                (stage1_lx >= 160 + curve_at(line_y, curve) - object_spread - 8) &&
                (stage1_lx <= 160 + curve_at(line_y, curve) + object_spread + 8) &&
                ((stage1_ly == object_y - (object_scale << 3) - 3) ||
                 (stage1_ly == object_y + object_scale + 2)))
                scene_color_next = action_flash[1] ? 4'hA : 4'h9;
        end

        // MUX sits close to the viewer.  Its white head, cyan visor and amber
        // maintenance board remain readable over every track color.
        player_x = (player_lane == 0) ? 9'd66 :
                   (player_lane == 2) ? 9'd254 : 9'd160;
        player_x = player_x + curve_at(8'd210, curve);
        player_y = 212 - jump_height(jump_timer);
        dx = (stage1_lx > player_x) ? stage1_lx - player_x : player_x - stage1_lx;

        if ((state != `LS_STATE_TITLE) &&
            (stage1_ly >= 214) && (stage1_ly <= 218) && (dx <= 15))
            scene_color_next = 4'h0;

        if ((state != `LS_STATE_TITLE) &&
            !((invuln_timer != 0) && invuln_timer[1])) begin
            // magnetic board
            if ((stage1_lx >= player_x - 14) && (stage1_lx <= player_x + 14) &&
                (stage1_ly >= player_y + 1) && (stage1_ly <= player_y + 4))
                scene_color_next = action_flash[0] ? 4'hA : 4'hB;
            if ((stage1_lx >= player_x - 10) && (stage1_lx <= player_x + 10) &&
                (stage1_ly == player_y + 5))
                scene_color_next = 4'h9;
            // torso and shoulder blocks
            if ((stage1_lx >= player_x - 8) && (stage1_lx <= player_x + 8) &&
                (stage1_ly >= player_y - 15) && (stage1_ly <= player_y))
                scene_color_next = hit_flash[1] ? 4'hD : 4'h6;
            if ((stage1_lx >= player_x - 11) && (stage1_lx <= player_x + 11) &&
                (stage1_ly >= player_y - 13) && (stage1_ly <= player_y - 9))
                scene_color_next = 4'h3;
            // head and visor
            if ((stage1_lx >= player_x - 6) && (stage1_lx <= player_x + 6) &&
                (stage1_ly >= player_y - 25) && (stage1_ly < player_y - 15))
                scene_color_next = 4'hA;
            if ((stage1_lx >= player_x - 5) && (stage1_lx <= player_x + 5) &&
                (stage1_ly >= player_y - 22) && (stage1_ly <= player_y - 19))
                scene_color_next = hit_flash[1] ? 4'hD : 4'h9;
            if ((stage1_lx == player_x) &&
                (stage1_ly >= player_y - 22) && (stage1_ly <= player_y - 19))
                scene_color_next = 4'h0;
            // alternating stabilizer legs imply running without sprite ROM.
            if ((stage1_ly >= player_y - 1) && (stage1_ly <= player_y + 3) &&
                (((run_frames[2] == 0) &&
                  ((stage1_lx >= player_x - 8) && (stage1_lx <= player_x - 3))) ||
                 ((run_frames[2] == 1) &&
                  ((stage1_lx >= player_x + 3) && (stage1_lx <= player_x + 8)))))
                scene_color_next = 4'hA;
        end

        if ((action_flash != 0) &&
            (((dx == 18) && (stage1_ly >= player_y - 18) && (stage1_ly <= player_y + 4)) ||
             ((stage1_ly == player_y - 29) && (dx <= 18))))
            scene_color_next = 4'h9;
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

    // Stage 3: sparse HUD, state overlays, and glyph metadata.
    reg [3:0] color_next;
    reg       text_active;
    reg [3:0] text_color;
    reg [7:0] text_char;
    reg [2:0] glyph_x, glyph_y;
    integer text_offset, text_index;

    reg [3:0] stage3_color, stage3_text_color;
    reg       stage3_text_active;
    reg [7:0] stage3_text_char;
    reg [2:0] stage3_glyph_x, stage3_glyph_y;

    always @* begin
        color_next = stage2_color;
        text_active = 1'b0;
        text_color = 4'hA;
        text_char = " ";
        glyph_x = 0;
        glyph_y = 0;
        text_offset = 0;
        text_index = 0;

        if (state == `LS_STATE_TITLE) begin
            // Poster-like title rather than a stack of panels.
            if ((stage2_ly >= 34) && (stage2_ly < 38)) color_next = 4'h9;
            if ((stage2_ly >= 40) && (stage2_ly < 54) &&
                (stage2_lx >= 72) && (stage2_lx < 248)) begin
                text_offset = stage2_lx - 72;
                text_index = text_offset >> 4;
                glyph_x = (text_offset >> 1) & 7;
                glyph_y = (stage2_ly - 40) >> 1;
                text_char = message_char(0, text_index);
                text_color = 4'hA;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 62) && (stage2_ly < 69) &&
                (stage2_lx >= 92) && (stage2_lx < 228)) begin
                text_offset = stage2_lx - 92;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 62;
                text_char = message_char(1, text_index);
                text_color = 4'h9;
                text_active = 1'b1;
            end
            if ((stage2_lx >= 150) && (stage2_lx <= 170) &&
                (stage2_ly >= 91) && (stage2_ly <= 130)) begin
                if ((stage2_lx == 150) || (stage2_lx == 170) ||
                    (stage2_ly == 91) || (stage2_ly == 130))
                    color_next = run_frames[4] ? 4'h9 : 4'h8;
                if ((stage2_lx >= 155) && (stage2_lx <= 165) &&
                    (stage2_ly >= 101) && (stage2_ly <= 112))
                    color_next = 4'hA;
                if ((stage2_lx >= 157) && (stage2_lx <= 163) &&
                    (stage2_ly >= 105) && (stage2_ly <= 108))
                    color_next = 4'h9;
            end
            if ((stage2_ly >= 151) && (stage2_ly < 158) &&
                (stage2_lx >= 92) && (stage2_lx < 228)) begin
                text_offset = stage2_lx - 92;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 151;
                text_char = message_char(2, text_index);
                text_color = 4'h7;
                text_active = 1'b1;
            end
            if (!run_frames[5] &&
                (stage2_ly >= 179) && (stage2_ly < 186) &&
                (stage2_lx >= 112) && (stage2_lx < 208)) begin
                text_offset = stage2_lx - 112;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 179;
                text_char = message_char(3, text_index);
                text_color = 4'hB;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 218) && (stage2_ly < 225) &&
                (stage2_lx >= 112) && (stage2_lx < 144)) begin
                text_offset = stage2_lx - 112;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 218;
                text_char = message_char(5, text_index);
                text_color = 4'h7;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 218) && (stage2_ly < 225) &&
                (stage2_lx >= 152) && (stage2_lx < 184)) begin
                text_offset = stage2_lx - 152;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 218;
                text_char = hex_char(hex_at(high_score[15:0], text_index[1:0]));
                text_color = 4'h7;
                text_active = 1'b1;
            end
        end else begin
            // One narrow operational HUD. Scores are hexadecimal in graybox;
            // a sequential decimal formatter may replace this after P&R.
            if (stage2_ly < 16) color_next = 4'h0;
            if ((stage2_ly >= 4) && (stage2_ly < 11) &&
                (stage2_lx >= 8) && (stage2_lx < 48)) begin
                text_offset = stage2_lx - 8;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 4;
                if (text_index < 5) text_char = message_char(4, text_index);
                text_color = 4'h7;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 4) && (stage2_ly < 11) &&
                (stage2_lx >= 56) && (stage2_lx < 88)) begin
                text_offset = stage2_lx - 56;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 4;
                text_char = hex_char(hex_at(score[15:0], text_index[1:0]));
                text_color = 4'hA;
                text_active = 1'b1;
            end
            // Three cyan relay cells.
            if ((stage2_ly >= 5) && (stage2_ly < 12) &&
                (stage2_lx >= 230) && (stage2_lx < 257)) begin
                text_offset = stage2_lx - 230;
                if (text_offset[2:0] < 6)
                    color_next = (relay_count > text_offset[4:3]) ? 4'h9 : 4'h3;
            end
            // Three health cells, right aligned.
            if ((stage2_ly >= 5) && (stage2_ly < 12) &&
                (stage2_lx >= 286) && (stage2_lx < 313)) begin
                text_offset = stage2_lx - 286;
                if (text_offset[2:0] < 6)
                    color_next = (health > text_offset[4:3]) ? 4'hB : 4'hF;
            end

            if ((prompt_kind != `LS_PROMPT_NONE) &&
                (stage2_ly >= 23) && (stage2_ly < 30) &&
                (stage2_lx >= 132) && (stage2_lx < 188)) begin
                text_offset = stage2_lx - 132;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 23;
                case (prompt_kind)
                    `LS_PROMPT_JUMP:   text_char = message_char(6, text_index);
                    `LS_PROMPT_SWITCH: text_char = message_char(7, text_index);
                    default:           text_char = message_char(8, text_index);
                endcase
                text_color = (prompt_kind == `LS_PROMPT_SWITCH) ? 4'hE : 4'hB;
                text_active = 1'b1;
            end
        end

        if (state == `LS_STATE_PAUSE) begin
            if ((stage2_ly >= 94) && (stage2_ly < 140)) color_next = 4'h0;
            if ((stage2_ly >= 107) && (stage2_ly < 121) &&
                (stage2_lx >= 112) && (stage2_lx < 208)) begin
                text_offset = stage2_lx - 112;
                text_index = text_offset >> 4;
                glyph_x = (text_offset >> 1) & 7;
                glyph_y = (stage2_ly - 107) >> 1;
                text_char = message_char(9, text_index);
                text_color = 4'hA;
                text_active = 1'b1;
            end
        end

        if (state == `LS_STATE_RESULT) begin
            if ((stage2_ly >= 59) && (stage2_ly < 171)) color_next = 4'h0;
            if ((stage2_ly >= 73) && (stage2_ly < 80) &&
                (stage2_lx >= 108) && (stage2_lx < 212)) begin
                text_offset = stage2_lx - 108;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 73;
                text_char = (relay_count == 3) ? message_char(11, text_index) :
                                                 message_char(10, text_index);
                text_color = (relay_count == 3) ? 4'h9 : 4'hD;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 103) && (stage2_ly < 110) &&
                (stage2_lx >= 112) && (stage2_lx < 152)) begin
                text_offset = stage2_lx - 112;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 103;
                text_char = message_char(4, text_index);
                text_color = 4'h7;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 103) && (stage2_ly < 110) &&
                (stage2_lx >= 160) && (stage2_lx < 192)) begin
                text_offset = stage2_lx - 160;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 103;
                text_char = hex_char(hex_at(score[15:0], text_index[1:0]));
                text_color = 4'hA;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 119) && (stage2_ly < 126) &&
                (stage2_lx >= 120) && (stage2_lx < 152)) begin
                text_offset = stage2_lx - 120;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 119;
                text_char = message_char(5, text_index);
                text_color = 4'h7;
                text_active = 1'b1;
            end
            if ((stage2_ly >= 119) && (stage2_ly < 126) &&
                (stage2_lx >= 160) && (stage2_lx < 192)) begin
                text_offset = stage2_lx - 160;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 119;
                text_char = hex_char(hex_at(high_score[15:0], text_index[1:0]));
                text_color = 4'hB;
                text_active = 1'b1;
            end
            if (!run_frames[5] &&
                (stage2_ly >= 147) && (stage2_ly < 154) &&
                (stage2_lx >= 100) && (stage2_lx < 220)) begin
                text_offset = stage2_lx - 100;
                text_index = text_offset >> 3;
                glyph_x = text_offset[2:0];
                glyph_y = stage2_ly - 147;
                text_char = message_char(12, text_index);
                text_color = 4'hB;
                text_active = 1'b1;
            end
        end

        // Hit feedback uses a restrained fault-red frame; successful context
        // actions send a sparse cyan scan across the tunnel.
        if ((hit_flash != 0) && hit_flash[1] &&
            ((stage2_lx < 3) || (stage2_lx > 316) ||
             (stage2_ly < 3) || (stage2_ly > 236)))
            color_next = 4'hD;
        if ((action_flash != 0) &&
            ((stage2_ly + action_flash) == (run_frames[7:0] & 8'h7F)) &&
            (stage2_ly > 31))
            color_next = 4'h9;
    end

    always @(posedge clk) begin
        if (!resetn) begin
            stage3_color <= 4'h0;
            stage3_text_active <= 1'b0;
            stage3_text_color <= 4'hA;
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
        if (stage3_text_active &&
            font_pixel(stage3_text_char, stage3_glyph_x, stage3_glyph_y))
            final_color = stage3_text_color;
    end

    always @(posedge clk) begin
        if (!resetn) rgb <= palette(4'h0);
        else rgb <= palette(final_color);
    end
endmodule

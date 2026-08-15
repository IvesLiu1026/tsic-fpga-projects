`timescale 1ns/1ps
`include "bit_nut_defs.vh"

// Procedural 320x240 renderer, doubled by nearest-neighbour to 640x480.
// No framebuffer is used: every RGB pixel is calculated while the HDMI beam
// scans.  This keeps the Tang Nano 4K BSRAM budget available for later art.
module bit_nut_renderer (
    input  wire        clk,
    input  wire        resetn,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire        de,
    input  wire [1:0]  mode,
    input  wire [8:0]  player_x,
    input  wire [7:0]  player_y,
    input  wire [1:0]  jump_stage,
    input  wire        player_falling,
    input  wire [1:0]  hp,
    input  wire [6:0]  risk,
    input  wire        shield,
    input  wire [8:0]  flight_timer,
    input  wire [8:0]  magnet_timer,
    input  wire [8:0]  clone_timer,
    input  wire [8:0]  ghost_timer,
    input  wire [8:0]  double_timer,
    input  wire [8:0]  mirror_timer,
    input  wire [8:0]  invert_timer,
    input  wire [6:0]  inv_timer,
    input  wire [19:0] unbanked,
    input  wire [23:0] total_bcd,
    input  wire [23:0] banked_bcd,
    input  wire [7:0]  seconds_bcd,
    input  wire [31:0] frame_counter,
    input  wire [3:0]  last_pickup,
    input  wire        last_pickup_valid,
    input  wire [4:0]  hit_flash,
    input  wire [7:0]  slot_valid,
    input  wire [71:0] slot_x_packed,
    input  wire [63:0] slot_y_packed,
    input  wire [31:0] slot_type_packed,
    input  wire [7:0]  slot_scattered,
    input  wire        obstacle_active,
    input  wire [8:0]  obstacle_x,
    input  wire [1:0]  obstacle_type,
    input  wire        terrain_active,
    input  wire [9:0]  terrain_x,
    input  wire [9:0]  terrain_left,
    input  wire [1:0]  terrain_type,
    output reg         sprite_squirrel_hit,
    output reg  [12:0] sprite_squirrel_address,
    output reg         sprite_squirrel_clone,
    output reg         sprite_squirrel_flash,
    output reg         sprite_item_hit,
    output reg  [11:0] sprite_item_address,
    output reg         sprite_item_flash,
    output reg         sprite_obstacle_hit,
    output reg  [11:0] sprite_obstacle_address,
    output reg  [3:0]  rgb
);
    // The large priority painter carries only four palette bits. RGB expansion
    // is isolated in a later registered video-core stage.
    localparam [3:0] C_INK       = 4'h0;
    localparam [3:0] C_SHADOW    = 4'h1;
    localparam [3:0] C_SKY       = 4'h2;
    localparam [3:0] C_CYAN      = 4'h3;
    localparam [3:0] C_MINT      = 4'h4;
    localparam [3:0] C_GOLD      = 4'h5;
    localparam [3:0] C_ORANGE    = 4'h6;
    localparam [3:0] C_RED       = 4'h7;
    localparam [3:0] C_CREAM     = 4'h8;
    localparam [3:0] C_BROWN     = 4'h9;
    localparam [3:0] C_DARKBROWN = 4'hA;
    localparam [3:0] C_STEEL     = 4'hB;
    localparam [3:0] C_WHITE     = 4'hC;
    localparam [3:0] C_GLITCH    = 4'hD;
    localparam [3:0] C_GREEN     = 4'hE;
    localparam [3:0] C_FOREST_1  = 4'hF;
    localparam [3:0] C_FOREST_2  = 4'h1;

    wire [8:0] logical_x_raw = pixel_x[9:1];
    wire [8:0] logical_y_wide_raw = pixel_y[9:1];
    wire high_risk = risk[6] && risk[5];
    reg [8:0] logical_x;
    reg [7:0] logical_y;
    reg [8:0] world_x;
    reg       paint_de;

    // Mirror subtraction is shared by the whole scene.  Registering it once
    // prevents mirror_timer from feeding every painter comparison in the same
    // pixel-clock path.  bit_nut_video_core delays sync metadata by the same
    // extra cycle.
    always @(posedge clk) begin
        if (!resetn) begin
            logical_x <= 9'd0;
            logical_y <= 8'd0;
            world_x <= 9'd0;
            paint_de <= 1'b0;
        end else begin
            logical_x <= logical_x_raw;
            logical_y <= logical_y_wide_raw[7:0];
            world_x <= (mirror_timer != 0) ?
                       (9'd319 - logical_x_raw) : logical_x_raw;
            paint_de <= de;
        end
    end

    function [3:0] item_color;
        input [3:0] kind;
        begin
            case (kind)
                `BN_ITEM_COIN:   item_color = C_GOLD;
                `BN_ITEM_GOLD:   item_color = C_ORANGE;
                `BN_ITEM_SHIELD: item_color = C_CYAN;
                `BN_ITEM_FLIGHT: item_color = C_MINT;
                `BN_ITEM_MAGNET: item_color = C_CYAN;
                `BN_ITEM_HEAL:   item_color = C_MINT;
                `BN_ITEM_CLONE:  item_color = C_GLITCH;
                `BN_ITEM_GHOST:  item_color = C_CYAN;
                `BN_ITEM_DOUBLE: item_color = C_GOLD;
                `BN_ITEM_PLUS:   item_color = C_GREEN;
                `BN_ITEM_MINUS:  item_color = C_RED;
                `BN_ITEM_MIRROR: item_color = C_GLITCH;
                `BN_ITEM_INVERT: item_color = C_RED;
                default:         item_color = C_WHITE;
            endcase
        end
    endfunction

    function [5:0] obstacle_height_for;
        input [1:0] kind;
        begin
            case (kind)
                2'd0: obstacle_height_for = 6'd18;
                2'd1: obstacle_height_for = 6'd12;
                2'd2: obstacle_height_for = 6'd30;
                default: obstacle_height_for = 6'd14;
            endcase
        end
    endfunction

    function [4:0] obstacle_width_for;
        input [1:0] kind;
        begin
            case (kind)
                2'd0: obstacle_width_for = 5'd18;
                2'd1: obstacle_width_for = 5'd20;
                2'd2: obstacle_width_for = 5'd14;
                default: obstacle_width_for = 5'd28;
            endcase
        end
    endfunction

    function [7:0] obstacle_y_for;
        input [1:0] kind;
        input inverted;
        reg [5:0] height;
        begin
            height = obstacle_height_for(kind);
            if (inverted)
                obstacle_y_for = `BN_CEILING_Y + `BN_PLAYER_H - 8'd2;
            else if (kind == 2'd3)
                obstacle_y_for = 8'd148;
            else
                obstacle_y_for =
                    `BN_GROUND_Y + `BN_PLAYER_H - height;
        end
    endfunction

    function [3:0] bcd_digit;
        input [23:0] bcd;
        input [2:0] index;
        begin
            case (index)
                3'd0: bcd_digit = bcd[23:20];
                3'd1: bcd_digit = bcd[19:16];
                3'd2: bcd_digit = bcd[15:12];
                3'd3: bcd_digit = bcd[11:8];
                3'd4: bcd_digit = bcd[7:4];
                default: bcd_digit = bcd[3:0];
            endcase
        end
    endfunction

    function [8:0] slot_x_at;
        input [71:0] value;
        input [2:0] index;
        begin
            case (index)
                0: slot_x_at = value[8:0];
                1: slot_x_at = value[17:9];
                2: slot_x_at = value[26:18];
                3: slot_x_at = value[35:27];
                4: slot_x_at = value[44:36];
                5: slot_x_at = value[53:45];
                6: slot_x_at = value[62:54];
                default: slot_x_at = value[71:63];
            endcase
        end
    endfunction

    function [7:0] slot_y_at;
        input [63:0] value;
        input [2:0] index;
        begin
            case (index)
                0: slot_y_at = value[7:0];
                1: slot_y_at = value[15:8];
                2: slot_y_at = value[23:16];
                3: slot_y_at = value[31:24];
                4: slot_y_at = value[39:32];
                5: slot_y_at = value[47:40];
                6: slot_y_at = value[55:48];
                default: slot_y_at = value[63:56];
            endcase
        end
    endfunction

    function [3:0] slot_type_at;
        input [31:0] value;
        input [2:0] index;
        begin
            case (index)
                0: slot_type_at = value[3:0];
                1: slot_type_at = value[7:4];
                2: slot_type_at = value[11:8];
                3: slot_type_at = value[15:12];
                4: slot_type_at = value[19:16];
                5: slot_type_at = value[23:20];
                6: slot_type_at = value[27:24];
                default: slot_type_at = value[31:28];
            endcase
        end
    endfunction

    function [2:0] digit_row;
        input [3:0] digit;
        input [2:0] row;
        begin
            case (digit)
                4'd0: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b101;
                    2: digit_row=3'b101; 3: digit_row=3'b101;
                    default: digit_row=3'b111; endcase
                4'd1: case (row)
                    0: digit_row=3'b010; 1: digit_row=3'b110;
                    2: digit_row=3'b010; 3: digit_row=3'b010;
                    default: digit_row=3'b111; endcase
                4'd2: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b001;
                    2: digit_row=3'b111; 3: digit_row=3'b100;
                    default: digit_row=3'b111; endcase
                4'd3: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b001;
                    2: digit_row=3'b111; 3: digit_row=3'b001;
                    default: digit_row=3'b111; endcase
                4'd4: case (row)
                    0: digit_row=3'b101; 1: digit_row=3'b101;
                    2: digit_row=3'b111; 3: digit_row=3'b001;
                    default: digit_row=3'b001; endcase
                4'd5: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b100;
                    2: digit_row=3'b111; 3: digit_row=3'b001;
                    default: digit_row=3'b111; endcase
                4'd6: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b100;
                    2: digit_row=3'b111; 3: digit_row=3'b101;
                    default: digit_row=3'b111; endcase
                4'd7: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b001;
                    2: digit_row=3'b010; 3: digit_row=3'b010;
                    default: digit_row=3'b010; endcase
                4'd8: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b101;
                    2: digit_row=3'b111; 3: digit_row=3'b101;
                    default: digit_row=3'b111; endcase
                default: case (row)
                    0: digit_row=3'b111; 1: digit_row=3'b101;
                    2: digit_row=3'b111; 3: digit_row=3'b001;
                    default: digit_row=3'b111; endcase
            endcase
        end
    endfunction

    function [2:0] glyph_row;
        input [7:0] ch;
        input [2:0] row;
        begin
            glyph_row = 3'b000;
            case (ch)
                "A": case(row) 0:glyph_row=3'b010;1:glyph_row=3'b101;
                     2:glyph_row=3'b111;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "B": case(row) 0:glyph_row=3'b110;1:glyph_row=3'b101;
                     2:glyph_row=3'b110;3:glyph_row=3'b101;
                     4:glyph_row=3'b110; default:glyph_row=0; endcase
                "C": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b100;
                     2:glyph_row=3'b100;3:glyph_row=3'b100;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "D": case(row) 0:glyph_row=3'b110;1:glyph_row=3'b101;
                     2:glyph_row=3'b101;3:glyph_row=3'b101;
                     4:glyph_row=3'b110; default:glyph_row=0; endcase
                "E": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b100;
                     2:glyph_row=3'b110;3:glyph_row=3'b100;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "F": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b100;
                     2:glyph_row=3'b110;3:glyph_row=3'b100;
                     4:glyph_row=3'b100; default:glyph_row=0; endcase
                "G": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b100;
                     2:glyph_row=3'b101;3:glyph_row=3'b101;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "H": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b111;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "I": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b010;
                     2:glyph_row=3'b010;3:glyph_row=3'b010;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "K": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b110;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "L": case(row) 0:glyph_row=3'b100;1:glyph_row=3'b100;
                     2:glyph_row=3'b100;3:glyph_row=3'b100;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "M": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b111;
                     2:glyph_row=3'b111;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "N": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b111;
                     2:glyph_row=3'b111;3:glyph_row=3'b111;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "O": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b101;
                     2:glyph_row=3'b101;3:glyph_row=3'b101;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "P": case(row) 0:glyph_row=3'b110;1:glyph_row=3'b101;
                     2:glyph_row=3'b110;3:glyph_row=3'b100;
                     4:glyph_row=3'b100; default:glyph_row=0; endcase
                "R": case(row) 0:glyph_row=3'b110;1:glyph_row=3'b101;
                     2:glyph_row=3'b110;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "S": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b100;
                     2:glyph_row=3'b111;3:glyph_row=3'b001;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "T": case(row) 0:glyph_row=3'b111;1:glyph_row=3'b010;
                     2:glyph_row=3'b010;3:glyph_row=3'b010;
                     4:glyph_row=3'b010; default:glyph_row=0; endcase
                "U": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b101;3:glyph_row=3'b101;
                     4:glyph_row=3'b111; default:glyph_row=0; endcase
                "V": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b101;3:glyph_row=3'b101;
                     4:glyph_row=3'b010; default:glyph_row=0; endcase
                "X": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b010;3:glyph_row=3'b101;
                     4:glyph_row=3'b101; default:glyph_row=0; endcase
                "Y": case(row) 0:glyph_row=3'b101;1:glyph_row=3'b101;
                     2:glyph_row=3'b010;3:glyph_row=3'b010;
                     4:glyph_row=3'b010; default:glyph_row=0; endcase
                default: glyph_row = 3'b000;
            endcase
        end
    endfunction

    function [7:0] title_char;
        input [3:0] index;
        begin
            case(index)
                0:title_char="B"; 1:title_char="I"; 2:title_char="T";
                3:title_char=" "; 4:title_char="N"; 5:title_char="U";
                6:title_char="T"; 7:title_char=" "; 8:title_char="R";
                9:title_char="U"; 10:title_char="S"; 11:title_char="H";
                default:title_char=" ";
            endcase
        end
    endfunction

    function [7:0] start_char;
        input [3:0] index;
        begin
            case(index)
                0:start_char="B"; 1:start_char="T"; 2:start_char="N";
                3:start_char=" "; 4:start_char="S"; 5:start_char="T";
                6:start_char="A"; 7:start_char="R"; 8:start_char="T";
                default:start_char=" ";
            endcase
        end
    endfunction

    function [7:0] pause_char;
        input [2:0] index;
        begin
            case(index)
                0:pause_char="P"; 1:pause_char="A"; 2:pause_char="U";
                3:pause_char="S"; 4:pause_char="E"; 5:pause_char="D";
                default:pause_char=" ";
            endcase
        end
    endfunction

    function [7:0] over_char;
        input [2:0] index;
        begin
            case(index)
                0:over_char="R"; 1:over_char="U"; 2:over_char="N";
                3:over_char=" "; 4:over_char="O"; 5:over_char="V";
                6:over_char="E"; 7:over_char="R";
            endcase
        end
    endfunction

    // Scan the eight live slots during horizontal blanking.  Active video
    // compares only three compact descriptors for the current logical row.
    // A dangerous item replaces descriptor 2 on rare row overflow.
    wire [2:0] scan_slot = pixel_x - 10'd641;
    wire [8:0] scan_x = slot_x_at(slot_x_packed, scan_slot);
    wire [7:0] scan_y = slot_y_at(slot_y_packed, scan_slot);
    wire [3:0] scan_type = slot_type_at(slot_type_packed, scan_slot);
    reg [7:0] scan_target_y;
    reg [1:0] line_count;
    reg [2:0] line_valid;
    reg [8:0] line_x0;
    reg [8:0] line_x1;
    reg [8:0] line_x2;
    reg [3:0] line_type0;
    reg [3:0] line_type1;
    reg [3:0] line_type2;
    reg [3:0] line_row0;
    reg [3:0] line_row1;
    reg [3:0] line_row2;
    reg [2:0] line_scattered;
    wire [9:0] line_delta_x0 =
        {1'b0, world_x} - {1'b0, line_x0};
    wire [9:0] line_delta_x1 =
        {1'b0, world_x} - {1'b0, line_x1};
    wire [9:0] line_delta_x2 =
        {1'b0, world_x} - {1'b0, line_x2};
    wire line_hit0 = line_valid[0] && !line_delta_x0[9] &&
                     line_delta_x0[8:4] == 5'd0;
    wire line_hit1 = line_valid[1] && !line_delta_x1[9] &&
                     line_delta_x1[8:4] == 5'd0;
    wire line_hit2 = line_valid[2] && !line_delta_x2[9] &&
                     line_delta_x2[8:4] == 5'd0;

    always @(posedge clk) begin
        if (!resetn) begin
            scan_target_y <= 0;
            line_count <= 0;
            line_valid <= 0;
            line_x0 <= 0;
            line_x1 <= 0;
            line_x2 <= 0;
            line_type0 <= 0;
            line_type1 <= 0;
            line_type2 <= 0;
            line_row0 <= 0;
            line_row1 <= 0;
            line_row2 <= 0;
            line_scattered <= 0;
        end else if (pixel_x == 10'd640) begin
            scan_target_y <= (pixel_y == 10'd524) ?
                             8'd0 : (pixel_y + 1'b1) >> 1;
            line_count <= 0;
            line_valid <= 0;
            line_scattered <= 0;
        end else if (pixel_x >= 10'd641 && pixel_x < 10'd649) begin
            if (slot_valid[scan_slot] &&
                {1'b0, scan_target_y} + 9'd4 >= {1'b0, scan_y} &&
                {1'b0, scan_target_y} < {1'b0, scan_y} + 9'd12) begin
                if (line_count < 3) begin
                    case (line_count)
                        0: begin
                            line_x0 <= scan_x - 9'd4;
                            line_type0 <= scan_type;
                            line_row0 <= scan_target_y + 8'd4 - scan_y;
                            line_scattered[0] <=
                                slot_scattered[scan_slot];
                            line_valid[0] <= 1'b1;
                        end
                        1: begin
                            line_x1 <= scan_x - 9'd4;
                            line_type1 <= scan_type;
                            line_row1 <= scan_target_y + 8'd4 - scan_y;
                            line_scattered[1] <=
                                slot_scattered[scan_slot];
                            line_valid[1] <= 1'b1;
                        end
                        default: begin
                            line_x2 <= scan_x - 9'd4;
                            line_type2 <= scan_type;
                            line_row2 <= scan_target_y + 8'd4 - scan_y;
                            line_scattered[2] <=
                                slot_scattered[scan_slot];
                            line_valid[2] <= 1'b1;
                        end
                    endcase
                    line_count <= line_count + 1'b1;
                end else if (scan_type >= `BN_ITEM_MINUS ||
                             scan_y >= 8'd190) begin
                    // The road lane is gameplay-critical.  On the rare
                    // fourth-item row overflow, keep it visible just like a
                    // dangerous pickup instead of leaving an invisible
                    // collider in the course.
                    line_x2 <= scan_x - 9'd4;
                    line_type2 <= scan_type;
                    line_row2 <= scan_target_y + 8'd4 - scan_y;
                    line_scattered[2] <= slot_scattered[scan_slot];
                    line_valid[2] <= 1'b1;
                end
            end
        end
    end

    reg [3:0] item_type_draw;
    reg [3:0] item_row_draw;
    reg [3:0] item_local_x;
    reg item_scattered_draw;
    reg item_hit;
    reg [4:0] obstacle_w;
    reg [5:0] obstacle_h;
    reg [7:0] obstacle_y;
    reg [8:0] obstacle_sprite_left;
    reg [7:0] obstacle_sprite_top;
    reg [9:0] obstacle_delta_x;
    reg [8:0] obstacle_delta_y;
    reg [4:0] obstacle_local_x;
    reg [4:0] obstacle_local_y;
    reg terrain_here;
    reg terrain_gap_here;
    reg terrain_platform_here;
    reg [2:0] squirrel_frame;
    reg [8:0] squirrel_left;
    reg [7:0] squirrel_top;
    reg [9:0] squirrel_delta_x;
    reg [8:0] squirrel_delta_y;
    reg [4:0] sprite_local_x;
    reg [4:0] sprite_local_y;
    reg [4:0] tree_local;
    reg [5:0] tree_distance;
    reg [7:0] tree_top;
    reg [3:0] digit_index;
    reg [2:0] glyph_col;
    reg [2:0] glyph_y;
    reg [3:0] digit_value;
    reg [7:0] glyph_character;
    reg [3:0] multiplier_display;
    integer render_i;

    always @* begin
        rgb = C_INK;
        item_type_draw = 0;
        item_row_draw = 0;
        item_local_x = 0;
        item_scattered_draw = 0;
        item_hit = 0;
        obstacle_w = obstacle_width_for(obstacle_type);
        obstacle_h = obstacle_height_for(obstacle_type);
        obstacle_y = obstacle_y_for(
            obstacle_type, invert_timer != 0);
        obstacle_sprite_left = (obstacle_x >= 9'd8) ?
                               obstacle_x - 9'd8 : 9'd0;
        obstacle_sprite_top =
            (obstacle_y + obstacle_h >= 8'd32) ?
            obstacle_y + obstacle_h - 8'd32 : 8'd0;
        obstacle_delta_x =
            {1'b0, world_x} - {1'b0, obstacle_sprite_left};
        obstacle_delta_y =
            {1'b0, logical_y} - {1'b0, obstacle_sprite_top};
        obstacle_local_x = 0;
        obstacle_local_y = 0;
        terrain_here = terrain_active &&
                       {1'b0, world_x} >= terrain_left &&
                       {1'b0, world_x} < terrain_x;
        terrain_gap_here = terrain_here && terrain_type[1];
        terrain_platform_here = terrain_here && !terrain_type[1];
        squirrel_frame = 3'd0;
        squirrel_left = 9'd0;
        squirrel_top = 8'd0;
        squirrel_delta_x = 10'd0;
        squirrel_delta_y = 9'd0;
        sprite_local_x = 5'd0;
        sprite_local_y = 5'd0;
        sprite_squirrel_hit = 1'b0;
        sprite_squirrel_address = 13'd0;
        sprite_squirrel_clone = 1'b0;
        sprite_squirrel_flash = 1'b0;
        sprite_item_hit = 1'b0;
        sprite_item_address = 12'd0;
        sprite_item_flash = 1'b0;
        sprite_obstacle_hit = 1'b0;
        sprite_obstacle_address = 12'd0;
        tree_local = (world_x + frame_counter[7:3]) & 5'h1F;
        tree_distance = (tree_local < 5'd16) ?
                        (6'd16 - tree_local) :
                        (tree_local - 6'd16);
        tree_top = 8'd112 + (tree_distance << 2);
        digit_index = 0;
        glyph_col = 0;
        glyph_y = 0;
        digit_value = 0;
        glyph_character = " ";
        multiplier_display = 1;
        if (double_timer != 0) multiplier_display = multiplier_display << 1;
        if (risk[6]) multiplier_display = multiplier_display << 1;
        if (clone_timer != 0) multiplier_display = multiplier_display << 1;
        if (multiplier_display > 8) multiplier_display = 8;

        if (paint_de) begin
            // Full-canvas visual thesis: midnight digital forest, warm
            // squirrel/coin focal point, cyan hardware accents.
            if (logical_y < 8'd74)
                rgb = C_INK;
            else if (logical_y < 8'd150)
                rgb = C_SKY;
            else
                rgb = C_SHADOW;

            if (logical_x >= 9'd244 && logical_x < 9'd262 &&
                logical_y >= 8'd30 && logical_y < 8'd48)
                rgb = C_WHITE;
            if (logical_x >= 9'd248 && logical_x < 9'd258 &&
                logical_y >= 8'd34 && logical_y < 8'd44)
                rgb = C_MINT;

            if (logical_y >= tree_top && logical_y < 8'd206)
                rgb = C_FOREST_1;
            if (logical_y >= tree_top + 8'd28 &&
                logical_y < 8'd206 &&
                tree_local[3:0] < 4'd12)
                rgb = C_FOREST_2;

            if (logical_y >= 8'd206) begin
                if (terrain_gap_here) begin
                    // A real hole in the runway, with a warm danger rim and
                    // dark depth.  Physics uses the exact same x interval.
                    rgb = (logical_y < 8'd210) ? C_RED : C_INK;
                end else begin
                    rgb = C_DARKBROWN;
                    if (logical_y < 8'd211)
                        rgb = C_BROWN;
                    else if (logical_y < 8'd213)
                        rgb = C_GREEN;
                    else if (logical_y < 8'd216 &&
                             (world_x[4:0] + frame_counter[4:0]) < 5'd16)
                        rgb = C_CYAN;
                end
            end

            // Both platform tops sit on an eight-pixel logical row boundary:
            // high=144 (18*8), low=176 (22*8).  A five-bit equality replaces
            // several wide dynamic additions/comparators and also leaves a
            // full player-height passage beneath the low platform.
            if (terrain_platform_here &&
                logical_y[7:3] ==
                    ((terrain_type == `BN_TERRAIN_PLATFORM_HIGH) ?
                     5'd18 : 5'd22)) begin
                case (logical_y[2:1])
                    2'b00: rgb = C_MINT;
                    2'b11: rgb = C_DARKBROWN;
                    default: rgb = C_BROWN;
                endcase
            end

            if (risk != 0 && logical_y >= 8'd23 &&
                logical_y < 8'd26 && logical_x < {risk, 1'b0})
                rgb = high_risk ? C_RED : C_GLITCH;

            if (mode == `BN_STATE_TITLE) begin
                // The idle frame is enlarged 2x for the title without storing
                // another copy of the squirrel in BSRAM.
                if (logical_x >= 9'd128 && logical_x < 9'd192 &&
                    logical_y >= 8'd112 && logical_y < 8'd176) begin
                    sprite_local_x = (logical_x - 9'd128) >> 1;
                    sprite_local_y = (logical_y - 8'd112) >> 1;
                    sprite_squirrel_hit = 1'b1;
                    sprite_squirrel_address =
                        {3'd0, sprite_local_y, sprite_local_x};
                end
                if (logical_x >= 9'd54 && logical_x < 9'd70 &&
                    logical_y >= 8'd126 && logical_y < 8'd142) begin
                    item_row_draw = logical_y - 8'd126;
                    item_local_x = logical_x - 9'd54;
                    sprite_item_hit = 1'b1;
                    sprite_item_address =
                        {4'd0, item_row_draw, item_local_x};
                end
                if (logical_x >= 9'd222 && logical_x < 9'd238 &&
                    logical_y >= 8'd148 && logical_y < 8'd164) begin
                    item_row_draw = logical_y - 8'd148;
                    item_local_x = logical_x - 9'd222;
                    sprite_item_hit = 1'b1;
                    sprite_item_address =
                        {4'd1, item_row_draw, item_local_x};
                end
                if (logical_x >= 9'd88 && logical_x < 9'd104 &&
                    logical_y >= 8'd178 && logical_y < 8'd194) begin
                    item_row_draw = logical_y - 8'd178;
                    item_local_x = logical_x - 9'd88;
                    sprite_item_hit = 1'b1;
                    sprite_item_address =
                        {4'd0, item_row_draw, item_local_x};
                end

                // BIT NUT RUSH, 2x glyph scale.
                if (logical_x >= 9'd112 && logical_x < 9'd208 &&
                    logical_y >= 8'd45 && logical_y < 8'd55) begin
                    digit_index = (logical_x - 9'd112) >> 3;
                    glyph_col = ((logical_x - 9'd112) >> 1) & 3;
                    glyph_y = (logical_y - 8'd45) >> 1;
                    glyph_character = title_char(digit_index);
                    if (glyph_col < 3 &&
                        ((glyph_row(glyph_character, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_CREAM;
                end
                if (logical_y >= 8'd63 && logical_y < 8'd66 &&
                    logical_x >= 9'd99 && logical_x < 9'd221)
                    rgb = (logical_x[3]) ? C_GOLD : C_CYAN;

                if (frame_counter[5] == 0 &&
                    logical_x >= 9'd142 && logical_x < 9'd178 &&
                    logical_y >= 8'd100 && logical_y < 8'd105) begin
                    digit_index = (logical_x - 9'd142) >> 2;
                    glyph_col = (logical_x - 9'd142) & 3;
                    glyph_y = logical_y - 8'd100;
                    glyph_character = start_char(digit_index);
                    if (glyph_col < 3 &&
                        ((glyph_row(glyph_character, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_CYAN;
                end
            end else begin
                // World objects. world_x performs the entire-scene mirror.
                if (obstacle_active && !obstacle_delta_x[9] &&
                    obstacle_delta_x[8:5] == 4'd0 &&
                    !obstacle_delta_y[8] &&
                    obstacle_delta_y[7:5] == 3'd0) begin
                    obstacle_local_x = obstacle_delta_x[4:0];
                    obstacle_local_y = (invert_timer != 0) ?
                        (5'd31 - obstacle_delta_y[4:0]) :
                        obstacle_delta_y[4:0];
                    sprite_obstacle_hit = 1'b1;
                    sprite_obstacle_address = {
                        obstacle_type, obstacle_local_y, obstacle_local_x
                    };
                end

                if (line_hit0) begin
                    item_hit = 1'b1;
                    item_type_draw = line_type0;
                    item_row_draw = line_row0;
                    item_local_x = line_delta_x0[3:0];
                    item_scattered_draw = line_scattered[0];
                end
                if (line_hit1) begin
                    item_hit = 1'b1;
                    item_type_draw = line_type1;
                    item_row_draw = line_row1;
                    item_local_x = line_delta_x1[3:0];
                    item_scattered_draw = line_scattered[1];
                end
                if (line_hit2) begin
                    item_hit = 1'b1;
                    item_type_draw = line_type2;
                    item_row_draw = line_row2;
                    item_local_x = line_delta_x2[3:0];
                    item_scattered_draw = line_scattered[2];
                end
                if (item_hit) begin
                    sprite_item_hit = 1'b1;
                    sprite_item_address = {
                        item_type_draw, item_row_draw, item_local_x
                    };
                    sprite_item_flash =
                        item_scattered_draw && frame_counter[2];
                end

                // One ROM stores all animation states.  Ground frames cycle
                // through the three running poses; physics selects jump,
                // double-jump, fall, flight and hurt without duplicating art.
                if (hit_flash != 0)
                    squirrel_frame = 3'd7;
                else if (flight_timer != 0 || jump_stage == 2'd3)
                    squirrel_frame = 3'd3;
                else if (player_falling && jump_stage != 2'd0)
                    squirrel_frame = 3'd6;
                else if (jump_stage == 2'd2)
                    squirrel_frame = 3'd5;
                else if (jump_stage == 2'd1)
                    squirrel_frame = 3'd4;
                else begin
                    case (frame_counter[3:2])
                        2'd0: squirrel_frame = 3'd1;
                        2'd1: squirrel_frame = 3'd2;
                        default: squirrel_frame = 3'd3;
                    endcase
                end

                squirrel_left = player_x - 9'd6;
                squirrel_top = player_y - 8'd8;
                squirrel_delta_x =
                    {1'b0, world_x} - {1'b0, squirrel_left};
                squirrel_delta_y =
                    {1'b0, logical_y} - {1'b0, squirrel_top};
                if (!squirrel_delta_x[9] &&
                    squirrel_delta_x[8:5] == 4'd0 &&
                    !squirrel_delta_y[8] &&
                    squirrel_delta_y[7:5] == 3'd0) begin
                    sprite_local_x = squirrel_delta_x[4:0];
                    sprite_local_y = (invert_timer != 0) ?
                        (5'd31 - squirrel_delta_y[4:0]) :
                        squirrel_delta_y[4:0];
                    sprite_squirrel_hit = 1'b1;
                    sprite_squirrel_address = {
                        squirrel_frame, sprite_local_y, sprite_local_x
                    };
                    sprite_squirrel_flash =
                        (inv_timer != 0 && frame_counter[1]) ||
                        (hit_flash != 0 && frame_counter[0]);
                end else if (clone_timer != 0 && player_x >= 9'd21) begin
                    squirrel_left = player_x - 9'd21;
                    squirrel_delta_x =
                        {1'b0, world_x} - {1'b0, squirrel_left};
                    if (!squirrel_delta_x[9] &&
                        squirrel_delta_x[8:5] == 4'd0 &&
                        !squirrel_delta_y[8] &&
                        squirrel_delta_y[7:5] == 3'd0) begin
                        sprite_local_x = squirrel_delta_x[4:0];
                        sprite_local_y = (invert_timer != 0) ?
                            (5'd31 - squirrel_delta_y[4:0]) :
                            squirrel_delta_y[4:0];
                        sprite_squirrel_hit = 1'b1;
                        sprite_squirrel_clone = 1'b1;
                        sprite_squirrel_address = {
                            squirrel_frame, sprite_local_y, sprite_local_x
                        };
                    end
                end

                if (shield &&
                    (((world_x >= player_x - 9'd3 &&
                       world_x <= player_x + `BN_PLAYER_W + 9'd2) &&
                      (logical_y == player_y - 8'd3 ||
                       logical_y == player_y + `BN_PLAYER_H + 8'd2)) ||
                     ((logical_y >= player_y - 8'd3 &&
                       logical_y <= player_y + `BN_PLAYER_H + 8'd2) &&
                      (world_x == player_x - 9'd3 ||
                       world_x == player_x + `BN_PLAYER_W + 9'd2))))
                    rgb = C_CYAN;

                if (magnet_timer != 0 &&
                    (((world_x >= player_x - 9'd18 &&
                       world_x <= player_x + `BN_PLAYER_W + 9'd17) &&
                      (logical_y == player_y - 8'd18 ||
                       logical_y == player_y + `BN_PLAYER_H + 8'd17)) ||
                     ((logical_y >= player_y - 8'd18 &&
                       logical_y <= player_y + `BN_PLAYER_H + 8'd17) &&
                      (world_x == player_x - 9'd18 ||
                       world_x == player_x + `BN_PLAYER_W + 9'd17))))
                    rgb = C_MINT;

                // Bottom status rail: each lit color is a real active timer.
                if (logical_y >= 8'd228 && logical_y < 8'd233) begin
                    if (logical_x >= 9'd6 && logical_x < 9'd18 && shield)
                        rgb = C_CYAN;
                    if (logical_x >= 9'd22 && logical_x < 9'd34 &&
                        flight_timer != 0) rgb = C_MINT;
                    if (logical_x >= 9'd38 && logical_x < 9'd50 &&
                        magnet_timer != 0) rgb = C_CYAN;
                    if (logical_x >= 9'd54 && logical_x < 9'd66 &&
                        clone_timer != 0) rgb = C_GLITCH;
                    if (logical_x >= 9'd70 && logical_x < 9'd82 &&
                        ghost_timer != 0) rgb = C_WHITE;
                    if (logical_x >= 9'd86 && logical_x < 9'd98 &&
                        double_timer != 0) rgb = C_GOLD;
                    if (logical_x >= 9'd102 && logical_x < 9'd114 &&
                        mirror_timer != 0) rgb = C_GLITCH;
                    if (logical_x >= 9'd118 && logical_x < 9'd130 &&
                        invert_timer != 0) rgb = C_RED;
                end

                if (unbanked != 0 && logical_y >= 8'd217 &&
                    logical_y < 8'd220 &&
                    logical_x >= 9'd144 && logical_x < 9'd264)
                    rgb = C_GOLD;
                if (last_pickup_valid && logical_y >= 8'd224 &&
                    logical_y < 8'd227 &&
                    logical_x >= 9'd270 &&
                    logical_x < 9'd274 + {5'd0, last_pickup})
                    rgb = item_color(last_pickup);

                // HUD is intentionally not mirrored.
                if (logical_y < 8'd20)
                    rgb = C_INK;

                for (render_i = 0; render_i < 3; render_i = render_i + 1) begin
                    if (logical_x >= 9'd5 + render_i*9 &&
                        logical_x < 9'd12 + render_i*9 &&
                        logical_y >= 8'd6 && logical_y < 8'd13)
                        rgb = (render_i < hp) ? C_RED : C_STEEL;
                    if (logical_x >= 9'd7 + render_i*9 &&
                        logical_x < 9'd10 + render_i*9 &&
                        logical_y >= 8'd4 && logical_y < 8'd15)
                        rgb = (render_i < hp) ? C_RED : C_STEEL;
                end

                // Six-digit total.
                if (logical_x >= 9'd38 && logical_x < 9'd62 &&
                    logical_y >= 8'd6 && logical_y < 8'd11) begin
                    digit_index = (logical_x - 9'd38) >> 2;
                    glyph_col = (logical_x - 9'd38) & 3;
                    glyph_y = logical_y - 8'd6;
                    digit_value = bcd_digit(total_bcd, digit_index[2:0]);
                    if (glyph_col < 3 &&
                        ((digit_row(digit_value, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_GOLD;
                end

                // SAFE marker and last four banked digits.
                if (logical_x >= 9'd75 && logical_x < 9'd78 &&
                    logical_y >= 8'd6 && logical_y < 8'd11 &&
                    ((glyph_row("S", logical_y - 8'd6) >>
                      (9'd2-(logical_x-9'd75))) & 3'b001) != 0)
                    rgb = C_MINT;
                if (logical_x >= 9'd82 && logical_x < 9'd98 &&
                    logical_y >= 8'd6 && logical_y < 8'd11) begin
                    digit_index = ((logical_x - 9'd82) >> 2) + 2;
                    glyph_col = (logical_x - 9'd82) & 3;
                    glyph_y = logical_y - 8'd6;
                    digit_value = bcd_digit(banked_bcd, digit_index[2:0]);
                    if (glyph_col < 3 &&
                        ((digit_row(digit_value, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_MINT;
                end

                if (logical_x >= 9'd126 && logical_x < 9'd130 &&
                    logical_y >= 8'd6 && logical_y < 8'd11 &&
                    logical_x < 9'd129 &&
                    ((glyph_row("R", logical_y - 8'd6) >>
                      (9'd2-(logical_x-9'd126))) & 3'b001) != 0)
                    rgb = C_GLITCH;
                if (logical_x >= 9'd134 && logical_x < 9'd198 &&
                    logical_y >= 8'd7 && logical_y < 8'd12)
                    rgb = C_SHADOW;
                if (logical_x >= 9'd135 &&
                    logical_x < 9'd135 + {2'd0, risk[6:1]} &&
                    logical_y >= 8'd8 && logical_y < 8'd11)
                    rgb = high_risk ? C_RED :
                          risk[6] ? C_GLITCH : C_CYAN;

                // Two-digit seconds.
                if (logical_x >= 9'd274 && logical_x < 9'd282 &&
                    logical_y >= 8'd6 && logical_y < 8'd11) begin
                    digit_index = (logical_x - 9'd274) >> 2;
                    glyph_col = (logical_x - 9'd274) & 3;
                    glyph_y = logical_y - 8'd6;
                    digit_value = (digit_index == 0) ?
                                  seconds_bcd[7:4] : seconds_bcd[3:0];
                    if (glyph_col < 3 &&
                        ((digit_row(digit_value, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_WHITE;
                end
                if (logical_x >= 9'd298 && logical_x < 9'd302 &&
                    logical_y >= 8'd6 && logical_y < 8'd11) begin
                    glyph_col = (logical_x - 9'd298) & 3;
                    glyph_y = logical_y - 8'd6;
                    if (glyph_col < 3 &&
                        ((digit_row(multiplier_display, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_GOLD;
                end
                if (logical_x >= 9'd304 && logical_x < 9'd307 &&
                    logical_y >= 8'd6 && logical_y < 8'd11 &&
                    ((glyph_row("X", logical_y - 8'd6) >>
                      (9'd2-(logical_x-9'd304))) & 3'b001) != 0)
                    rgb = C_GOLD;

                // PAUSE and RESULT overlays.
                if ((mode == `BN_STATE_PAUSE || mode == `BN_STATE_OVER) &&
                    logical_x >= 9'd65 && logical_x < 9'd255 &&
                    logical_y >= 8'd76 && logical_y < 8'd162)
                    rgb = C_INK;
                if ((mode == `BN_STATE_PAUSE || mode == `BN_STATE_OVER) &&
                    logical_x >= 9'd65 && logical_x < 9'd255 &&
                    (logical_y == 8'd76 || logical_y == 8'd161))
                    rgb = C_CYAN;
                if ((mode == `BN_STATE_PAUSE || mode == `BN_STATE_OVER) &&
                    logical_y >= 8'd76 && logical_y < 8'd162 &&
                    (logical_x == 9'd65 || logical_x == 9'd254))
                    rgb = C_CYAN;

                if (mode == `BN_STATE_PAUSE &&
                    logical_x >= 9'd136 && logical_x < 9'd184 &&
                    logical_y >= 8'd104 && logical_y < 8'd114) begin
                    digit_index = (logical_x - 9'd136) >> 3;
                    glyph_col = ((logical_x - 9'd136) >> 1) & 3;
                    glyph_y = (logical_y - 8'd104) >> 1;
                    glyph_character = pause_char(digit_index[2:0]);
                    if (glyph_col < 3 &&
                        ((glyph_row(glyph_character, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_CREAM;
                end
                if (mode == `BN_STATE_OVER &&
                    logical_x >= 9'd128 && logical_x < 9'd192 &&
                    logical_y >= 8'd104 && logical_y < 8'd114) begin
                    digit_index = (logical_x - 9'd128) >> 3;
                    glyph_col = ((logical_x - 9'd128) >> 1) & 3;
                    glyph_y = (logical_y - 8'd104) >> 1;
                    glyph_character = over_char(digit_index[2:0]);
                    if (glyph_col < 3 &&
                        ((glyph_row(glyph_character, glyph_y) >>
                          (3'd2-glyph_col)) & 3'b001) != 0)
                        rgb = C_CREAM;
                end
            end

            // Procedural HUD and modal panels stay above ROM sprites.
            if (logical_y < 8'd20 ||
                ((mode == `BN_STATE_PAUSE || mode == `BN_STATE_OVER) &&
                 logical_x >= 9'd65 && logical_x < 9'd255 &&
                 logical_y >= 8'd76 && logical_y < 8'd162)) begin
                sprite_squirrel_hit = 1'b0;
                sprite_item_hit = 1'b0;
                sprite_obstacle_hit = 1'b0;
            end
        end
    end
endmodule

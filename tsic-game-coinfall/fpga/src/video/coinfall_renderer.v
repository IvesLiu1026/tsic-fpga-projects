`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module coinfall_renderer (
    input  wire        clk,
    input  wire        resetn,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [1:0]  state,
    input  wire [15:0] frame_id,
    input  wire [8:0]  player_x,
    input  wire [11:0] player_y_q4,
    input  wire signed [8:0] player_vy_q4,
    input  wire [1:0]  jump_count,
    input  wire [5:0]  slide_timer,
    input  wire [6:0]  inv_timer,
    input  wire [8:0]  flight_timer,
    input  wire [7:0]  penalty_timer,
    input  wire [1:0]  penalty_kind,
    input  wire [6:0]  energy,
    input  wire [6:0]  magnet_meter,
    input  wire        magnet_on,
    input  wire [6:0]  combo,
    input  wire [23:0] score_bcd,
    input  wire [23:0] high_score_bcd,
    input  wire [23:0] rank2_score_bcd,
    input  wire [23:0] rank3_score_bcd,
    input  wire [11:0] coin_bcd,
    input  wire [9:0]  scroll,
    input  wire [`CF_DROP_SLOTS-1:0] drop_valid,
    input  wire [`CF_DROP_SLOTS*9-1:0] drop_x_bus,
    input  wire [`CF_DROP_SLOTS*8-1:0] drop_y_bus,
    input  wire [`CF_DROP_SLOTS*3-1:0] drop_type_bus,
    input  wire        obstacle_active,
    input  wire [8:0]  obstacle_x,
    input  wire [1:0]  obstacle_type,
    input  wire [4:0]  collect_flash,
    input  wire [4:0]  hit_flash,
    output reg  [23:0] rgb
);
    localparam [3:0] P_INK      = 4'h0;
    localparam [3:0] P_SKY      = 4'h1;
    localparam [3:0] P_DUSK     = 4'h2;
    localparam [3:0] P_RAIN     = 4'h3;
    localparam [3:0] P_FAR      = 4'h4;
    localparam [3:0] P_NEAR     = 4'h5;
    localparam [3:0] P_GROUND   = 4'h6;
    localparam [3:0] P_STEEL    = 4'h7;
    localparam [3:0] P_CREAM    = 4'h8;
    localparam [3:0] P_GOLD     = 4'h9;
    localparam [3:0] P_ORANGE   = 4'hA;
    localparam [3:0] P_CYAN     = 4'hB;
    localparam [3:0] P_RED      = 4'hC;
    localparam [3:0] P_GREEN    = 4'hD;
    localparam [3:0] P_PURPLE   = 4'hE;
    localparam [3:0] P_SHADOW   = 4'hF;

    function [23:0] scene_palette;
        input [3:0] index;
        begin
            case (index)
                P_INK:    scene_palette = 24'h0D1021;
                P_SKY:    scene_palette = 24'h18213A;
                P_DUSK:   scene_palette = 24'h263757;
                P_RAIN:   scene_palette = 24'h4E6274;
                P_FAR:    scene_palette = 24'h243043;
                P_NEAR:   scene_palette = 24'h34434E;
                P_GROUND: scene_palette = 24'h17191F;
                P_STEEL:  scene_palette = 24'h59636B;
                P_CREAM:  scene_palette = 24'hF4E6C5;
                P_GOLD:   scene_palette = 24'hF6C453;
                P_ORANGE: scene_palette = 24'hD97A3A;
                P_CYAN:   scene_palette = 24'h69B7A7;
                P_RED:    scene_palette = 24'hC84C4C;
                P_GREEN:  scene_palette = 24'h7DA45C;
                P_PURPLE: scene_palette = 24'h785F8D;
                default:  scene_palette = 24'h080A12;
            endcase
        end
    endfunction

    function [23:0] pet_palette;
        input [3:0] index;
        begin
            case (index)
                4'h1: pet_palette=24'h181818;
                4'h2: pet_palette=24'h394139;
                4'h3: pet_palette=24'h423831;
                4'h4: pet_palette=24'h4A4139;
                4'h5: pet_palette=24'h524D4A;
                4'h6: pet_palette=24'h947552;
                4'h7: pet_palette=24'h94826B;
                4'h8: pet_palette=24'hA55531;
                4'h9: pet_palette=24'hADA69C;
                4'hA: pet_palette=24'hBDC3B5;
                4'hB: pet_palette=24'hC66531;
                4'hC: pet_palette=24'hE79E63;
                4'hD: pet_palette=24'hEFBE94;
                4'hE: pet_palette=24'hF7EFDE;
                4'hF: pet_palette=24'hFFDBAD;
                default: pet_palette=24'h000000;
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

    function [2:0] drop_type_at;
        input [`CF_DROP_SLOTS*3-1:0] value;
        input [2:0] index;
        begin
            case (index)
                0: drop_type_at=value[2:0];
                1: drop_type_at=value[5:3];
                2: drop_type_at=value[8:6];
                3: drop_type_at=value[11:9];
                4: drop_type_at=value[14:12];
                5: drop_type_at=value[17:15];
                6: drop_type_at=value[20:18];
                default: drop_type_at=value[23:21];
            endcase
        end
    endfunction

    function [3:0] drop_pixel_at;
        input [2:0] kind;
        input [2:0] row;
        input [2:0] column;
        reg [31:0] pixels;
        begin
            pixels = 0;
            case (kind)
                `CF_DROP_COIN: case (row)
                    0:pixels=32'h00FFFF00; 1:pixels=32'h0F9899F0;
                    2:pixels=32'hF989A99F; 3:pixels=32'hF999A99F;
                    4:pixels=32'hF999A99F; 5:pixels=32'hF999A99F;
                    6:pixels=32'h0F9999F0; 7:pixels=32'h00FFFF00;
                endcase
                `CF_DROP_GOLD: case (row)
                    0:pixels=32'h000FF000; 1:pixels=32'h00FAAF00;
                    2:pixels=32'hFAA99AAF; 3:pixels=32'h0FA98AF0;
                    4:pixels=32'h0FA9AAF0; 5:pixels=32'h00F9AF00;
                    6:pixels=32'h0FA00AF0; 7:pixels=32'hFF0000FF;
                endcase
                `CF_DROP_FLIGHT: case (row)
                    0:pixels=32'hB000000B; 1:pixels=32'hBB0000BB;
                    2:pixels=32'hBBB00BBB; 3:pixels=32'h0BBBBBB0;
                    4:pixels=32'h00BFFB00; 5:pixels=32'h000BB000;
                    6:pixels=32'h000BB000; 7:pixels=32'h00BBBB00;
                endcase
                `CF_DROP_ENERGY: case (row)
                    0:pixels=32'h00FFFF00; 1:pixels=32'h00FBBF00;
                    2:pixels=32'h0FBBBBF0; 3:pixels=32'hFBBBBBBF;
                    4:pixels=32'hFBBBFBBF; 5:pixels=32'hFBBFFFBF;
                    6:pixels=32'hFBBBFBBF; 7:pixels=32'h0FFFFFF0;
                endcase
                `CF_DROP_REVERSE: case (row)
                    0:pixels=32'h0000C000; 1:pixels=32'h0000CC00;
                    2:pixels=32'hCCCCCCC0; 3:pixels=32'h0000CC00;
                    4:pixels=32'h00CC0000; 5:pixels=32'h0CCCCCCC;
                    6:pixels=32'h00CC0000; 7:pixels=32'h000C0000;
                endcase
                `CF_DROP_SLOW: case (row)
                    0:pixels=32'h0CCCCCC0; 1:pixels=32'h0CFFFFC0;
                    2:pixels=32'h00CFFC00; 3:pixels=32'h000CC000;
                    4:pixels=32'h000CC000; 5:pixels=32'h00CFFC00;
                    6:pixels=32'h0CFFFFC0; 7:pixels=32'h0CCCCCC0;
                endcase
                `CF_DROP_REPULSE: case (row)
                    0:pixels=32'hC00CC00C; 1:pixels=32'h0C0CC0C0;
                    2:pixels=32'h00CFFC00; 3:pixels=32'hCCCFFCCC;
                    4:pixels=32'hCCCFFCCC; 5:pixels=32'h00CFFC00;
                    6:pixels=32'h0C0CC0C0; 7:pixels=32'hC00CC00C;
                endcase
                `CF_DROP_STORM: case (row)
                    0:pixels=32'h000CCC00; 1:pixels=32'h00CCC000;
                    2:pixels=32'h00CC0000; 3:pixels=32'h0CCCC000;
                    4:pixels=32'h000CCC00; 5:pixels=32'h000CC000;
                    6:pixels=32'h00CC0000; 7:pixels=32'h00C00000;
                endcase
                default:pixels=0;
            endcase
            case (column)
                0:drop_pixel_at=pixels[31:28];
                1:drop_pixel_at=pixels[27:24];
                2:drop_pixel_at=pixels[23:20];
                3:drop_pixel_at=pixels[19:16];
                4:drop_pixel_at=pixels[15:12];
                5:drop_pixel_at=pixels[11:8];
                6:drop_pixel_at=pixels[7:4];
                default:drop_pixel_at=pixels[3:0];
            endcase
        end
    endfunction

    function [3:0] bcd6_at;
        input [23:0] value;
        input [2:0] index;
        begin
            case(index)
                0:bcd6_at=value[23:20];
                1:bcd6_at=value[19:16];
                2:bcd6_at=value[15:12];
                3:bcd6_at=value[11:8];
                4:bcd6_at=value[7:4];
                default:bcd6_at=value[3:0];
            endcase
        end
    endfunction

    function [3:0] bcd3_at;
        input [11:0] value;
        input [1:0] index;
        begin
            case(index)
                0:bcd3_at=value[11:8];
                1:bcd3_at=value[7:4];
                default:bcd3_at=value[3:0];
            endcase
        end
    endfunction

    wire [2:0] scan_slot = pixel_x - 10'd641;
    wire [8:0] scan_drop_x = drop_x_at(drop_x_bus, scan_slot);
    wire [7:0] scan_drop_y = drop_y_at(drop_y_bus, scan_slot);
    wire [2:0] scan_drop_type = drop_type_at(drop_type_bus, scan_slot);

    reg [7:0] scan_target_y;
    reg [2:0] line_count;
    reg [2:0] line_valid;
    reg [8:0] line_x0, line_x1, line_x2;
    reg [2:0] line_type0, line_type1, line_type2;
    reg [2:0] line_row0, line_row1, line_row2;

    // The eight live drops are scanned during horizontal blanking. Active
    // video sees at most three compact line descriptors, with curses replacing
    // the last collectible if an unusually crowded row overflows.
    always @(posedge clk) begin
        if (!resetn) begin
            scan_target_y <= 0;
            line_count <= 0;
            line_valid <= 0;
            line_x0 <= 0; line_x1 <= 0; line_x2 <= 0;
            line_type0 <= 0; line_type1 <= 0;
            line_type2 <= 0;
            line_row0 <= 0; line_row1 <= 0;
            line_row2 <= 0;
        end else if (pixel_x == 10'd640) begin
            scan_target_y <= pixel_y == 10'd524
                ? 8'd0 : (pixel_y + 1'b1) >> 1;
            line_count <= 0;
            line_valid <= 0;
        end else if (pixel_x >= 10'd641 && pixel_x < 10'd649) begin
            if (drop_valid[scan_slot] &&
                scan_target_y >= scan_drop_y &&
                {1'b0, scan_target_y} <
                    {1'b0, scan_drop_y} + 9'd8) begin
                if (line_count < 3'd3) begin
                    case (line_count)
                        0: begin
                            line_x0 <= scan_drop_x;
                            line_type0 <= scan_drop_type;
                            line_row0 <= scan_target_y - scan_drop_y;
                            line_valid[0] <= 1'b1;
                        end
                        1: begin
                            line_x1 <= scan_drop_x;
                            line_type1 <= scan_drop_type;
                            line_row1 <= scan_target_y - scan_drop_y;
                            line_valid[1] <= 1'b1;
                        end
                        default: begin
                            line_x2 <= scan_drop_x;
                            line_type2 <= scan_drop_type;
                            line_row2 <= scan_target_y - scan_drop_y;
                            line_valid[2] <= 1'b1;
                        end
                    endcase
                    line_count <= line_count + 1'b1;
                end else if (scan_drop_type[2]) begin
                    line_x2 <= scan_drop_x;
                    line_type2 <= scan_drop_type;
                    line_row2 <= scan_target_y - scan_drop_y;
                    line_valid[2] <= 1'b1;
                end
            end
        end
    end

    wire [8:0] source_lx = pixel_x[9:1];
    wire [7:0] source_ly = pixel_y[8:1];
    reg [8:0] lx_s0;
    reg [7:0] ly_s0;
    reg [8:0] lx_d;
    reg [7:0] ly_d;
    wire [8:0] lx = lx_s0;
    wire [7:0] ly = ly_s0;
    wire [7:0] player_y = player_y_q4[11:4];
    wire flight_active = flight_timer != 0;
    wire repulse_active = penalty_timer != 0 &&
                          penalty_kind == `CF_PENALTY_REPULSE;
    wire storm_active = penalty_timer != 0 &&
                        penalty_kind == `CF_PENALTY_STORM;

    reg [3:0] scene_color;
    reg [7:0] far_x, near_x, far_top, near_top;
    reg drop_hit;
    reg [2:0] drop_kind;
    reg [2:0] drop_dx, drop_row;
    reg [3:0] drop_pixel_color;
    reg [8:0] obstacle_dx;
    reg [7:0] aura_left, aura_right;

    reg text_request;
    reg [1:0] text_mode;
    reg [3:0] text_message;
    reg [3:0] text_index;
    reg [2:0] text_gx, text_gy;
    reg [3:0] text_request_color;
    reg [23:0] text_bcd6;
    reg [11:0] text_bcd3;
    reg [5:0] font_slot;

    reg pet_hit;
    reg [1:0] pet_frame;
    reg [4:0] pet_src_x, pet_src_y;
    reg [11:0] pet_addr;
    wire [3:0] pet_index;
    wire [4:0] font_row_bits;
    wire [4:0] message_row_bits;

    reg [3:0] scene_color_d;
    reg pet_hit_d;
    reg text_request_d;
    reg [1:0] text_mode_d;
    reg [2:0] text_gx_d;
    reg [3:0] text_color_d;
    wire text_on = text_request_d &&
        (text_mode_d == 0
            ? message_row_bits[3'd4-text_gx_d]
            : font_row_bits[3'd4-text_gx_d]);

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

    task offer_message;
        input [3:0] message;
        input [8:0] ox;
        input [7:0] oy;
        input [1:0] scale_shift;
        input [3:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [7:0] gy_full;
        // rx can reach 311 at scale 1. Six bits preserve the full character
        // index so distant labels cannot wrap around and ghost on the right.
        reg [5:0] index_full;
        begin
            if (lx >= ox && ly >= oy) begin
                rx = lx - ox;
                ry = ly - oy;
                gy_full = ry >> scale_shift;
                index_full = rx >> (3 + scale_shift);
                if (index_full < 16 && gy_full < 7 &&
                    ((rx >> scale_shift) & 3'b111) < 5) begin
                    text_request = 1'b1;
                    text_mode = 2'd0;
                    text_message = message;
                    text_index = index_full[3:0];
                    text_gx = (rx >> scale_shift) & 3'b111;
                    text_gy = gy_full[2:0];
                    text_request_color = color;
                end
            end
        end
    endtask

    task offer_digits6;
        input [23:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [1:0] scale_shift;
        input [3:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [7:0] gy_full;
        reg [5:0] index;
        begin
            if (lx >= ox && ly >= oy) begin
                rx = lx - ox;
                ry = ly - oy;
                gy_full = ry >> scale_shift;
                index = rx >> (3 + scale_shift);
                if (index < 6 && gy_full < 7 &&
                    ((rx >> scale_shift) & 3'b111) < 5) begin
                    text_request = 1'b1;
                    text_mode = 2'd1;
                    text_index = index[3:0];
                    text_gx = (rx >> scale_shift) & 3'b111;
                    text_gy = gy_full[2:0];
                    text_bcd6 = value;
                    text_request_color = color;
                end
            end
        end
    endtask

    task offer_digits3;
        input [11:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [3:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [5:0] index;
        begin
            if (lx >= ox && ly >= oy) begin
                rx = lx - ox;
                ry = ly - oy;
                index = rx >> 3;
                if (index < 3 && rx[2:0] < 5 && ry < 7) begin
                    text_request = 1'b1;
                    text_mode = 2'd2;
                    text_index = index[3:0];
                    text_gx = rx[2:0];
                    text_gy = ry[2:0];
                    text_bcd3 = value;
                    text_request_color = color;
                end
            end
        end
    endtask

    always @* begin
        scene_color = P_SKY;
        far_x = lx[7:0] + scroll[8:3];
        near_x = lx[7:0] + scroll[7:1];
        far_top = 8'd78 + {3'd0, far_x[5:1]};
        near_top = 8'd112 + {3'd0, near_x[4:0]};
        obstacle_dx = 0;
        aura_left = player_x - 9'd18;
        aura_right = player_x + 9'd49;

        if (ly >= 8'd68) scene_color = P_DUSK;
        if (ly >= 8'd198) scene_color = P_GROUND;
        if (ly == 8'd197) scene_color = P_ORANGE;

        if (ly < 8'd195 &&
            (((lx + {1'b0, ly, 1'b0} + {1'b0, frame_id[7:0]}) &
              10'h03F) == 10'd7 ||
             ((lx + {2'b0, ly} + {3'b0, frame_id[6:0]}) &
              10'h07F) == 10'd91))
            scene_color = P_RAIN;
        if (storm_active && ly < 8'd195 &&
            ((lx + {1'b0, ly} + {4'd0, frame_id[4:0]}) &
             9'h01F) == 9'd13)
            scene_color = P_STEEL;

        if (ly >= far_top && ly < 8'd145 && far_x[5:0] < 6'd51)
            scene_color = P_FAR;
        if (ly >= near_top && ly < 8'd198 && near_x[4:0] < 5'd25)
            scene_color = P_NEAR;
        if (ly >= 8'd96 && ly < 8'd195 &&
            ((far_x[3:0] == 4'd5 && ly[3:0] == 4'd7) ||
             (near_x[3:0] == 4'd11 && ly[4:0] == 5'd19)))
            scene_color = P_STEEL;
        if (ly >= 8'd198 &&
            (((lx + {scroll, 1'b0}) & 11'h01F) < 11'd13) &&
            ly[3:0] == 4'd6)
            scene_color = P_STEEL;

        if (state == `CF_STATE_PLAY && magnet_on &&
            lx >= aura_left && lx <= aura_right &&
            ly + 8'd18 >= player_y && ly <= player_y + 8'd49 &&
            ((lx + ly + {4'd0, frame_id[3:0]}) & 9'h00F) == 0)
            scene_color = repulse_active ? P_RED : P_CYAN;

        drop_hit = 0;
        drop_kind = 0;
        drop_dx = 0;
        drop_row = 0;
        drop_pixel_color = 0;
        if (line_valid[0] && lx >= line_x0 && lx < line_x0 + 9'd8) begin
            drop_hit=1; drop_kind=line_type0;
            drop_dx=lx-line_x0; drop_row=line_row0;
        end
        if (line_valid[1] && lx >= line_x1 && lx < line_x1 + 9'd8) begin
            drop_hit=1; drop_kind=line_type1;
            drop_dx=lx-line_x1; drop_row=line_row1;
        end
        if (line_valid[2] && lx >= line_x2 && lx < line_x2 + 9'd8) begin
            drop_hit=1; drop_kind=line_type2;
            drop_dx=lx-line_x2; drop_row=line_row2;
        end
        drop_pixel_color = drop_pixel_at(drop_kind, drop_row, drop_dx);
        if (drop_hit && drop_pixel_color != 0)
            scene_color = drop_pixel_color;

        if (state == `CF_STATE_PLAY && obstacle_active &&
            lx >= obstacle_x && lx < obstacle_x + 9'd26) begin
            obstacle_dx = lx - obstacle_x;
            case (obstacle_type)
                `CF_OBS_SIGN: begin
                    if (ly >= 8'd138 && ly < 8'd180)
                        scene_color = P_SHADOW;
                    if (ly >= 8'd140 && ly < 8'd178 &&
                        obstacle_dx >= 9'd1 && obstacle_dx < 9'd25)
                        scene_color = P_ORANGE;
                    if (ly >= 8'd144 && ly < 8'd174 &&
                        obstacle_dx >= 9'd3 && obstacle_dx < 9'd23)
                        scene_color = P_RED;
                    if (ly >= 8'd150 && ly < 8'd154 &&
                        obstacle_dx >= 9'd5 && obstacle_dx < 9'd21)
                        scene_color = P_CREAM;
                    if (ly >= 8'd154 && ly < 8'd162 &&
                        obstacle_dx >= 9'd11 && obstacle_dx < 9'd15)
                        scene_color = P_CREAM;
                end
                `CF_OBS_SPIKES: begin
                    if (ly >= 8'd183 && ly < 8'd198)
                        scene_color = P_SHADOW;
                    if (ly == 8'd183 && obstacle_dx[2:0] == 3'd4)
                        scene_color = P_CREAM;
                    if (ly >= 8'd184 && ly < 8'd186 &&
                        obstacle_dx[2:0] >= 3 &&
                        obstacle_dx[2:0] <= 5)
                        scene_color = P_ORANGE;
                    if (ly >= 8'd186 && ly < 8'd189 &&
                        obstacle_dx[2:0] >= 2 &&
                        obstacle_dx[2:0] <= 6)
                        scene_color = P_RED;
                    if (ly >= 8'd189 && ly < 8'd193 &&
                        obstacle_dx[2:0] >= 1)
                        scene_color = P_RED;
                    if (ly >= 8'd193 && ly < 8'd196)
                        scene_color = P_ORANGE;
                    if (ly >= 8'd196 && ly < 8'd198)
                        scene_color = P_RED;
                end
                `CF_OBS_TOWER: begin
                    if (ly >= 8'd122 && ly < 8'd198)
                        scene_color = P_SHADOW;
                    if (ly >= 8'd124 && ly < 8'd198 &&
                        obstacle_dx >= 9'd1 && obstacle_dx < 9'd25)
                        scene_color = P_ORANGE;
                    if (ly >= 8'd128 && ly < 8'd196 &&
                        obstacle_dx >= 9'd3 && obstacle_dx < 9'd23)
                        scene_color = P_RED;
                    if ((ly >= 8'd136 && ly < 8'd140) ||
                        (ly >= 8'd158 && ly < 8'd162) ||
                        (ly >= 8'd180 && ly < 8'd184))
                        if (obstacle_dx >= 9'd5 &&
                            obstacle_dx < 9'd21)
                            scene_color = P_CREAM;
                    if (obstacle_dx >= 9'd10 &&
                        obstacle_dx < 9'd16 &&
                        ly >= 8'd132 && ly < 8'd192 &&
                        ly[3:0] >= 4'd7 && ly[3:0] <= 4'd10)
                        scene_color = P_GOLD;
                end
                default: begin
                    if (ly >= 8'd171 && ly < 8'd198)
                        scene_color = P_SHADOW;
                    if (ly >= 8'd173 && ly < 8'd198 &&
                        obstacle_dx >= 9'd1 && obstacle_dx < 9'd25)
                        scene_color = P_ORANGE;
                    if (ly >= 8'd176 && ly < 8'd196 &&
                        obstacle_dx >= 9'd3 && obstacle_dx < 9'd23)
                        scene_color = P_RED;
                    if (ly >= 8'd181 && ly < 8'd185 &&
                        obstacle_dx >= 9'd5 && obstacle_dx < 9'd21)
                        scene_color = P_GOLD;
                    if (ly >= 8'd177 && ly < 8'd195 &&
                        obstacle_dx >= 9'd11 && obstacle_dx < 9'd14)
                        scene_color = P_CREAM;
                end
            endcase
        end

        if (state == `CF_STATE_PLAY &&
            lx >= player_x + 9'd3 && lx < player_x + 9'd29 &&
            ly >= 8'd200 && ly < 8'd203)
            scene_color = P_SHADOW;

        if (collect_flash != 0 &&
            ((lx ^ {1'b0, ly} ^ {4'd0, frame_id[4:0]}) & 9'h01F) == 0)
            scene_color = P_GOLD;

        if (state == `CF_STATE_PLAY && inv_timer != 0 &&
            (ly == player_y - 8'd2 || ly == player_y + 8'd33) &&
            ((lx >= player_x + 9'd2 && lx < player_x + 9'd10) ||
             (lx >= player_x + 9'd22 && lx < player_x + 9'd30)))
            scene_color = P_CYAN;

        if (hit_flash != 0 &&
            lx >= player_x + 9'd27 && lx < player_x + 9'd41 &&
            ly >= player_y + 8'd3 && ly < player_y + 8'd17 &&
            (lx == player_x + 9'd34 || ly == player_y + 8'd10))
            scene_color = P_RED;
        if (hit_flash != 0 &&
            ((lx == player_x + 9'd31 || lx == player_x + 9'd37) &&
             (ly == player_y + 8'd7 || ly == player_y + 8'd13)))
            scene_color = P_ORANGE;
        if (hit_flash != 0 &&
            lx == player_x + 9'd34 && ly == player_y + 8'd10)
            scene_color = P_CREAM;

        text_request = 0;
        text_mode = 0;
        text_message = 0;
        text_index = 0;
        text_gx = 0;
        text_gy = 0;
        text_request_color = P_CREAM;
        text_bcd6 = 0;
        text_bcd3 = 0;
        font_slot = 0;

        if (state == `CF_STATE_TITLE) begin
            offer_message(0, 9'd64, 8'd24, 1, P_GOLD);
            offer_message(1, 9'd32, 8'd52, 2, P_CREAM);
            if (frame_id[5:0] < 6'd48)
                offer_message(2, 9'd104, 8'd205, 0, P_GOLD);
        end else if (state == `CF_STATE_OVER) begin
            offer_message(7, 9'd96, 8'd57, 1, P_RED);
            offer_message(3, 9'd72, 8'd88, 0, P_STEEL);
            offer_digits6(score_bcd, 9'd128, 8'd88, 0, P_CREAM);
            offer_message(8, 9'd72, 8'd106, 0, P_STEEL);
            offer_digits6(high_score_bcd, 9'd128, 8'd106, 0, P_GOLD);
            offer_digits6(rank2_score_bcd, 9'd128, 8'd122, 0, P_CREAM);
            offer_digits6(rank3_score_bcd, 9'd128, 8'd138, 0, P_STEEL);
            offer_message(4, 9'd72, 8'd156, 0, P_STEEL);
            offer_digits3(coin_bcd, 9'd128, 8'd156, P_CREAM);
            if (frame_id[5:0] < 6'd48)
                offer_message(2, 9'd104, 8'd188, 0, P_GOLD);
        end else begin
            offer_digits6(score_bcd, 9'd8, 8'd5, 0, P_CREAM);
            offer_message(3, 9'd8, 8'd15, 0, P_STEEL);
            offer_message(4, 9'd91, 8'd15, 0, P_STEEL);
            offer_digits3(coin_bcd, 9'd139, 8'd5, P_GOLD);
            offer_message(5, 9'd222, 8'd4, 0, P_STEEL);
            offer_message(6, 9'd222, 8'd15, 0, P_STEEL);
            if (combo >= 7'd2)
                offer_message(9, 9'd8, 8'd32, 0, P_CYAN);
            if (flight_active)
                offer_message(flight_timer <= 9'd90 ? 11 : 10,
                              9'd224, 8'd32, 0,
                              flight_timer <= 9'd90
                                  ? P_ORANGE : P_CYAN);
            else if (penalty_timer != 0) begin
                case (penalty_kind)
                    `CF_PENALTY_REVERSE:
                        offer_message(12, 9'd224, 8'd32, 0, P_RED);
                    `CF_PENALTY_SLOW:
                        offer_message(13, 9'd224, 8'd32, 0, P_RED);
                    `CF_PENALTY_REPULSE:
                        offer_message(14, 9'd224, 8'd32, 0, P_RED);
                    default:
                        offer_message(15, 9'd224, 8'd32, 0, P_RED);
                endcase
            end
        end

        case (text_mode)
            2'd1: font_slot = 6'd1 +
                bcd6_at(text_bcd6, text_index[2:0]);
            2'd2: font_slot = 6'd1 +
                bcd3_at(text_bcd3, text_index[1:0]);
            default: font_slot = 0;
        endcase

        pet_hit = 0;
        pet_frame = 0;
        pet_src_x = 0;
        pet_src_y = 0;
        pet_addr = 0;
        if (state == `CF_STATE_TITLE &&
            lx >= 9'd128 && lx < 9'd192 &&
            ly >= 8'd108 && ly < 8'd172) begin
            pet_hit = 1;
            pet_frame = frame_id[4] ? 2'd1 : 2'd0;
            pet_src_x = (lx - 9'd128) >> 1;
            pet_src_y = (ly - 8'd108) >> 1;
        end else if (state != `CF_STATE_TITLE &&
            lx >= player_x && lx < player_x + 9'd32) begin
            if (slide_timer != 0 &&
                ly >= player_y + 8'd8 && ly < player_y + 8'd32) begin
                pet_hit = 1;
                pet_frame = 2'd3;
                pet_src_x = lx - player_x;
                pet_src_y = (ly-player_y-8'd8) +
                            ((ly-player_y-8'd8) >> 2);
            end else if (slide_timer == 0 &&
                ly >= player_y && ly < player_y + 8'd32) begin
                pet_hit = 1;
                pet_frame = flight_active ||
                            player_vy_q4 != 0 || jump_count != 0
                    ? 2'd2 : (frame_id[3] ? 2'd1 : 2'd0);
                pet_src_x = lx - player_x;
                pet_src_y = ly - player_y;
            end
        end
        pet_addr = {pet_frame, pet_src_y, pet_src_x};
    end

    reg [3:0] ui_color;
    reg [6:0] energy_width;
    reg [6:0] magnet_width;
    reg [6:0] status_width;
    reg [3:0] status_color;
    always @* begin
        ui_color = scene_color_d;
        energy_width = energy;
        magnet_width = magnet_meter;
        status_width = flight_active
            ? {1'b0, flight_timer[8:3]}
            : {1'b0, penalty_timer[7:2]};
        status_color = flight_active
            ? (flight_timer <= 9'd90 ? P_ORANGE : P_CYAN)
            : P_RED;

        if (state == `CF_STATE_PLAY && ly_d < 8'd27)
            ui_color = P_INK;
        if (state == `CF_STATE_PLAY &&
            lx_d >= 9'd222 && lx_d < 9'd290 &&
            ly_d >= 8'd12 && ly_d < 8'd14)
            ui_color = P_SHADOW;
        if (state == `CF_STATE_PLAY &&
            lx_d >= 9'd222 && lx_d < 9'd222 + energy_width &&
            ly_d >= 8'd12 && ly_d < 8'd14)
            ui_color = energy > 7'd20 ? P_GREEN : P_RED;
        if (state == `CF_STATE_PLAY &&
            lx_d >= 9'd222 && lx_d < 9'd290 &&
            ly_d >= 8'd23 && ly_d < 8'd25)
            ui_color = P_SHADOW;
        if (state == `CF_STATE_PLAY &&
            lx_d >= 9'd222 && lx_d < 9'd222 + magnet_width &&
            ly_d >= 8'd23 && ly_d < 8'd25)
            ui_color = magnet_on
                ? (repulse_active ? P_RED : P_CREAM) : P_CYAN;
        if (state == `CF_STATE_PLAY &&
            (flight_active || penalty_timer != 0) &&
            lx_d >= 9'd224 && lx_d < 9'd288 &&
            ly_d >= 8'd41 && ly_d < 8'd43)
            ui_color = P_SHADOW;
        if (state == `CF_STATE_PLAY &&
            (flight_active || penalty_timer != 0) &&
            lx_d >= 9'd224 && lx_d < 9'd224 + status_width &&
            ly_d >= 8'd41 && ly_d < 8'd43)
            ui_color = status_color;

        if (state == `CF_STATE_OVER &&
            lx_d >= 9'd56 && lx_d < 9'd264 &&
            ly_d >= 8'd48 && ly_d < 8'd178)
            ui_color = P_INK;
        if (state == `CF_STATE_OVER &&
            (lx_d == 9'd56 || lx_d == 9'd263 ||
             ly_d == 8'd48 || ly_d == 8'd177))
            ui_color = P_ORANGE;
    end

    always @(posedge clk) begin
        if (!resetn) begin
            lx_s0 <= 0;
            ly_s0 <= 0;
            lx_d <= 0;
            ly_d <= 0;
            scene_color_d <= P_INK;
            pet_hit_d <= 0;
            text_request_d <= 0;
            text_mode_d <= 0;
            text_gx_d <= 0;
            text_color_d <= P_CREAM;
            rgb <= scene_palette(P_INK);
        end else begin
            lx_s0 <= source_lx;
            ly_s0 <= source_ly;
            lx_d <= lx_s0;
            ly_d <= ly_s0;
            scene_color_d <= scene_color;
            pet_hit_d <= pet_hit;
            text_request_d <= text_request;
            text_mode_d <= text_mode;
            text_gx_d <= text_gx;
            text_color_d <= text_request_color;
            if (pet_hit_d && pet_index != 0)
                rgb <= pet_palette(pet_index);
            else if (text_on)
                rgb <= scene_palette(text_color_d);
            else
                rgb <= scene_palette(ui_color);
        end
    end
endmodule

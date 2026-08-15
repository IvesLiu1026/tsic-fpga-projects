`timescale 1ns / 1ps
`include "game/tetris_defs.vh"

// 640x480 active-video producer. Everything is drawn from coordinates and a
// 16-color indexed palette; there is no framebuffer or background bitmap.
// A single synchronous BSRAM stores compact 5x7 font rows.
module tetris_video (
    input  wire clk,
    input  wire resetn,
    output reg  [3:0] board_read_x,
    output reg  [4:0] board_read_y,
    input  wire [3:0] board_read_data,
    input  wire [2:0] current_piece,
    input  wire [1:0] current_rot,
    input  wire signed [4:0] current_x,
    input  wire signed [5:0] current_y,
    input  wire signed [5:0] ghost_y,
    input  wire [2:0] next_piece,
    input  wire [2:0] hold_piece,
    input  wire       hold_valid,
    input  wire       hold_used,
    input  wire       blitz_mode,
    input  wire [11:0] time_bcd,
    input  wire [1:0] das_setting,
    input  wire [1:0] arr_setting,
    input  wire [1:0] sdf_setting,
    input  wire [2:0] state,
    input  wire [19:0] clear_mask,
    input  wire [2:0] clear_phase,
    input  wire [27:0] score_bcd,
    input  wire [27:0] high_bcd,
    input  wire [11:0] lines_bcd,
    input  wire [7:0] level_bcd,
    output reg frame_tick,
    output reg out_axis_tvalid,
    input  wire out_axis_tready,
    output reg [23:0] out_axis_tdata,
    output reg [0:0] out_axis_tuser
);
    localparam [4:0] GL_0=5'd0,   GL_1=5'd1,   GL_2=5'd2;
    localparam [4:0] GL_A=5'd10,  GL_B=5'd11,  GL_C=5'd12;
    localparam [4:0] GL_D=5'd13,  GL_E=5'd14,  GL_G=5'd15;
    localparam [4:0] GL_H=5'd16,  GL_I=5'd17,  GL_L=5'd18;
    localparam [4:0] GL_M=5'd19,  GL_N=5'd20,  GL_O=5'd21;
    localparam [4:0] GL_P=5'd22,  GL_R=5'd23,  GL_S=5'd24;
    localparam [4:0] GL_T=5'd25,  GL_U=5'd26,  GL_V=5'd27;
    localparam [4:0] GL_F=5'd28,  GL_X=5'd29,  GL_Z=5'd30;
    localparam [4:0] GL_BLANK=5'd31;
    localparam integer BOARD_X = 176;
    localparam integer BOARD_Y = 96;

    reg [9:0] hcursor, vcursor;
    reg [9:0] px, py;
    reg       pipe_valid, pipe_sof;
    reg [3:0] pipe_cell;
    reg [7:0] frame_count;

    reg [3:0] source_cell;
    reg [3:0] source_col;
    reg [4:0] source_row;

    // BGR888 palette: empty, I, J, L, O, S, T, Z, ghost and UI colors.
    function [23:0] palette;
        input [3:0] index;
        begin
            case (index)
                4'd1:  palette = 24'hF2E627; // cyan
                4'd2:  palette = 24'hFE7C4D; // blue
                4'd3:  palette = 24'h439FFF; // orange
                4'd4:  palette = 24'h6DE6FF; // yellow
                4'd5:  palette = 24'hA6E22D; // green
                4'd6:  palette = 24'hFF5BC9; // magenta
                4'd7:  palette = 24'h6D4DFF; // red
                4'd8:  palette = 24'h6A6048; // ghost
                4'd9:  palette = 24'hFFF3DA; // hot white
                4'd10: palette = 24'hF5DF35; // neon cyan
                4'd11: palette = 24'hC634FF; // neon pink
                4'd12: palette = 24'h4B3027; // board grid
                4'd13: palette = 24'h281713; // panel
                4'd14: palette = 24'h17100B; // deep background
                default: palette = 24'h0F0907;
            endcase
        end
    endfunction

    function [15:0] shape_mask;
        input [2:0] piece;
        input [1:0] rot;
        begin
            case (piece)
                `TET_I: case (rot)
                    0: shape_mask = 16'h00f0; 1: shape_mask = 16'h4444;
                    2: shape_mask = 16'h0f00; default: shape_mask = 16'h2222;
                endcase
                `TET_J: case (rot)
                    0: shape_mask = 16'h0071; 1: shape_mask = 16'h0226;
                    2: shape_mask = 16'h0470; default: shape_mask = 16'h0322;
                endcase
                `TET_L: case (rot)
                    0: shape_mask = 16'h0074; 1: shape_mask = 16'h0622;
                    2: shape_mask = 16'h0170; default: shape_mask = 16'h0223;
                endcase
                `TET_O: shape_mask = 16'h0066;
                `TET_S: case (rot)
                    0: shape_mask = 16'h0036; 1: shape_mask = 16'h0462;
                    2: shape_mask = 16'h0360; default: shape_mask = 16'h0231;
                endcase
                `TET_T: case (rot)
                    0: shape_mask = 16'h0072; 1: shape_mask = 16'h0262;
                    2: shape_mask = 16'h0270; default: shape_mask = 16'h0232;
                endcase
                default: case (rot)
                    0: shape_mask = 16'h0063; 1: shape_mask = 16'h0264;
                    2: shape_mask = 16'h0630; default: shape_mask = 16'h0132;
                endcase
            endcase
        end
    endfunction

    function shape_pixel;
        input [2:0] piece;
        input [1:0] rot;
        input signed [6:0] lx;
        input signed [6:0] ly;
        reg [15:0] mask;
        reg [3:0] mask_row;
        begin
            mask = shape_mask(piece, rot);
            if (lx < 0 || lx > 3 || ly < 0 || ly > 3)
                shape_pixel = 1'b0;
            else begin
                case (ly[1:0])
                    2'd0: mask_row = mask[3:0];
                    2'd1: mask_row = mask[7:4];
                    2'd2: mask_row = mask[11:8];
                    default: mask_row = mask[15:12];
                endcase
                case (lx[1:0])
                    2'd0: shape_pixel = mask_row[0];
                    2'd1: shape_pixel = mask_row[1];
                    2'd2: shape_pixel = mask_row[2];
                    default: shape_pixel = mask_row[3];
                endcase
            end
        end
    endfunction

    // Fixed nibble selectors avoid synthesizing a 28-bit variable barrel
    // shifter for every HUD field.
    function [3:0] bcd7_digit;
        input [27:0] value;
        input [2:0] position;
        begin
            case (position)
                3'd0: bcd7_digit = value[27:24];
                3'd1: bcd7_digit = value[23:20];
                3'd2: bcd7_digit = value[19:16];
                3'd3: bcd7_digit = value[15:12];
                3'd4: bcd7_digit = value[11:8];
                3'd5: bcd7_digit = value[7:4];
                default: bcd7_digit = value[3:0];
            endcase
        end
    endfunction

    function [3:0] bcd3_digit;
        input [11:0] value;
        input [1:0] position;
        begin
            case (position)
                2'd0: bcd3_digit = value[11:8];
                2'd1: bcd3_digit = value[7:4];
                default: bcd3_digit = value[3:0];
            endcase
        end
    endfunction

    function [3:0] bcd2_digit;
        input [7:0] value;
        input position;
        begin
            bcd2_digit = position ? value[3:0] : value[7:4];
        end
    endfunction

    reg [23:0] scene_color;
    reg [3:0] cell_index;
    reg active_here, ghost_here, next_here;
    reg [2:0] preview_piece;
    reg text_here;
    reg [4:0] text_glyph;
    reg [5:0] text_lx, text_ly;
    reg [2:0] text_scale;
    reg [5:0] word_index;
    reg [3:0] decimal_digit;
    reg [9:0] lx10, ly10;
    reg [3:0] board_cx;
    reg [4:0] board_cy;
    reg signed [6:0] shape_lx, shape_ly;
    reg font_request;
    reg [2:0] font_col_request, font_row_request;
    reg [23:0] text_color;
    wire [4:0] font_bits;
    reg [23:0] scene_color_d, text_color_d;
    reg [2:0] font_col_d;
    reg text_valid_d, scene_valid_d, scene_sof_d;
    reg font_bit;
    wire advance = !out_axis_tvalid || out_axis_tready;
    wire [23:0] final_scene_color = (text_valid_d && font_bit)
        ? text_color_d : scene_color_d;

    font5x7_rom u_font (
        .clk(clk), .ce(advance), .glyph(text_glyph), .row(font_row_request),
        .bits(font_bits)
    );

    always @* begin
        case (font_col_d)
            3'd0: font_bit = font_bits[4];
            3'd1: font_bit = font_bits[3];
            3'd2: font_bit = font_bits[2];
            3'd3: font_bit = font_bits[1];
            default: font_bit = font_bits[0];
        endcase
    end

    always @(*) begin
        source_cell = 4'd0;
        source_col = 4'd0;
        source_row = 5'd0;
        board_read_x = 4'd0;
        board_read_y = 5'd0;
        if (hcursor >= BOARD_X && hcursor < BOARD_X+160 &&
            vcursor >= BOARD_Y && vcursor < BOARD_Y+320) begin
            source_col = (hcursor-BOARD_X) >> 4;
            source_row = (vcursor-BOARD_Y) >> 4;
            board_read_x = source_col;
            board_read_y = source_row;
            source_cell = board_read_data;
        end
    end

    always @(*) begin
        // Sparse procedural starfield, scanlines and horizon grid.
        scene_color = py[2:0] == 3'b000 ? 24'h130C09 : 24'h0F0907;
        if (py < 430 && ((px[7:2] ^ py[7:2]) == 6'h25) && px[1:0] == 0)
            scene_color = px[8] ? 24'h8D7F55 : 24'hC634FF;
        if (py >= 430) begin
            scene_color = py[3] ? 24'h17100B : 24'h1E130F;
            if (py[3:0] == 0 || ((px-320) & ((9'd480-py)>>1)) == 0)
                scene_color = 24'h492C30;
        end

        // Cabinet rails and header.
        if (px < 8 || px >= 632 || py < 8 || py >= 472)
            scene_color = 24'h281713;
        if (py >= 18 && py < 68 && px >= 24 && px < 616)
            scene_color = py[2:0] == 0 ? 24'h281713 : 24'h17100B;
        if ((py == 18 || py == 67) && px >= 24 && px < 616)
            scene_color = py == 18 ? 24'hF5DF35 : 24'hC634FF;

        // Playfield's three-layer neon bezel.
        if (px >= BOARD_X-8 && px < BOARD_X+168 && py >= BOARD_Y-8 && py < BOARD_Y+328)
            scene_color = 24'hC634FF;
        if (px >= BOARD_X-5 && px < BOARD_X+165 && py >= BOARD_Y-5 && py < BOARD_Y+325)
            scene_color = 24'hF5DF35;
        if (px >= BOARD_X-2 && px < BOARD_X+162 && py >= BOARD_Y-2 && py < BOARD_Y+322)
            scene_color = 24'h17100B;

        active_here = 1'b0;
        ghost_here = 1'b0;
        lx10 = 0;
        ly10 = 0;
        board_cx = 0;
        board_cy = 0;
        shape_lx = 0;
        shape_ly = 0;
        cell_index = (state == `TET_STATE_ATTRACT) ? 4'd0 : pipe_cell;

        if (px >= BOARD_X && px < BOARD_X+160 && py >= BOARD_Y && py < BOARD_Y+320) begin
            board_cx = (px-BOARD_X) >> 4;
            board_cy = (py-BOARD_Y) >> 4;
            shape_lx = $signed({1'b0, board_cx}) - current_x;
            shape_ly = $signed({1'b0, board_cy}) - current_y;
            active_here = shape_pixel(current_piece, current_rot, shape_lx, shape_ly) &&
                          state != `TET_STATE_ATTRACT && state != `TET_STATE_GAMEOVER;
            shape_ly = $signed({1'b0, board_cy}) - ghost_y;
            ghost_here = shape_pixel(current_piece, current_rot, shape_lx, shape_ly) &&
                         state != `TET_STATE_ATTRACT && state != `TET_STATE_GAMEOVER;

            if (active_here)
                cell_index = {1'b0, current_piece} + 1'b1;
            else if (cell_index == 0 && ghost_here)
                cell_index = 4'd8;

            if (clear_mask[board_cy] && state == `TET_STATE_CLEAR)
                cell_index = clear_phase[0] ? 4'd9 : 4'd10;

            if (cell_index == 0)
                scene_color = (px[3:0] == 0 || py[3:0] == 0) ? 24'h281713 : 24'h130C09;
            else if (cell_index == 8) begin
                scene_color = (px[3:0] < 2 || px[3:0] > 13 ||
                               py[3:0] < 2 || py[3:0] > 13) ? palette(8) : 24'h17100B;
            end else begin
                scene_color = palette(cell_index);
                if (px[3:0] == 0 || py[3:0] == 0 || px[3:0] == 15 || py[3:0] == 15)
                    scene_color = 24'h281713;
                else if (px[3:0] == 1 || py[3:0] == 1)
                    scene_color = 24'hFFF3DA;
            end
        end

        // HUD panel and the shared 4x4 NEXT/HOLD preview datapath.
        if (px >= 368 && px < 584 && py >= 88 && py < 424)
            if (px == 368 || px == 583 || py == 88 || py == 423)
                scene_color = 24'h492C30;
        if (px >= 56 && px < 160 && py >= 88 && py < 216)
            if (px == 56 || px == 159 || py == 88 || py == 215)
                scene_color = 24'h492C30;
        next_here = 1'b0;
        preview_piece = next_piece;
        if ((px >= 400 && px < 464 && py >= 136 && py < 200) ||
            (hold_valid && px >= 80 && px < 144 && py >= 136 && py < 200)) begin
            if (px < 176) begin
                lx10 = (px-80) >> 4;
                ly10 = (py-136) >> 4;
                preview_piece = hold_piece;
            end else begin
                lx10 = (px-400) >> 4;
                ly10 = (py-136) >> 4;
            end
            next_here = shape_pixel(preview_piece, 2'd0,
                                    $signed({3'd0, lx10[3:0]}),
                                    $signed({3'd0, ly10[3:0]}));
            if (next_here) begin
                scene_color = hold_used && px < 176 ? 24'h6A6048 :
                              palette({1'b0,preview_piece}+1'b1);
                if (px[3:0] == 0 || py[3:0] == 8 || px[3:0] == 15 || py[3:0] == 7)
                    scene_color = 24'h281713;
            end
        end

        // Select one BSRAM-backed 5x7 glyph. Character pitch is 8/16/32px.
        text_here = 1'b0;
        text_glyph = GL_BLANK;
        text_lx = 0;
        text_ly = 0;
        text_scale = 0;
        word_index = 0;
        decimal_digit = 0;

        // HUD labels.
        if (px >= 384 && px < 416 && py >= 104 && py < 111) begin
            word_index=(px-384)>>3;
            case(word_index) 0:text_glyph=GL_N;1:text_glyph=GL_E;2:text_glyph=GL_X;3:text_glyph=GL_T;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-384)&7; text_ly=py-104; text_scale=0; text_here=1'b1;
        end
        if (px >= 72 && px < 104 && py >= 104 && py < 111) begin
            word_index=(px-72)>>3;
            case(word_index) 0:text_glyph=GL_H;1:text_glyph=GL_O;2:text_glyph=GL_L;3:text_glyph=GL_D;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-72)&7; text_ly=py-104; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 424 && py >= 216 && py < 223) begin
            word_index=(px-384)>>3;
            case(word_index) 0:text_glyph=GL_S;1:text_glyph=GL_C;2:text_glyph=GL_O;3:text_glyph=GL_R;4:text_glyph=GL_E;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-384)&7; text_ly=py-216; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 440 && py >= 232 && py < 239) begin
            word_index=(px-384)>>3;
            if (word_index < 7) begin
                decimal_digit=bcd7_digit(score_bcd, word_index[2:0]);
                text_glyph={1'b0, decimal_digit};
            end
            text_lx=(px-384)&7; text_ly=py-232; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 424 && py >= 264 && py < 271) begin
            word_index=(px-384)>>3;
            case(word_index) 0:text_glyph=GL_L;1:text_glyph=GL_E;2:text_glyph=GL_V;3:text_glyph=GL_E;4:text_glyph=GL_L;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-384)&7; text_ly=py-264; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 400 && py >= 280 && py < 287) begin
            word_index=(px-384)>>3;
            decimal_digit=bcd2_digit(level_bcd, word_index[0]); text_glyph={1'b0, decimal_digit};
            text_lx=(px-384)&7; text_ly=py-280; text_scale=0; text_here=1'b1;
        end
        if (px >= 456 && px < 496 && py >= 264 && py < 271) begin
            word_index=(px-456)>>3;
            case(word_index) 0:text_glyph=GL_L;1:text_glyph=GL_I;2:text_glyph=GL_N;3:text_glyph=GL_E;4:text_glyph=GL_S;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-456)&7; text_ly=py-264; text_scale=0; text_here=1'b1;
        end
        if (px >= 456 && px < 480 && py >= 280 && py < 287) begin
            word_index=(px-456)>>3;
            decimal_digit=bcd3_digit(lines_bcd, word_index[1:0]); text_glyph={1'b0, decimal_digit};
            text_lx=(px-456)&7; text_ly=py-280; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 416 && py >= 312 && py < 319) begin
            word_index=(px-384)>>3;
            case(word_index) 0:text_glyph=GL_H;1:text_glyph=GL_I;2:text_glyph=GL_G;3:text_glyph=GL_H;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-384)&7; text_ly=py-312; text_scale=0; text_here=1'b1;
        end
        if (px >= 384 && px < 440 && py >= 328 && py < 335) begin
            word_index=(px-384)>>3;
            if(word_index<7) begin decimal_digit=bcd7_digit(high_bcd, word_index[2:0]); text_glyph={1'b0, decimal_digit}; end
            text_lx=(px-384)&7; text_ly=py-328; text_scale=0; text_here=1'b1;
        end
        if (blitz_mode && px >= 456 && px < 488 && py >= 312 && py < 319) begin
            word_index=(px-456)>>3;
            case(word_index) 0:text_glyph=GL_T;1:text_glyph=GL_I;2:text_glyph=GL_M;3:text_glyph=GL_E;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-456)&7; text_ly=py-312; text_scale=0; text_here=1'b1;
        end
        if (blitz_mode && px >= 456 && px < 480 && py >= 328 && py < 335) begin
            word_index=(px-456)>>3;
            decimal_digit=bcd3_digit(time_bcd, word_index[1:0]); text_glyph={1'b0, decimal_digit};
            text_lx=(px-456)&7; text_ly=py-328; text_scale=0; text_here=1'b1;
        end
        // Attract screen replaces the board focus with a poster-like marquee.
        if (state == `TET_STATE_ATTRACT) begin
            if (px >= 232 && px < 408 && py >= 104 && py < 118) begin
                word_index=(px-232)>>4;
                case(word_index)
                    0:text_glyph=GL_T;1:text_glyph=GL_S;2:text_glyph=GL_I;3:text_glyph=GL_C;
                    5:text_glyph=GL_A;6:text_glyph=GL_R;7:text_glyph=GL_C;8:text_glyph=GL_A;
                    9:text_glyph=GL_D;10:text_glyph=GL_E;default:text_glyph=GL_BLANK;
                endcase
                text_lx=(px-232)&15; text_ly=py-104; text_scale=1; text_here=1'b1;
            end
            if (px >= 224 && px < 416 && py >= 176 && py < 204) begin
                word_index=(px-224)>>5;
                case(word_index) 0:text_glyph=GL_T;1:text_glyph=GL_E;2:text_glyph=GL_T;3:text_glyph=GL_R;4:text_glyph=GL_I;5:text_glyph=GL_S;default:text_glyph=GL_BLANK; endcase
                text_lx=(px-224)&31; text_ly=py-176; text_scale=2; text_here=1'b1;
            end
            if (frame_count[5] && px >= 240 && px < 400 && py >= 272 && py < 286) begin
                word_index=(px-240)>>4;
                case(word_index)
                    0:text_glyph=GL_P;1:text_glyph=GL_R;2:text_glyph=GL_E;3:text_glyph=GL_S;4:text_glyph=GL_S;
                    6:text_glyph=GL_B;7:text_glyph=GL_T;8:text_glyph=GL_N;9:text_glyph=GL_2;default:text_glyph=GL_BLANK;
                endcase
                text_lx=(px-240)&15; text_ly=py-272; text_scale=1; text_here=1'b1;
            end
            if (px >= 240 && px < 400 && py >= 304 && py < 311) begin
                word_index=(px-240)>>3;
                case(word_index)
                    0:text_glyph=GL_B;1:text_glyph=GL_1;3:text_glyph=GL_M;4:text_glyph=GL_O;5:text_glyph=GL_D;6:text_glyph=GL_E;
                    8:text_glyph=blitz_mode?GL_B:GL_M;9:text_glyph=blitz_mode?GL_L:GL_A;
                    10:text_glyph=blitz_mode?GL_I:GL_R;11:text_glyph=blitz_mode?GL_T:GL_A;
                    12:text_glyph=blitz_mode?GL_Z:GL_T;13:text_glyph=blitz_mode?GL_BLANK:GL_H;
                    14:text_glyph=blitz_mode?GL_BLANK:GL_O;15:text_glyph=blitz_mode?GL_BLANK:GL_N;default:text_glyph=GL_BLANK;
                endcase
                text_lx=(px-240)&7; text_ly=py-304; text_scale=0; text_here=1'b1;
            end
            if (px >= 224 && px < 352 && py >= 328 && py < 335) begin
                word_index=(px-224)>>3;
                case(word_index)
                    0:text_glyph=GL_D;1:text_glyph=GL_A;2:text_glyph=GL_S;3:text_glyph={3'd0,das_setting};
                    5:text_glyph=GL_A;6:text_glyph=GL_R;7:text_glyph=GL_R;8:text_glyph={3'd0,arr_setting};
                    10:text_glyph=GL_S;11:text_glyph=GL_D;12:text_glyph=GL_F;13:text_glyph={3'd0,sdf_setting};
                    default:text_glyph=GL_BLANK;
                endcase
                text_lx=(px-224)&7; text_ly=py-328; text_scale=0; text_here=1'b1;
            end
        end

        // Centered pause/game-over glass. Board stays visible underneath.
        if ((state == `TET_STATE_PAUSE || state == `TET_STATE_GAMEOVER) &&
            px >= 192 && px < 320 && py >= 224 && py < 288)
            scene_color = px[2] ? 24'h17100B : 24'h281713;
        if (state == `TET_STATE_PAUSE && px >= 208 && px < 304 && py >= 244 && py < 258) begin
            word_index=(px-208)>>4;
            case(word_index) 0:text_glyph=GL_P;1:text_glyph=GL_A;2:text_glyph=GL_U;3:text_glyph=GL_S;4:text_glyph=GL_E;5:text_glyph=GL_D;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-208)&15; text_ly=py-244; text_scale=1; text_here=1'b1;
        end
        if (state == `TET_STATE_GAMEOVER && px >= 192 && px < 336 && py >= 244 && py < 258) begin
            word_index=(px-192)>>4;
            case(word_index) 0:text_glyph=GL_G;1:text_glyph=GL_A;2:text_glyph=GL_M;3:text_glyph=GL_E;5:text_glyph=GL_O;6:text_glyph=GL_V;7:text_glyph=GL_E;8:text_glyph=GL_R;default:text_glyph=GL_BLANK; endcase
            text_lx=(px-192)&15; text_ly=py-244; text_scale=1; text_here=1'b1;
        end

        font_col_request = text_lx >> text_scale;
        font_row_request = text_ly >> text_scale;
        font_request = text_here && (font_col_request < 5) &&
                       (font_row_request < 7) && (text_glyph != GL_BLANK);
        text_color = state == `TET_STATE_ATTRACT && py >= 176 ?
                     (frame_count[4] ? 24'hF5DF35 : 24'hC634FF) : 24'hFFF3DA;
    end

    always @(posedge clk) begin
        if (!resetn) begin
            hcursor <= 0;
            vcursor <= 0;
            px <= 0;
            py <= 0;
            pipe_valid <= 0;
            pipe_sof <= 0;
            pipe_cell <= 0;
            scene_color_d <= 0;
            text_color_d <= 0;
            font_col_d <= 0;
            text_valid_d <= 0;
            scene_valid_d <= 0;
            scene_sof_d <= 0;
            frame_count <= 0;
            frame_tick <= 0;
            out_axis_tvalid <= 0;
            out_axis_tdata <= 0;
            out_axis_tuser <= 0;
        end else if (advance) begin
            out_axis_tvalid <= scene_valid_d;
            out_axis_tdata <= final_scene_color;
            out_axis_tuser[0] <= scene_sof_d;

            scene_color_d <= scene_color;
            text_color_d <= text_color;
            font_col_d <= font_col_request;
            text_valid_d <= font_request;
            scene_valid_d <= pipe_valid;
            scene_sof_d <= pipe_sof;

            pipe_valid <= 1'b1;
            pipe_sof <= hcursor == 0 && vcursor == 0;
            pipe_cell <= source_cell;
            px <= hcursor;
            py <= vcursor;
            frame_tick <= hcursor == 0 && vcursor == 0;

            if (hcursor == 639) begin
                hcursor <= 0;
                if (vcursor == 479) begin
                    vcursor <= 0;
                    frame_count <= frame_count + 1'b1;
                end else begin
                    vcursor <= vcursor + 1'b1;
                end
            end else begin
                hcursor <= hcursor + 1'b1;
            end
        end else begin
            frame_tick <= 1'b0;
        end
    end
endmodule

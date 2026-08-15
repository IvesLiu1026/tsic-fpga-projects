`timescale 1ns/1ps
`include "game/pet_run_defs.vh"

module pet_run_renderer (
    input  wire        clk,
    input  wire        resetn,
    input  wire [9:0]  pixel_x,
    input  wire [8:0]  pixel_y,
    input  wire [1:0]  state,
    input  wire [15:0] frame_id,
    input  wire [11:0] player_y_q4,
    input  wire signed [8:0] player_vy_q4,
    input  wire [1:0]  jump_count,
    input  wire [5:0]  slide_timer,
    input  wire [6:0]  inv_timer,
    input  wire        shield,
    input  wire [8:0]  magnet_timer,
    input  wire [8:0]  double_timer,
    input  wire [4:0]  spin_timer,
    input  wire [13:0] energy_q4,
    input  wire [6:0]  combo,
    input  wire [27:0] score_bcd,
    input  wire [11:0] jelly_bcd,
    input  wire [9:0]  scroll,
    input  wire [4:0]  collect_flash,
    input  wire [4:0]  hit_flash,
    input  wire [6:0]  pattern_flash,
    input  wire        pattern_active,
    input  wire [3:0]  pattern_id,
    input  wire signed [11:0] pattern_origin,
    input  wire [17:0] jelly_collected,
    input  wire [2:0]  hazard_hit,
    input  wire        power_present,
    input  wire [1:0]  power_kind,
    input  wire        power_got,
    input  wire        food_present,
    input  wire        food_got,
    input  wire [2:0]  route_valid,
    input  wire [26:0] route_base_bus,
    input  wire [14:0] route_count_bus,
    input  wire [11:0] route_profile_bus,
    input  wire [2:0]  hazard_valid,
    input  wire [8:0]  hazard_type_bus,
    input  wire [26:0] hazard_x_bus,
    input  wire [20:0] hazard_width_bus,
    input  wire [8:0]  power_xoff,
    input  wire [8:0]  food_xoff,
    output reg  [23:0] rgb
);
    // World/UI pixels travel through the renderer as compact palette indices.
    // Expanding to RGB only at the output register avoids duplicating a wide
    // 24-bit priority mux for every piece of scenery and every object.
    localparam [4:0] P_SKY           = 5'd0;
    localparam [4:0] P_SKY2          = 5'd1;
    localparam [4:0] P_CREAM         = 5'd2;
    localparam [4:0] P_GOLD          = 5'd3;
    localparam [4:0] P_ORANGE        = 5'd4;
    localparam [4:0] P_CORAL         = 5'd5;
    localparam [4:0] P_PLUM          = 5'd6;
    localparam [4:0] P_DEEP          = 5'd7;
    localparam [4:0] P_INK           = 5'd8;
    localparam [4:0] P_MINT          = 5'd9;
    localparam [4:0] P_SMOKE         = 5'd10;
    localparam [4:0] P_BLUE          = 5'd11;
    localparam [4:0] P_BERRY         = 5'd12;
    localparam [4:0] P_GRAPE         = 5'd13;
    localparam [4:0] P_HAZARD        = 5'd14;
    localparam [4:0] P_HAZARD_D      = 5'd15;
    localparam [4:0] P_GLASS         = 5'd16;
    localparam [4:0] P_MARKET        = 5'd17;
    localparam [4:0] P_MOON          = 5'd18;
    localparam [4:0] P_FAR           = 5'd19;
    localparam [4:0] P_NEAR          = 5'd20;
    localparam [4:0] P_STONE         = 5'd21;
    localparam [4:0] P_GROUND_DETAIL = 5'd22;
    localparam [4:0] P_SHADOW        = 5'd23;
    localparam [4:0] P_FOOD_D        = 5'd24;

    wire [8:0] pixel_lx = pixel_x[9:1];
    wire [7:0] pixel_ly = pixel_y[8:1];
    wire signed [12:0] pixel_local_x =
        $signed({1'b0,pixel_lx})-$signed(pattern_origin);
    reg [8:0] lx_s0;
    reg [7:0] ly_s0;
    reg signed [12:0] local_x_s0;
    wire [8:0] lx = lx_s0;
    wire [7:0] ly = ly_s0;
    wire signed [12:0] local_x = local_x_s0;
    wire [7:0] player_y = player_y_q4[11:4];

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

    function [23:0] scene_palette;
        input [4:0] index;
        begin
            case (index)
                P_SKY:           scene_palette=24'h262349;
                P_SKY2:          scene_palette=24'h3B315B;
                P_CREAM:         scene_palette=24'hF6E8C8;
                P_GOLD:          scene_palette=24'hFFC84A;
                P_ORANGE:        scene_palette=24'hF09A45;
                P_CORAL:         scene_palette=24'hFF735E;
                P_PLUM:          scene_palette=24'h442B52;
                P_DEEP:          scene_palette=24'h17152C;
                P_INK:           scene_palette=24'h101020;
                P_MINT:          scene_palette=24'h75D6BA;
                P_SMOKE:         scene_palette=24'h8C7F9A;
                P_BLUE:          scene_palette=24'h76B9E5;
                P_BERRY:         scene_palette=24'hFF6680;
                P_GRAPE:         scene_palette=24'h9D7BE8;
                P_HAZARD:        scene_palette=24'hA94755;
                P_HAZARD_D:      scene_palette=24'h352033;
                P_GLASS:         scene_palette=24'h9EF3DF;
                P_MARKET:        scene_palette=24'h29223D;
                P_MOON:          scene_palette=24'hF2C873;
                P_FAR:           scene_palette=24'h30294B;
                P_NEAR:          scene_palette=24'h3A3150;
                P_STONE:         scene_palette=24'h46334D;
                P_GROUND_DETAIL: scene_palette=24'h302943;
                P_SHADOW:        scene_palette=24'h0D0C1B;
                P_FOOD_D:        scene_palette=24'hBD683D;
                default:         scene_palette=24'h000000;
            endcase
        end
    endfunction

    function [7:0] message_char;
        input [4:0] message;
        input [4:0] index;
        begin
            message_char = " ";
            case (message)
                0:case(index) 0:message_char="P";1:message_char="E";2:message_char="T";
                    4:message_char="R";5:message_char="U";6:message_char="N";default:message_char=" ";endcase
                1:case(index) 0:message_char="S";1:message_char="W";2:message_char="E";3:message_char="E";
                    4:message_char="T";6:message_char="R";7:message_char="O";8:message_char="U";
                    9:message_char="T";10:message_char="E";default:message_char=" ";endcase
                2:case(index) 0:message_char="P";1:message_char="R";2:message_char="E";3:message_char="S";
                    4:message_char="S";6:message_char="J";7:message_char="U";8:message_char="M";
                    9:message_char="P";default:message_char=" ";endcase
                3:case(index) 0:message_char="S";1:message_char="C";2:message_char="O";
                    3:message_char="R";4:message_char="E";default:message_char=" ";endcase
                4:case(index) 0:message_char="J";1:message_char="E";2:message_char="L";
                    3:message_char="L";4:message_char="Y";default:message_char=" ";endcase
                5:case(index) 0:message_char="E";1:message_char="N";2:message_char="E";
                    3:message_char="R";4:message_char="G";5:message_char="Y";default:message_char=" ";endcase
                6:case(index) 0:message_char="P";1:message_char="A";2:message_char="U";
                    3:message_char="S";4:message_char="E";5:message_char="D";default:message_char=" ";endcase
                7:case(index) 0:message_char="B";1:message_char="T";2:message_char="N";3:message_char="5";
                    5:message_char="R";6:message_char="E";7:message_char="S";8:message_char="U";
                    9:message_char="M";10:message_char="E";default:message_char=" ";endcase
                8:case(index) 0:message_char="R";1:message_char="U";2:message_char="N";4:message_char="O";
                    5:message_char="V";6:message_char="E";7:message_char="R";default:message_char=" ";endcase
                10:case(index) 0:message_char="J";1:message_char="U";2:message_char="M";3:message_char="P";
                    5:message_char="J";6:message_char="U";7:message_char="M";8:message_char="P";
                    10:message_char="/";12:message_char="S";13:message_char="L";14:message_char="I";
                    15:message_char="D";16:message_char="E";default:message_char=" ";endcase
                11:case(index) 0:message_char="P";1:message_char="O";2:message_char="W";
                    3:message_char="E";4:message_char="R";default:message_char=" ";endcase
                12:case(index) 0:message_char="D";1:message_char="A";2:message_char="N";
                    3:message_char="G";4:message_char="E";5:message_char="R";default:message_char=" ";endcase
                default:message_char=" ";
            endcase
        end
    endfunction

    function [3:0] bcd7_at;
        input [27:0] value;
        input [2:0] index;
        begin
            case(index)
                0:bcd7_at=value[27:24]; 1:bcd7_at=value[23:20];
                2:bcd7_at=value[19:16]; 3:bcd7_at=value[15:12];
                4:bcd7_at=value[11:8]; 5:bcd7_at=value[7:4];
                default:bcd7_at=value[3:0];
            endcase
        end
    endfunction

    function [7:0] profile_y;
        input [3:0] profile;
        input [4:0] index;
        begin
            profile_y=170;
            case(profile)
                `PR_PROFILE_LINE:profile_y=183;
                `PR_PROFILE_L7:case(index)0:profile_y=170;1:profile_y=155;2:profile_y=145;
                    3:profile_y=140;4:profile_y=145;5:profile_y=155;default:profile_y=170;endcase
                `PR_PROFILE_L6:case(index)0:profile_y=170;1:profile_y=153;2:profile_y=143;
                    3:profile_y=143;4:profile_y=153;default:profile_y=170;endcase
                `PR_PROFILE_L5:case(index)0:profile_y=170;1:profile_y=151;2:profile_y=142;
                    3:profile_y=151;default:profile_y=170;endcase
                `PR_PROFILE_H8:case(index)0:profile_y=166;1:profile_y=143;2:profile_y=123;
                    3:profile_y=108;4:profile_y=108;5:profile_y=123;6:profile_y=143;default:profile_y=166;endcase
                `PR_PROFILE_H9:case(index)0:profile_y=170;1:profile_y=148;2:profile_y=130;
                    3:profile_y=115;4:profile_y=108;5:profile_y=115;6:profile_y=130;
                    7:profile_y=148;default:profile_y=170;endcase
                `PR_PROFILE_G8:case(index)0:profile_y=170;1:profile_y=142;2:profile_y=119;
                    3:profile_y=104;4:profile_y=104;5:profile_y=119;6:profile_y=142;default:profile_y=170;endcase
                `PR_PROFILE_H7:case(index)0:profile_y=168;1:profile_y=144;2:profile_y=125;
                    3:profile_y=112;4:profile_y=125;5:profile_y=144;default:profile_y=168;endcase
                `PR_PROFILE_G7:case(index)0:profile_y=168;1:profile_y=141;2:profile_y=120;
                    3:profile_y=108;4:profile_y=120;5:profile_y=141;default:profile_y=168;endcase
                `PR_PROFILE_LOW4:case(index)0:profile_y=170;1:profile_y=153;
                    2:profile_y=153;default:profile_y=170;endcase
                default:profile_y=170;
            endcase
        end
    endfunction

    function [1:0] jelly_kind;
        input [3:0] pid;
        input [4:0] index;
        reg [5:0] value;
        begin
            value=pid+index;
            if(value>=24)value=value-24;
            if(value>=12)value=value-12;
            if(value>=6)value=value-6;
            if(value>=3)value=value-3;
            jelly_kind=value[1:0];
        end
    endfunction

    reg [4:0] scene_color;
    reg signed [10:0] dx, dy;
    reg [10:0] abs_x, abs_y;
    reg [3:0] route_profile;
    reg route_selected;
    reg [8:0] route_phase;
    reg [3:0] route_profile_next;
    reg route_selected_next;
    reg [8:0] route_phase_next;
    reg [4:0] candidate;
    reg [4:0] global_index;
    reg [4:0] prefix;
    reg [4:0] prefix_next;
    reg [7:0] center_y;
    reg [1:0] kind;
    reg [2:0] hazard_kind;
    reg [6:0] hazard_width;
    reg hazard_selected;
    reg [6:0] hazard_phase;
    reg [2:0] hazard_kind_next;
    reg [6:0] hazard_width_next;
    reg hazard_selected_next;
    reg [6:0] hazard_phase_next;
    reg [7:0] far_x, near_x;
    reg [7:0] far_top, near_top;
    reg [6:0] energy_width;
    reg text_request;
    reg [1:0] text_mode;
    reg [4:0] text_message;
    reg [4:0] text_index;
    reg [2:0] text_gx, text_gy;
    reg [4:0] text_request_color;
    reg [27:0] text_bcd7;
    reg [11:0] text_bcd3;
    reg [7:0] text_char;

    reg pet_hit;
    reg [1:0] pet_frame;
    reg [4:0] pet_src_x, pet_src_y;
    reg [11:0] pet_addr;
    wire [3:0] pet_index;
    reg [4:0] scene_color_d;
    reg pet_hit_d;
    reg [8:0] lx_d;
    reg [7:0] ly_d;
    reg [4:0] ui_color;
    reg signed [10:0] ui_dx, ui_dy;
    reg [10:0] ui_abs_x, ui_abs_y;
    wire [5:0] font_slot;
    wire [4:0] font_row_bits;
    reg text_request_d;
    reg [2:0] text_gx_d;
    reg [4:0] text_color_d;
    wire font_on = text_request_d && font_row_bits[3'd4-text_gx_d];
    wire [4:0] nonpet_index = font_on ? text_color_d : ui_color;

    wire [8:0] route_base0 = route_base_bus[8:0];
    wire [8:0] route_base1 = route_base_bus[17:9];
    wire [8:0] route_base2 = route_base_bus[26:18];
    wire [4:0] route_count0 = route_count_bus[4:0];
    wire [4:0] route_count1 = route_count_bus[9:5];
    wire [4:0] route_count2 = route_count_bus[14:10];
    wire [3:0] route_profile0 = route_profile_bus[3:0];
    wire [3:0] route_profile1 = route_profile_bus[7:4];
    wire [3:0] route_profile2 = route_profile_bus[11:8];
    wire [2:0] hazard_kind0 = hazard_type_bus[2:0];
    wire [2:0] hazard_kind1 = hazard_type_bus[5:3];
    wire [2:0] hazard_kind2 = hazard_type_bus[8:6];
    wire [8:0] hazard_xoff0 = hazard_x_bus[8:0];
    wire [8:0] hazard_xoff1 = hazard_x_bus[17:9];
    wire [8:0] hazard_xoff2 = hazard_x_bus[26:18];
    wire [6:0] hazard_width0 = hazard_width_bus[6:0];
    wire [6:0] hazard_width1 = hazard_width_bus[13:7];
    wire [6:0] hazard_width2 = hazard_width_bus[20:14];
    wire signed [12:0] route_probe_x = pixel_local_x+13'sd8;
    wire signed [12:0] route_delta0 =
        route_probe_x-$signed({4'd0,route_base0});
    wire signed [12:0] route_delta1 =
        route_probe_x-$signed({4'd0,route_base1});
    wire signed [12:0] route_delta2 =
        route_probe_x-$signed({4'd0,route_base2});
    wire route_match0 = route_valid[0] && route_count0!=0 &&
        !route_delta0[12] &&
        route_delta0<$signed({4'd0,route_count0,4'd0});
    wire route_match1 = route_valid[1] && route_count1!=0 &&
        !route_delta1[12] &&
        route_delta1<$signed({4'd0,route_count1,4'd0});
    wire route_match2 = route_valid[2] && route_count2!=0 &&
        !route_delta2[12] &&
        route_delta2<$signed({4'd0,route_count2,4'd0});
    wire signed [12:0] hazard_delta0 =
        pixel_local_x-$signed({4'd0,hazard_xoff0});
    wire signed [12:0] hazard_delta1 =
        pixel_local_x-$signed({4'd0,hazard_xoff1});
    wire signed [12:0] hazard_delta2 =
        pixel_local_x-$signed({4'd0,hazard_xoff2});
    wire hazard_match0 = hazard_valid[0] && !hazard_hit[0] &&
        !hazard_delta0[12] &&
        hazard_delta0<$signed({6'd0,hazard_width0});
    wire hazard_match1 = hazard_valid[1] && !hazard_hit[1] &&
        !hazard_delta1[12] &&
        hazard_delta1<$signed({6'd0,hazard_width1});
    wire hazard_match2 = hazard_valid[2] && !hazard_hit[2] &&
        !hazard_delta2[12] &&
        hazard_delta2<$signed({6'd0,hazard_width2});

    // Stage 0 only decides which compact descriptor owns the incoming pixel.
    // Shape/profile work happens from these registers on the following clock.
    always @* begin
        route_selected_next=1'b0;
        route_phase_next=9'd0;
        route_profile_next=4'd0;
        prefix_next=5'd0;
        if(pattern_active) begin
            if(route_match2) begin
                route_selected_next=1'b1;
                route_phase_next=route_delta2[8:0];
                route_profile_next=route_profile2;
                prefix_next=route_count0+route_count1;
            end else if(route_match1) begin
                route_selected_next=1'b1;
                route_phase_next=route_delta1[8:0];
                route_profile_next=route_profile1;
                prefix_next=route_count0;
            end else if(route_match0) begin
                route_selected_next=1'b1;
                route_phase_next=route_delta0[8:0];
                route_profile_next=route_profile0;
                prefix_next=5'd0;
            end
        end

        hazard_selected_next=1'b0;
        hazard_kind_next=3'd0;
        hazard_width_next=7'd0;
        hazard_phase_next=7'd0;
        if(pattern_active) begin
            if(hazard_match2) begin
                hazard_selected_next=1'b1;
                hazard_kind_next=hazard_kind2;
                hazard_width_next=hazard_width2;
                hazard_phase_next=hazard_delta2[6:0];
            end else if(hazard_match1) begin
                hazard_selected_next=1'b1;
                hazard_kind_next=hazard_kind1;
                hazard_width_next=hazard_width1;
                hazard_phase_next=hazard_delta1[6:0];
            end else if(hazard_match0) begin
                hazard_selected_next=1'b1;
                hazard_kind_next=hazard_kind0;
                hazard_width_next=hazard_width0;
                hazard_phase_next=hazard_delta0[6:0];
            end
        end
    end

    pet_index_rom u_pet_rom(.clk(clk),.addr(pet_addr),.data(pet_index));
    font5x7_ascii_map u_font_map(.ascii(text_char),.glyph_slot(font_slot));
    font5x7_rom u_font_rom(
        .clk(clk),.glyph_slot(font_slot),.row(text_gy),.row_bits(font_row_bits)
    );

    task offer_message;
        input [4:0] message;
        input [8:0] ox;
        input [7:0] oy;
        input [1:0] scale_shift;
        input [4:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [2:0] gx;
        reg [7:0] gy_full;
        begin
            if(lx>=ox && ly>=oy) begin
                rx=lx-ox;
                ry=ly-oy;
                gx=(rx>>scale_shift)&3'b111;
                gy_full=ry>>scale_shift;
                if(gy_full<7 && gx<5) begin
                    text_request=1'b1;
                    text_mode=2'd0;
                    text_message=message;
                    text_index=rx>>(3+scale_shift);
                    text_gx=gx;
                    text_gy=gy_full[2:0];
                    text_request_color=color;
                end
            end
        end
    endtask

    task offer_digits7;
        input [27:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [1:0] scale_shift;
        input [4:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [2:0] gx;
        reg [7:0] gy_full;
        reg [4:0] index;
        begin
            if(lx>=ox && ly>=oy) begin
                rx=lx-ox;
                ry=ly-oy;
                gx=(rx>>scale_shift)&3'b111;
                gy_full=ry>>scale_shift;
                index=rx>>(3+scale_shift);
                if(index<7 && gy_full<7 && gx<5) begin
                    text_request=1'b1;
                    text_mode=2'd1;
                    text_index=index;
                    text_gx=gx;
                    text_gy=gy_full[2:0];
                    text_bcd7=value;
                    text_request_color=color;
                end
            end
        end
    endtask

    task offer_digits3;
        input [11:0] value;
        input [8:0] ox;
        input [7:0] oy;
        input [4:0] color;
        reg [8:0] rx;
        reg [7:0] ry;
        reg [4:0] index;
        begin
            if(lx>=ox && ly>=oy) begin
                rx=lx-ox;
                ry=ly-oy;
                index=rx>>3;
                if(index<3 && rx[2:0]<5 && ry<7) begin
                    text_request=1'b1;
                    text_mode=2'd2;
                    text_index=index;
                    text_gx=rx[2:0];
                    text_gy=ry[2:0];
                    text_bcd3=value;
                    text_request_color=color;
                end
            end
        end
    endtask

    always @* begin
        scene_color=P_SKY;
        dx=0; dy=0; abs_x=0; abs_y=0;
        candidate=5'd0;
        global_index=5'd0;
        center_y=8'd0;
        kind=2'd0;
        far_x=lx[7:0]+scroll[7:4];
        near_x=lx[7:0]+scroll[7:2];
        far_top=76+(far_x[5:3]);
        near_top=105+(near_x[4:2]);
        text_request=1'b0;
        text_mode=2'd0;
        text_message=5'd0;
        text_index=5'd0;
        text_gx=3'd0;
        text_gy=3'd0;
        text_request_color=P_CREAM;
        text_bcd7=28'd0;
        text_bcd3=12'd0;
        text_char=" ";

        if(ly>=72) scene_color=P_SKY2;
        if(ly>=150) scene_color=P_MARKET;
        if(ly>=198) scene_color=P_DEEP;
        if(ly==197) scene_color=P_CORAL;

        if(ly<70 && ((lx[5:0]+ly[5:0]+scroll[7:5])==6'd17 ||
                     (lx[5:0]^ly[5:0])==6'd45))
            scene_color=(frame_id[5] ? P_CREAM : P_SMOKE);

        if(lx>=276 && lx<301 && ly>=17 && ly<51 &&
           !(lx<288 && ly<43) &&
           !((lx<281 || lx>297) && (ly<22 || ly>47)))
            scene_color=P_MOON;

        if(ly>=far_top && ly<112 && far_x[5:0]<45)
            scene_color=P_FAR;
        if(ly>=near_top && ly<150 && near_x[4:0]<25)
            scene_color=P_NEAR;
        if(ly>=150 && ly<198 && ((((lx+scroll)&10'h01F)<3) || (ly[4:0]==5'd9)))
            scene_color=P_STONE;
        if(ly>=198 && (((lx+{scroll,1'b0})&11'h01F)<18) && ly[3:0]==4'd5)
            scene_color=P_GROUND_DETAIL;

        // Shield and magnet use sparse geometric auras, never the same bubble
        // language as collectible POWER objects.
        if(state==`PR_STATE_PLAY && shield &&
           lx>=44 && lx<84 && ly>=player_y-4 && ly<player_y+37 &&
           (lx==44 || lx==83 || ly==player_y-4 || ly==player_y+36))
            scene_color=P_MINT;
        if(state==`PR_STATE_PLAY && magnet_timer!=0 &&
           lx>=39 && lx<91 && ly>=player_y-9 && ly<player_y+42 &&
           ((lx+ly+frame_id[2:0])&7)==0)
            scene_color=P_CORAL;

        // Stage 0 selected the only route descriptor that owns this pixel.
        if(route_selected) begin
            candidate=route_phase[8:4];
            global_index=prefix+candidate;
            if(global_index<18 && !jelly_collected[global_index]) begin
                dx=$signed({7'd0,route_phase[3:0]})-11'sd8;
                center_y=profile_y(route_profile,candidate)
                         + ((frame_id[3]^global_index[0]) ? 1 : 0);
                dy=$signed({1'b0,ly})-$signed({3'd0,center_y});
                abs_x=dx<0 ? -dx : dx;
                abs_y=dy<0 ? -dy : dy;
                kind=jelly_kind(pattern_id,global_index);
                case(kind)
                    0:begin // berry
                        if((abs_x<=6 && abs_y<=5) ||
                           (abs_x<=3 && dy>=-8 && dy<=6))
                            scene_color=P_BERRY;
                        if(dy>=-9 && dy<=-6 && dx>=-1 && dx<=5)
                            scene_color=P_MINT;
                        if(dx>=-2 && dx<=0 && dy>=-4 && dy<=-2)
                            scene_color=P_CREAM;
                    end
                    1:begin // star candy
                        if((abs_x<=2 && abs_y<=7) ||
                           (abs_x<=7 && abs_y<=2) ||
                           (abs_x<=5 && abs_y<=5 && abs_x+abs_y<=7))
                            scene_color=P_GOLD;
                        if(abs_x<=1 && abs_y<=1) scene_color=P_CREAM;
                    end
                    default:begin // moon drop
                        if(dy>=-8 && dy<=6 && abs_x+abs_y<=9)
                            scene_color=P_BLUE;
                        if(dx>=-2 && dx<=0 && dy>=-4 && dy<=0)
                            scene_color=P_CREAM;
                    end
                endcase
            end
        end

        // Warm mooncake food: no cyan shell, clearly separated from POWER.
        if(pattern_active && food_present && !food_got) begin
            dx=local_x-$signed({4'd0,food_xoff});
            dy=$signed({1'b0,ly})-11'sd166;
            abs_x=dx<0 ? -dx : dx; abs_y=dy<0 ? -dy : dy;
            if(abs_x<=9 && abs_y<=7) scene_color=P_ORANGE;
            if(abs_x<=6 && abs_y<=5) scene_color=P_GOLD;
            if((dy==-7 || dy==7) && abs_x<=6) scene_color=P_HAZARD_D;
            if(dx>=-3 && dx<=1 && dy>=-4 && dy<=4) scene_color=P_FOOD_D;
            if(dx>=-1 && dx<=3 && dy>=-4 && dy<=2) scene_color=P_GOLD;
        end

        // POWER always owns the same cyan octagonal container; the inner
        // silhouette is the only changing part.
        if(pattern_active && power_present && !power_got) begin
            dx=local_x-$signed({4'd0,power_xoff});
            dy=$signed({1'b0,ly})-11'sd150;
            abs_x=dx<0 ? -dx : dx; abs_y=dy<0 ? -dy : dy;
            if(abs_x<=13 && abs_y<=13 && abs_x+abs_y<=20)
                scene_color=(abs_x>=11 || abs_y>=11 || abs_x+abs_y>=18) ? P_GLASS : P_PLUM;
            case(power_kind)
                `PR_POWER_MAGNET:begin
                    if(((dx>=-7&&dx<=-4)||(dx>=4&&dx<=7))&&dy>=-6&&dy<=5)
                        scene_color=P_CORAL;
                    if(dy>=4&&dy<=7&&abs_x<=7) scene_color=P_CORAL;
                    if(dy>=-8&&dy<=-5&&(abs_x>=4&&abs_x<=7)) scene_color=P_BLUE;
                end
                `PR_POWER_SHIELD:begin
                    if(dy>=-8&&dy<=7 &&
                       ((dy<=-3&&abs_x<=8)||(dy<=2&&abs_x<=6)||(abs_x<=4)))
                        scene_color=P_MINT;
                    if(abs_x<=1&&dy>=-4&&dy<=3) scene_color=P_CREAM;
                end
                default:begin
                    if((abs_x<=2&&abs_y<=7)||(abs_x<=7&&abs_y<=2)) scene_color=P_GOLD;
                    if((dx>=3&&dx<=9&&abs_y<=2)||(dy>=3&&dy<=9&&abs_x<=2)) scene_color=P_ORANGE;
                end
            endcase
        end

        // Stage 0 likewise reduced the hazard bus to one compact descriptor.
        dx=$signed({4'd0,hazard_phase});
        if(hazard_selected) begin
            case(hazard_kind)
                `PR_HAZ_CRATE:if(ly>=173&&ly<198) begin
                    scene_color=(ly<177||dx<3||dx>=hazard_width-3) ?
                                P_HAZARD : P_HAZARD_D;
                    if((dx[3:0]==ly[3:0])||
                       (dx[3:0]+ly[3:0]==15)) scene_color=P_CORAL;
                end
                `PR_HAZ_WALL:if(ly>=140&&ly<198) begin
                    scene_color=(ly<144||dx<4||dx>=hazard_width-4) ?
                                P_HAZARD : P_HAZARD_D;
                    if(ly[3:0]==4'd8) scene_color=P_PLUM;
                end
                `PR_HAZ_SIGN:if(ly>=139&&ly<175) begin
                    if(ly<146) scene_color=P_HAZARD_D;
                    else if(dx>=4&&dx<hazard_width-4)
                        scene_color=((dx+ly)&4) ? P_HAZARD : P_CORAL;
                end
                `PR_HAZ_SPIKES:if(ly>=188&&ly<198) begin
                    abs_x=dx[2:0]>3 ? dx[2:0]-3 : 3-dx[2:0];
                    if(abs_x<=((ly-188)>>1)) scene_color=P_HAZARD;
                end
                `PR_HAZ_PIT:if(ly>=198) begin
                    scene_color=P_INK;
                    if((dx<5||dx>=hazard_width-5)&&ly<203)
                        scene_color=P_CORAL;
                end
                default:begin end
            endcase
        end

        // Remaining-air-jump pips and a small landing shadow.
        if(state==`PR_STATE_PLAY && player_y<`PR_PLAYER_GROUND) begin
            if(lx>=53&&lx<58&&ly>=player_y-7&&ly<player_y-2)
                scene_color=jump_count<2 ? P_GOLD : P_PLUM;
            if(lx>=62&&lx<67&&ly>=player_y-7&&ly<player_y-2)
                scene_color=jump_count<1 ? P_GOLD : P_PLUM;
        end
        if(state==`PR_STATE_PLAY && lx>=52&&lx<79&&ly>=200&&ly<203)
            scene_color=P_SHADOW;

        // Text requests are resolved in parallel with the world stage. The
        // panels and icon geometry are applied one pipeline stage later.
        if(state!=`PR_STATE_TITLE) offer_digits7(score_bcd,9'd8,8'd5,0,P_CREAM);
        if(state!=`PR_STATE_TITLE) offer_message(3,9'd8,8'd16,0,P_SMOKE);
        if(state!=`PR_STATE_TITLE) offer_message(4,9'd112,8'd17,0,P_SMOKE);
        if(state!=`PR_STATE_TITLE) offer_digits3(jelly_bcd,9'd120,8'd7,P_CREAM);
        if(state!=`PR_STATE_TITLE) offer_message(5,9'd238,8'd4,0,P_SMOKE);

        if(state==`PR_STATE_PLAY && pattern_flash!=0) begin
            offer_message(10,9'd92,8'd35,0,P_CREAM);
        end

        if(state==`PR_STATE_TITLE) begin
            offer_message(0,9'd48,8'd31,2,P_CREAM);
            offer_message(1,9'd116,8'd63,0,P_GOLD);
            offer_message(4,9'd48,8'd173,0,P_CREAM);
            offer_message(5,9'd108,8'd173,0,P_ORANGE);
            offer_message(11,9'd176,8'd173,0,P_MINT);
            offer_message(12,9'd232,8'd173,0,P_CORAL);
            if(frame_id[5:0]<48) offer_message(2,9'd80,8'd192,1,P_GOLD);
        end

        if(state==`PR_STATE_PAUSE) begin
            offer_message(6,9'd112,8'd88,1,P_CREAM);
            offer_message(7,9'd116,8'd119,0,P_GOLD);
        end

        if(state==`PR_STATE_OVER) begin
            offer_message(8,9'd96,8'd68,1,P_CREAM);
            offer_digits7(score_bcd,9'd104,8'd99,1,P_GOLD);
            offer_message(4,9'd112,8'd132,0,P_SMOKE);
            offer_digits3(jelly_bcd,9'd160,8'd132,P_CREAM);
            if(frame_id[5:0]<48) offer_message(2,9'd120,8'd158,0,P_CORAL);
        end

        case(text_mode)
            2'd0:text_char=message_char(text_message,text_index);
            2'd1:text_char=8'h30+bcd7_at(text_bcd7,text_index[2:0]);
            default:case(text_index[1:0])
                0:text_char=8'h30+text_bcd3[11:8];
                1:text_char=8'h30+text_bcd3[7:4];
                default:text_char=8'h30+text_bcd3[3:0];
            endcase
        endcase
        pet_hit=1'b0;
        pet_frame=0;
        pet_src_x=0;
        pet_src_y=0;
        pet_addr=0;
        if(state==`PR_STATE_TITLE && lx>=128&&lx<192&&ly>=74&&ly<138) begin
            pet_hit=1'b1;
            pet_frame=frame_id[4]?2'd1:2'd0;
            pet_src_x=(lx-128)>>1;
            pet_src_y=(ly-74)>>1;
        end else if(state==`PR_STATE_PLAY && !(inv_timer!=0&&frame_id[1]==0) &&
                    lx>=`PR_PLAYER_X&&lx<`PR_PLAYER_X+32) begin
            if(slide_timer!=0 && ly>=player_y+8&&ly<player_y+32) begin
                pet_hit=1'b1;
                pet_frame=2'd3;
                pet_src_x=lx-`PR_PLAYER_X;
                pet_src_y=(ly-player_y-8)+((ly-player_y-8)>>2);
            end else if(slide_timer==0 && ly>=player_y&&ly<player_y+32) begin
                pet_hit=1'b1;
                pet_frame=(player_vy_q4!=0||jump_count!=0)?2'd2:(frame_id[3]?2'd1:2'd0);
                pet_src_x=lx-`PR_PLAYER_X;
                pet_src_y=ly-player_y;
            end
        end
        pet_addr={pet_frame,pet_src_y,pet_src_x};
    end

    // UI/panel stage. Splitting this from the scrolling route geometry keeps
    // the longest pixel path below one 25.2 MHz clock period.
    always @* begin
        ui_color=scene_color_d;
        ui_dx=0;
        ui_dy=0;
        ui_abs_x=0;
        ui_abs_y=0;
        energy_width=energy_q4[13:8];

        if(state!=`PR_STATE_TITLE && ly_d<29) ui_color=P_DEEP;
        if(state!=`PR_STATE_TITLE && lx_d>=238&&lx_d<304&&ly_d>=14&&ly_d<23)
            ui_color=P_INK;
        if(state!=`PR_STATE_TITLE && lx_d>=240&&lx_d<240+energy_width&&
           ly_d>=16&&ly_d<21)
            ui_color=energy_q4>14'd4480 ? P_MINT : P_CORAL;
        if(state!=`PR_STATE_TITLE && shield && lx_d>=194&&lx_d<202&&ly_d>=8&&ly_d<18)
            ui_color=(lx_d==194||lx_d==201||ly_d==8||ly_d==17)?P_MINT:P_DEEP;
        if(state!=`PR_STATE_TITLE && magnet_timer!=0 &&
           lx_d>=205&&lx_d<214&&ly_d>=8&&ly_d<18)
            ui_color=(lx_d<208||lx_d>211||ly_d>15)?P_CORAL:P_DEEP;
        if(state!=`PR_STATE_TITLE && double_timer!=0 &&
           lx_d>=217&&lx_d<226&&ly_d>=8&&ly_d<18 &&
           (lx_d==221||ly_d==13||((lx_d+ly_d)&3)==0))
            ui_color=P_GOLD;
        if(state==`PR_STATE_PLAY && combo>=7 &&
           lx_d>=8&&lx_d<76&&ly_d>=31&&ly_d<42)
            ui_color=P_DEEP;
        if(state==`PR_STATE_PLAY && pattern_flash!=0 &&
           lx_d>=80&&lx_d<240&&ly_d>=31&&ly_d<46)
            ui_color=P_DEEP;

        if(state==`PR_STATE_TITLE) begin
            if(lx_d>=36&&lx_d<284&&ly_d>=24&&ly_d<220 &&
               (lx_d==36||lx_d==283||ly_d==24||ly_d==219))
                ui_color=P_PLUM;
            if(lx_d>=40&&lx_d<280&&ly_d>=140&&ly_d<170)
                ui_color=P_DEEP;

            ui_dx=$signed({1'b0,lx_d})-11'sd70;
            ui_dy=$signed({1'b0,ly_d})-11'sd151;
            ui_abs_x=ui_dx<0?-ui_dx:ui_dx;
            ui_abs_y=ui_dy<0?-ui_dy:ui_dy;
            if((ui_abs_x<=2&&ui_abs_y<=7)||(ui_abs_x<=7&&ui_abs_y<=2))
                ui_color=P_GOLD;

            ui_dx=$signed({1'b0,lx_d})-11'sd132;
            ui_dy=$signed({1'b0,ly_d})-11'sd151;
            ui_abs_x=ui_dx<0?-ui_dx:ui_dx;
            ui_abs_y=ui_dy<0?-ui_dy:ui_dy;
            if(ui_abs_x<=9&&ui_abs_y<=7) ui_color=P_ORANGE;
            if(ui_abs_x<=6&&ui_abs_y<=4) ui_color=P_GOLD;

            ui_dx=$signed({1'b0,lx_d})-11'sd196;
            ui_dy=$signed({1'b0,ly_d})-11'sd151;
            ui_abs_x=ui_dx<0?-ui_dx:ui_dx;
            ui_abs_y=ui_dy<0?-ui_dy:ui_dy;
            if(ui_abs_x<=13&&ui_abs_y<=13&&ui_abs_x+ui_abs_y<=20)
                ui_color=(ui_abs_x>=11||ui_abs_y>=11||ui_abs_x+ui_abs_y>=18)
                    ?P_GLASS:P_PLUM;
            if((ui_abs_x<=2&&ui_abs_y<=7)||(ui_abs_x<=7&&ui_abs_y<=2))
                ui_color=P_GOLD;

            ui_dx=$signed({1'b0,lx_d})-11'sd256;
            if(ly_d>=148&&ly_d<158) begin
                ui_abs_x=ui_dx[2:0]>3?ui_dx[2:0]-3:3-ui_dx[2:0];
                if(ui_abs_x<=((ly_d-148)>>1)) ui_color=P_HAZARD;
            end
        end

        if(state==`PR_STATE_PAUSE) begin
            if(lx_d>=92&&lx_d<228&&ly_d>=76&&ly_d<143) ui_color=P_DEEP;
            if(lx_d==92||lx_d==227||ly_d==76||ly_d==142) ui_color=P_GOLD;
        end
        if(state==`PR_STATE_OVER) begin
            if(lx_d>=72&&lx_d<248&&ly_d>=55&&ly_d<179) ui_color=P_DEEP;
            if(lx_d==72||lx_d==247||ly_d==55||ly_d==178) ui_color=P_CORAL;
        end
        if(hit_flash!=0&&frame_id[0]&&lx_d[3:0]==ly_d[3:0])
            ui_color=P_CORAL;
        if(collect_flash!=0&&((lx_d+ly_d+frame_id[2:0])&31)==0)
            ui_color=P_GOLD;
    end

    always @(posedge clk) begin
        if(!resetn) begin
            lx_s0<=9'd0;
            ly_s0<=8'd0;
            local_x_s0<=13'sd0;
            route_selected<=1'b0;
            route_phase<=9'd0;
            route_profile<=4'd0;
            prefix<=5'd0;
            hazard_selected<=1'b0;
            hazard_kind<=3'd0;
            hazard_width<=7'd0;
            hazard_phase<=7'd0;
            scene_color_d<=P_DEEP;
            pet_hit_d<=1'b0;
            lx_d<=9'd0;
            ly_d<=8'd0;
            text_request_d<=1'b0;
            text_gx_d<=3'd0;
            text_color_d<=P_CREAM;
            rgb<=scene_palette(P_DEEP);
        end else begin
            lx_s0<=pixel_lx;
            ly_s0<=pixel_ly;
            local_x_s0<=pixel_local_x;
            route_selected<=route_selected_next;
            route_phase<=route_phase_next;
            route_profile<=route_profile_next;
            prefix<=prefix_next;
            hazard_selected<=hazard_selected_next;
            hazard_kind<=hazard_kind_next;
            hazard_width<=hazard_width_next;
            hazard_phase<=hazard_phase_next;
            scene_color_d<=scene_color;
            pet_hit_d<=pet_hit;
            lx_d<=lx;
            ly_d<=ly;
            text_request_d<=text_request;
            text_gx_d<=text_gx;
            text_color_d<=text_request_color;
            rgb<=(pet_hit_d&&pet_index!=0)?pet_palette(pet_index):
                scene_palette(nonpet_index);
        end
    end
endmodule

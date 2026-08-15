`timescale 1ns/1ps

module tmds_tx (
    input  wire        clk_pixel,
    input  wire        clk_5x,
    input  wire        resetn_pixel,
    input  wire        resetn_5x,
    input  wire        de,
    input  wire        hsync_n,
    input  wire        vsync_n,
    input  wire [23:0] rgb,
    output wire        tmds_clk_n,
    output wire        tmds_clk_p,
    output wire [2:0]  tmds_d_n,
    output wire [2:0]  tmds_d_p
);
    wire [9:0] blue_code;
    wire [9:0] green_code;
    wire [9:0] red_code;

    tmds_encoder u_blue (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .de(de),
        .ctrl({~vsync_n, ~hsync_n}),
        .data(rgb[7:0]),
        .code(blue_code)
    );
    tmds_encoder u_green (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .de(de),
        .ctrl(2'b00),
        .data(rgb[15:8]),
        .code(green_code)
    );
    tmds_encoder u_red (
        .clk(clk_pixel),
        .resetn(resetn_pixel),
        .de(de),
        .ctrl(2'b00),
        .data(rgb[23:16]),
        .code(red_code)
    );

    wire [2:0] serial;
    wire [2:0] d0 = {red_code[0], green_code[0], blue_code[0]};
    wire [2:0] d1 = {red_code[1], green_code[1], blue_code[1]};
    wire [2:0] d2 = {red_code[2], green_code[2], blue_code[2]};
    wire [2:0] d3 = {red_code[3], green_code[3], blue_code[3]};
    wire [2:0] d4 = {red_code[4], green_code[4], blue_code[4]};
    wire [2:0] d5 = {red_code[5], green_code[5], blue_code[5]};
    wire [2:0] d6 = {red_code[6], green_code[6], blue_code[6]};
    wire [2:0] d7 = {red_code[7], green_code[7], blue_code[7]};
    wire [2:0] d8 = {red_code[8], green_code[8], blue_code[8]};
    wire [2:0] d9 = {red_code[9], green_code[9], blue_code[9]};

    OSER10 serializers [2:0] (
        .Q(serial),
        .D0(d0),
        .D1(d1),
        .D2(d2),
        .D3(d3),
        .D4(d4),
        .D5(d5),
        .D6(d6),
        .D7(d7),
        .D8(d8),
        .D9(d9),
        .PCLK(clk_pixel),
        .FCLK(clk_5x),
        .RESET(~resetn_5x)
    );

    ELVDS_OBUF outputs [3:0] (
        .I({clk_pixel, serial}),
        .O({tmds_clk_p, tmds_d_p}),
        .OB({tmds_clk_n, tmds_d_n})
    );
endmodule

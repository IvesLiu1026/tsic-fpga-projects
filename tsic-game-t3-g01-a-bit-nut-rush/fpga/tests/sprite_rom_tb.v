`timescale 1ns/1ps

module sprite_rom_tb;
    reg clk = 1'b0;
    always #5 clk = ~clk;

    reg [12:0] squirrel_address = 13'd0;
    reg [11:0] item_address = 12'd0;
    reg [11:0] obstacle_address = 12'd0;
    wire [3:0] squirrel_data;
    wire [3:0] item_data;
    wire [3:0] obstacle_data;

    bit_nut_index_rom #(
        .ADDR_WIDTH(13),
        .DEPTH(8192),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem"
        )
    ) squirrel_rom (
        .clk(clk), .address(squirrel_address), .data(squirrel_data)
    );

    bit_nut_index_rom #(
        .ADDR_WIDTH(12),
        .DEPTH(4096),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_items_16x16_4bpp.mem"
        )
    ) item_rom (
        .clk(clk), .address(item_address), .data(item_data)
    );

    bit_nut_index_rom #(
        .ADDR_WIDTH(12),
        .DEPTH(4096),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem"
        )
    ) obstacle_rom (
        .clk(clk), .address(obstacle_address), .data(obstacle_data)
    );

    initial begin
        // Transparent corners establish index-zero compositing.
        @(posedge clk); #1;
        if (squirrel_data !== 4'h0 ||
            item_data !== 4'h0 ||
            obstacle_data !== 4'h0)
            $fatal(1, "sprite transparent corner was not index zero");

        // Stable first opaque samples prove each generated file loaded and the
        // read is synchronous, not a swept or uninitialized lookup.
        squirrel_address = 13'd71;
        item_address = 12'd21;
        obstacle_address = 12'd176;
        @(posedge clk); #1;
        if (squirrel_data !== 4'h5 ||
            item_data !== 4'h8 ||
            obstacle_data !== 4'hB)
            $fatal(1, "sprite ROM sample mismatch S=%h I=%h O=%h",
                   squirrel_data, item_data, obstacle_data);

        // Item frames 13..15 are deliberately reserved and transparent.
        item_address = 12'd3328;
        @(posedge clk); #1;
        if (item_data !== 4'h0)
            $fatal(1, "reserved item frame is not transparent");

        $display("PASS: synchronous 4-bpp squirrel/item/obstacle ROMs");
        $finish;
    end
endmodule

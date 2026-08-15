`timescale 1ns/1ps

// One-clock sprite compositor.  Three independent synchronous reads allow a
// player, pickup and obstacle to overlap without duplicating any atlas.  The
// fixed palette is shared with the procedural scene; index zero is transparent.
module bit_nut_sprite_overlay (
    input  wire        clk,
    input  wire        resetn,
    input  wire [3:0]  scene_color,

    input  wire        squirrel_hit,
    input  wire [12:0] squirrel_address,
    input  wire        squirrel_clone,
    input  wire        squirrel_flash,

    input  wire        item_hit,
    input  wire [11:0] item_address,
    input  wire        item_flash,

    input  wire        obstacle_hit,
    input  wire [11:0] obstacle_address,

    output reg  [3:0]  color
);
    wire [3:0] squirrel_pixel;
    wire [3:0] item_pixel;
    wire [3:0] obstacle_pixel;

    bit_nut_index_rom #(
        .ADDR_WIDTH(13),
        .DEPTH(8192),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem"
        )
    ) u_squirrel_rom (
        .clk(clk),
        .address(squirrel_address),
        .data(squirrel_pixel)
    );

    bit_nut_index_rom #(
        .ADDR_WIDTH(12),
        .DEPTH(4096),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_items_16x16_4bpp.mem"
        )
    ) u_item_rom (
        .clk(clk),
        .address(item_address),
        .data(item_pixel)
    );

    bit_nut_index_rom #(
        .ADDR_WIDTH(12),
        .DEPTH(4096),
        .INIT_FILE(
            "fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem"
        )
    ) u_obstacle_rom (
        .clk(clk),
        .address(obstacle_address),
        .data(obstacle_pixel)
    );

    reg [3:0] scene_color_d;
    reg squirrel_hit_d;
    reg squirrel_clone_d;
    reg squirrel_flash_d;
    reg item_hit_d;
    reg item_flash_d;
    reg obstacle_hit_d;

    always @(posedge clk) begin
        if (!resetn) begin
            scene_color_d <= 4'd0;
            squirrel_hit_d <= 1'b0;
            squirrel_clone_d <= 1'b0;
            squirrel_flash_d <= 1'b0;
            item_hit_d <= 1'b0;
            item_flash_d <= 1'b0;
            obstacle_hit_d <= 1'b0;
        end else begin
            scene_color_d <= scene_color;
            squirrel_hit_d <= squirrel_hit;
            squirrel_clone_d <= squirrel_clone;
            squirrel_flash_d <= squirrel_flash;
            item_hit_d <= item_hit;
            item_flash_d <= item_flash;
            obstacle_hit_d <= obstacle_hit;
        end
    end

    function [3:0] clone_tint;
        input [3:0] source;
        begin
            case (source)
                4'h6, 4'h9, 4'hA: clone_tint = 4'hD;
                4'h5, 4'h8:       clone_tint = 4'h4;
                default:          clone_tint = source;
            endcase
        end
    endfunction

    always @* begin
        color = scene_color_d;
        if (obstacle_hit_d && obstacle_pixel != 4'd0)
            color = obstacle_pixel;
        if (item_hit_d && item_pixel != 4'd0)
            color = item_flash_d ? 4'hC : item_pixel;
        if (squirrel_hit_d && squirrel_pixel != 4'd0) begin
            if (squirrel_flash_d)
                color = 4'hC;
            else if (squirrel_clone_d)
                color = clone_tint(squirrel_pixel);
            else
                color = squirrel_pixel;
        end
    end
endmodule

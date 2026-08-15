`timescale 1ns/1ps

// Canonical five-button layout, left to right on the breadboard.
module coinfall_input_mapper (
    input  wire btn_1_pressed,
    input  wire btn_2_pressed,
    input  wire btn_3_pressed,
    input  wire btn_4_pressed,
    input  wire btn_5_pressed,
    output wire left,
    output wire right,
    output wire jump,
    output wire slide,
    output wire magnet
);
    assign left   = btn_1_pressed;
    assign right  = btn_2_pressed;
    assign jump   = btn_3_pressed;
    assign slide  = btn_4_pressed;
    assign magnet = btn_5_pressed;
endmodule

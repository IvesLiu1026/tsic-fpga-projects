`timescale 1ns/1ps

// The board can be played comfortably with either hand:
// BTN1/BTN3 jump, BTN2/BTN4 slide, BTN5 start/pause.
module pet_run_input_mapper (
    input  wire btn_1_pressed,
    input  wire btn_2_pressed,
    input  wire btn_3_pressed,
    input  wire btn_4_pressed,
    input  wire btn_5_pressed,
    output wire jump,
    output wire slide,
    output wire pause
);
    assign jump  = btn_1_pressed | btn_3_pressed;
    assign slide = btn_2_pressed | btn_4_pressed;
    assign pause = btn_5_pressed;
endmodule

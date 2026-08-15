`timescale 1ns/1ps

// Semantic profile for the neutral TSIC-HW-TN4K-5BTN physical layer.
// Keeping this as a named boundary prevents CST pin order from leaking into
// game logic and makes the left-two/right-three control layout testable.
module runner_input_mapper (
    input  wire btn_1_pressed,
    input  wire btn_2_pressed,
    input  wire btn_3_pressed,
    input  wire btn_4_pressed,
    input  wire btn_5_pressed,
    output wire left,
    output wire right,
    output wire jump,
    output wire slide,
    output wire phase
);
    assign left  = btn_1_pressed;
    assign right = btn_2_pressed;
    assign jump  = btn_3_pressed;
    assign slide = btn_4_pressed;
    assign phase = btn_5_pressed;
endmodule

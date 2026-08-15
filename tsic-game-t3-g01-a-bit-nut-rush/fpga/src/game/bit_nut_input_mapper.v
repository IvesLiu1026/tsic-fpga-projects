`timescale 1ns/1ps

// Physical contract for the five-button Tang Nano 4K add-on board:
// BTN1=left, BTN2=right, BTN3=jump/flight-up,
// BTN4=bank, BTN5=start/pause.  Flight descends when BTN3 is released so the
// gameplay rule remains identical to the default three-button profile.
//
// Synchronizing and debouncing happen in top.v.  This module intentionally
// keeps the logical mapping visible and independently testable.
module bit_nut_input_mapper (
    input  wire btn_1_pressed,
    input  wire btn_2_pressed,
    input  wire btn_3_pressed,
    input  wire btn_4_pressed,
    input  wire btn_5_pressed,
    output wire left,
    output wire right,
    output wire jump,
    output wire bank,
    output wire menu
);
    assign left  = btn_1_pressed;
    assign right = btn_2_pressed;
    assign jump  = btn_3_pressed;
    assign bank  = btn_4_pressed;
    assign menu  = btn_5_pressed;
endmodule

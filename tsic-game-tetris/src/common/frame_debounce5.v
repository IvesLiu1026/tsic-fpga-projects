`timescale 1ns / 1ps

// Five-button debounce shared at the 60 Hz input sampling boundary.
// Two identical consecutive frame samples are required before a level changes.
// This replaces five independent 17-bit clock-rate counters while preserving
// clean one-shot edges in input_mapper.
module frame_debounce5 (
    input  wire       clk,
    input  wire       resetn,
    input  wire       frame_tick,
    input  wire [4:0] raw_pressed,
    output reg  [4:0] pressed
);
    reg [4:0] candidate;

    always @(posedge clk) begin
        if (!resetn) begin
            candidate <= 5'd0;
            pressed   <= 5'd0;
        end else if (frame_tick) begin
            if (raw_pressed == candidate)
                pressed <= candidate;
            candidate <= raw_pressed;
        end
    end
endmodule

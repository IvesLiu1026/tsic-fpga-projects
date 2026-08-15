`timescale 1ns/1ps

// Captures debounced button edges in the pixel-clock domain and emits exactly
// one pixel-clock pulse on frame_tick.  A tap cannot disappear merely because
// it happened between two 60 Hz game updates.
module last_signal_input_mapper (
    input  wire clk,
    input  wire resetn,
    input  wire frame_tick,
    input  wire left_level,
    input  wire action_level,
    input  wire right_level,
    output wire left_press,
    output wire action_press,
    output wire right_press
);
    reg left_d;
    reg action_d;
    reg right_d;
    reg left_pending;
    reg action_pending;
    reg right_pending;

    wire left_rise   = left_level   & ~left_d;
    wire action_rise = action_level & ~action_d;
    wire right_rise  = right_level  & ~right_d;
    wire left_want   = left_pending   | left_rise;
    wire action_want = action_pending | action_rise;
    wire right_want  = right_pending  | right_rise;
    wire direction_conflict = (left_want & right_want) |
                              (left_level & right_level);

    // These combinational pulses are sampled by game state on the same edge
    // that clears the pending latches.  Registering them here would delay the
    // event until after frame_tick and make the consumer miss it.
    assign left_press   = frame_tick & left_want  & ~direction_conflict;
    assign right_press  = frame_tick & right_want & ~direction_conflict;
    assign action_press = frame_tick & action_want;

    always @(posedge clk) begin
        if (!resetn) begin
            left_d        <= 1'b0;
            action_d      <= 1'b0;
            right_d       <= 1'b0;
            left_pending  <= 1'b0;
            action_pending<= 1'b0;
            right_pending <= 1'b0;
        end else begin
            left_d   <= left_level;
            action_d <= action_level;
            right_d  <= right_level;

            if (frame_tick) begin
                left_pending   <= 1'b0;
                action_pending <= 1'b0;
                right_pending  <= 1'b0;
            end else begin
                if (left_rise)   left_pending   <= 1'b1;
                if (action_rise) action_pending <= 1'b1;
                if (right_rise)  right_pending  <= 1'b1;
            end
        end
    end
endmodule

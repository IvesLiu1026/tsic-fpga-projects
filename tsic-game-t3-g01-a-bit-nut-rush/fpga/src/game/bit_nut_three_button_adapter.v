`timescale 1ns/1ps

// Three physical buttons are expanded into the five semantic controls used by
// the game core:
//
//   BTN1                 left
//   BTN2                 right
//   BTN3                 jump / flight-up / start / resume
//   BTN1 + BTN2, 3..44f  bank on release
//   BTN1 + BTN2, >=45f   pause once (0.75 s at 60 Hz)
//
// A chord owns BTN1/BTN2 until both are released.  This prevents a one-frame
// left/right movement when the player releases one side of the chord first.
// All chord timing is in the 60 Hz gameplay domain, not the pixel clock.
module bit_nut_three_button_adapter #(
    parameter [5:0] SHORT_MIN_FRAMES = 6'd3,
    parameter [5:0] LONG_PRESS_FRAMES = 6'd45
) (
    input  wire       clk,
    input  wire       resetn,
    input  wire       frame_tick,
    input  wire       btn_1_pressed,
    input  wire       btn_2_pressed,
    input  wire       btn_3_pressed,
    output wire       left,
    output wire       right,
    output wire       jump,
    output wire       bank,
    output wire       menu,
    output wire       chord_active_out,
    output wire [5:0] chord_frames_out
);
    reg chord_active;
    reg long_fired;
    reg break_seen;
    reg [5:0] chord_frames;
    localparam [5:0] LONG_MINUS_ONE = LONG_PRESS_FRAMES - 6'd1;

    wire both_pressed = btn_1_pressed && btn_2_pressed;
    wire any_pressed = btn_1_pressed || btn_2_pressed;

    // Direction is intentionally locked after a chord begins, until the user
    // releases both buttons.  BTN3 remains independent throughout.
    assign left = btn_1_pressed && !btn_2_pressed && !chord_active;
    assign right = btn_2_pressed && !btn_1_pressed && !chord_active;
    assign jump = btn_3_pressed;

    // These are level events between two frame ticks.  bit_nut_state samples
    // them only on frame_tick and performs its own rising-edge detection.
    assign bank =
        chord_active && !both_pressed && !long_fired && !break_seen &&
        (chord_frames >= SHORT_MIN_FRAMES);
    assign menu =
        chord_active && both_pressed && !long_fired &&
        (chord_frames >= LONG_MINUS_ONE);

    assign chord_active_out = chord_active;
    assign chord_frames_out = chord_frames;

    always @(posedge clk) begin
        if (!resetn) begin
            chord_active <= 1'b0;
            long_fired <= 1'b0;
            break_seen <= 1'b0;
            chord_frames <= 6'd0;
        end else if (frame_tick) begin
            if (!chord_active) begin
                if (both_pressed) begin
                    chord_active <= 1'b1;
                    long_fired <= 1'b0;
                    break_seen <= 1'b0;
                    chord_frames <= 6'd1;
                end
            end else if (both_pressed) begin
                if (chord_frames < 6'd63)
                    chord_frames <= chord_frames + 1'b1;
                if (chord_frames >= LONG_MINUS_ONE)
                    long_fired <= 1'b1;
            end else if (any_pressed) begin
                // A bank event, or a rejected too-short chord, is emitted only
                // once even if one direction remains held for many frames.
                break_seen <= 1'b1;
            end else begin
                // bank is still visible combinationally at this sampling edge
                // before these nonblocking assignments re-arm the adapter.
                chord_active <= 1'b0;
                long_fired <= 1'b0;
                break_seen <= 1'b0;
                chord_frames <= 6'd0;
            end
        end
    end
endmodule

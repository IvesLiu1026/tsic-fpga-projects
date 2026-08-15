`timescale 1ns/1ps

// The original five-button map remains available.  THREE_BUTTON_MODE uses
// only the physical right-side buttons: pin 13 left, pin 17 right, and pin 18
// context confirm.  A short confirm emits ACTION and KICK together (the FSM
// consumes only the event valid in its current state); a long hold emits MENU
// once and suppresses the release-time short press.
module coinfall_input_mapper #(
    parameter THREE_BUTTON_MODE = 1'b0,
    parameter [5:0] LONG_PRESS_FRAMES = 6'd60
) (
    input  wire clk,
    input  wire resetn,
    input  wire frame_tick,
    input  wire btn_1_pressed,
    input  wire btn_2_pressed,
    input  wire btn_3_pressed,
    input  wire btn_4_pressed,
    input  wire btn_5_pressed,
    output wire left,
    output wire right,
    output wire action,
    output wire kick,
    output wire menu
);
    generate
        if (!THREE_BUTTON_MODE) begin : g_five_button
            assign left   = btn_1_pressed;
            assign right  = btn_2_pressed;
            assign action = btn_3_pressed;
            assign kick   = btn_4_pressed;
            assign menu   = btn_5_pressed;
        end else begin : g_three_button
            // Reuse the game's 60 Hz frame pulse instead of spending a
            // 25-bit pixel-clock counter on the one-second long press.
            reg [5:0] confirm_count;
            reg confirm_was_down;
            reg long_sent;
            reg action_pulse;
            reg kick_pulse;
            reg menu_pulse;

            assign left = btn_3_pressed;
            assign right = btn_4_pressed;
            assign action = action_pulse;
            assign kick = kick_pulse;
            assign menu = menu_pulse;

            always @(posedge clk) begin
                if (!resetn) begin
                    confirm_count <= 6'd0;
                    confirm_was_down <= 1'b0;
                    long_sent <= 1'b0;
                    action_pulse <= 1'b0;
                    kick_pulse <= 1'b0;
                    menu_pulse <= 1'b0;
                end else begin
                    action_pulse <= 1'b0;
                    kick_pulse <= 1'b0;
                    menu_pulse <= 1'b0;

                    if (btn_5_pressed) begin
                        if (!confirm_was_down) begin
                            confirm_count <= 6'd0;
                            long_sent <= 1'b0;
                        end else if (!long_sent && frame_tick) begin
                            if (confirm_count >= LONG_PRESS_FRAMES - 1'b1) begin
                                menu_pulse <= 1'b1;
                                long_sent <= 1'b1;
                            end else begin
                                confirm_count <= confirm_count + 1'b1;
                            end
                        end
                    end else if (confirm_was_down) begin
                        if (!long_sent) begin
                            action_pulse <= 1'b1;
                            kick_pulse <= 1'b1;
                        end
                        confirm_count <= 6'd0;
                        long_sent <= 1'b0;
                    end
                    confirm_was_down <= btn_5_pressed;
                end
            end
        end
    endgenerate
endmodule

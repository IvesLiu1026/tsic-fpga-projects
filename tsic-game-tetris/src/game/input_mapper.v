`timescale 1ns / 1ps

// TSIC-HW-TN4K-5BTN gameplay profile, sampled at the 60 Hz frame tick:
//   BTN1 HOLD, BTN2 hard drop, BTN3 left, BTN4 rotate, BTN5 right.
// Holding BTN3+BTN5 produces adjustable soft drop. Holding BTN1+BTN4 for
// 30 frames pauses/resumes. Handling chords are accepted only in ATTRACT.
module input_mapper (
    input  wire       clk,
    input  wire       resetn,
    input  wire       frame_tick,
    input  wire       config_mode,
    input  wire       left_held,
    input  wire       right_held,
    input  wire       drop_held,
    input  wire       rotate_held,
    input  wire       hold_held,
    output reg        move_left,
    output reg        move_right,
    output reg        soft_drop,
    output reg        rotate_cw,
    output reg        hard_drop,
    output reg        hold_action,
    output reg        pause_toggle,
    output reg        start_restart,
    output reg  [1:0] das_setting,
    output reg  [1:0] arr_setting,
    output reg  [1:0] sdf_setting
);
    reg prev_left, prev_right, prev_drop, prev_rotate, prev_hold;
    reg [3:0] left_count, right_count;
    reg [3:0] soft_repeat;
    reg [4:0] pause_age;
    reg pause_fired;
    reg config_seen;
    reg hold_pending;
    reg hold_wait;

    reg [4:0] das_frames;
    reg [2:0] arr_frames;
    reg [3:0] sdf_frames;
    always @* begin
        case (das_setting)
            2'd0: das_frames = 5'd6;
            2'd1: das_frames = 5'd9;
            2'd2: das_frames = 5'd12;
            default: das_frames = 5'd16;
        endcase
        case (arr_setting)
            2'd0: arr_frames = 3'd1;
            2'd1: arr_frames = 3'd2;
            2'd2: arr_frames = 3'd4;
            default: arr_frames = 3'd6;
        endcase
        case (sdf_setting)
            2'd0: sdf_frames = 4'd8;
            2'd1: sdf_frames = 4'd4;
            2'd2: sdf_frames = 4'd2;
            default: sdf_frames = 4'd1;
        endcase
    end

    always @(posedge clk) begin
        if (!resetn) begin
            prev_left     <= 1'b0;
            prev_right    <= 1'b0;
            prev_drop     <= 1'b0;
            prev_rotate   <= 1'b0;
            prev_hold     <= 1'b0;
            left_count    <= 4'd0;
            right_count   <= 4'd0;
            soft_repeat   <= 4'd0;
            pause_age     <= 5'd0;
            pause_fired   <= 1'b0;
            config_seen   <= 1'b0;
            hold_pending  <= 1'b0;
            hold_wait     <= 1'b0;
            move_left     <= 1'b0;
            move_right    <= 1'b0;
            soft_drop     <= 1'b0;
            rotate_cw     <= 1'b0;
            hard_drop     <= 1'b0;
            hold_action   <= 1'b0;
            pause_toggle  <= 1'b0;
            start_restart <= 1'b0;
            das_setting   <= 2'd2; // 12 frames / 200 ms
            arr_setting   <= 2'd2; // 4 frames / 67 ms
            sdf_setting   <= 2'd3; // one cell each frame
        end else begin
            move_left     <= 1'b0;
            move_right    <= 1'b0;
            soft_drop     <= 1'b0;
            rotate_cw     <= 1'b0;
            hard_drop     <= 1'b0;
            hold_action   <= 1'b0;
            pause_toggle  <= 1'b0;
            start_restart <= 1'b0;

            if (frame_tick) begin
                // ATTRACT-only handling controls. Press BTN1 first, then the
                // companion key within the two-frame HOLD grace window.
                if (config_mode && hold_held &&
                    (left_held || right_held || rotate_held)) begin
                    left_count   <= 4'd0;
                    right_count  <= 4'd0;
                    soft_repeat  <= 4'd0;
                    pause_age    <= 5'd0;
                    pause_fired  <= 1'b0;
                    hold_pending <= 1'b0;
                    if (!config_seen) begin
                        if (left_held && right_held) begin
                            das_setting <= 2'd2;
                            arr_setting <= 2'd2;
                            sdf_setting <= 2'd3;
                        end else if (left_held) begin
                            das_setting <= das_setting + 1'b1;
                        end else if (right_held) begin
                            arr_setting <= arr_setting + 1'b1;
                        end else begin
                            sdf_setting <= sdf_setting + 1'b1;
                        end
                        config_seen <= 1'b1;
                    end
                end else if (!config_mode && hold_held && rotate_held) begin
                    // BTN1+BTN4 long hold is pause/resume. The grace window
                    // prevents the BTN1 edge from swapping a piece first.
                    left_count   <= 4'd0;
                    right_count  <= 4'd0;
                    soft_repeat  <= 4'd0;
                    config_seen  <= 1'b0;
                    hold_pending <= 1'b0;
                    if (!pause_fired) begin
                        if (pause_age == 5'd29) begin
                            pause_toggle <= 1'b1;
                            pause_fired  <= 1'b1;
                        end else begin
                            pause_age <= pause_age + 1'b1;
                        end
                    end
                end else begin
                    config_seen <= 1'b0;
                    pause_age   <= 5'd0;
                    pause_fired <= 1'b0;

                    // BTN3+BTN5 is soft drop and suppresses horizontal motion.
                    if (left_held && right_held) begin
                        left_count  <= 4'd0;
                        right_count <= 4'd0;
                        if (!config_mode) begin
                            if (!(prev_left && prev_right) ||
                                (soft_repeat + 1'b1 >= sdf_frames)) begin
                                soft_drop <= 1'b1;
                                soft_repeat <= 4'd0;
                            end else begin
                                soft_repeat <= soft_repeat + 1'b1;
                            end
                        end else begin
                            soft_repeat <= 4'd0;
                        end
                    end else begin
                        soft_repeat <= 4'd0;
                        if (left_held) begin
                            if (!prev_left) begin
                                move_left <= 1'b1;
                                left_count <= das_frames[3:0] - 1'b1;
                            end else if (left_count == 0) begin
                                move_left <= 1'b1;
                                left_count <= {1'b0, arr_frames} - 1'b1;
                            end else left_count <= left_count - 1'b1;
                        end else begin
                            left_count <= 4'd0;
                        end

                        if (right_held) begin
                            if (!prev_right) begin
                                move_right <= 1'b1;
                                right_count <= das_frames[3:0] - 1'b1;
                            end else if (right_count == 0) begin
                                move_right <= 1'b1;
                                right_count <= {1'b0, arr_frames} - 1'b1;
                            end else right_count <= right_count - 1'b1;
                        end else begin
                            right_count <= 4'd0;
                        end
                    end

                    // BTN2 is an immediate, one-shot hard drop. The same pulse
                    // starts from ATTRACT and restarts from GAMEOVER in the core.
                    if (drop_held && !prev_drop) begin
                        hard_drop <= 1'b1;
                        start_restart <= 1'b1;
                    end

                    if (rotate_held && !prev_rotate)
                        rotate_cw <= 1'b1;

                    // Delay BTN1 by two frame samples so a near-simultaneous
                    // BTN1+BTN4 pause chord never leaks a HOLD action.
                    if (hold_held && !prev_hold) begin
                        hold_pending <= 1'b1;
                        hold_wait <= 1'b1;
                    end else if (hold_pending) begin
                        if (!hold_held || !hold_wait) begin
                            hold_action <= 1'b1;
                            hold_pending <= 1'b0;
                        end else begin
                            hold_wait <= 1'b0;
                        end
                    end
                end

                prev_left   <= left_held;
                prev_right  <= right_held;
                prev_drop   <= drop_held;
                prev_rotate <= rotate_held;
                prev_hold   <= hold_held;
            end
        end
    end
endmodule

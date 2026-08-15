`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

// Simulation-only scan generator.  It evaluates one representative pixel for
// every hardware 2x2 block, but keeps the production state, shared projector,
// blanking-time row selector, renderer, and four-stage pixel pipeline.
module last_signal_fast_sim_top (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left,
    input  wire        btn_action,
    input  wire        btn_right,
    output wire [23:0] rgb,
    output wire        pixel_valid,
    output wire        debug_frame_tick,
    output wire [1:0]  debug_state,
    output wire [1:0]  debug_lane,
    output wire [1:0]  debug_health,
    output wire [1:0]  debug_prompt,
    output wire [23:0] debug_score,
    output wire [1:0]  debug_relay_count,
    output wire        debug_hsync_n,
    output wire        debug_vsync_n,
    output wire [9:0]  debug_pixel_x,
    output wire [9:0]  debug_pixel_y,
    output wire [2:0]  debug_frontend_pressed,
    output wire        debug_resetn_pixel
);
    localparam [1:0] PH_FRAME  = 2'd0;
    localparam [1:0] PH_BLANK  = 2'd1;
    localparam [1:0] PH_ACTIVE = 2'd2;

    reg [1:0] phase;
    reg [4:0] blank_step;
    reg [8:0] logical_x;
    reg [7:0] logical_y;

    wire frame_tick = phase == PH_FRAME;
    wire source_valid = phase == PH_ACTIVE;
    wire [9:0] blank_pixel_y = (logical_y == 0)
        ? 10'd524 : {1'b0, logical_y, 1'b0} - 1'b1;
    wire [9:0] pixel_x = (phase == PH_BLANK)
        ? 10'd640 + {5'd0, blank_step}
        : (phase == PH_ACTIVE) ? {logical_x, 1'b0} : 10'd0;
    wire [9:0] pixel_y = (phase == PH_ACTIVE)
        ? {1'b0, logical_y, 1'b0}
        : blank_pixel_y;

    always @(posedge clk) begin
        if (!resetn) begin
            // Render one reset-state frame before the first game frame_tick,
            // matching the production timing core.  Starting in PH_FRAME would
            // advance TITLE scroll once before fast mode's first visible pixel.
            phase <= PH_BLANK;
            blank_step <= 0;
            logical_x <= 0;
            logical_y <= 0;
        end else begin
            case (phase)
                PH_FRAME: begin
                    blank_step <= 0;
                    phase <= PH_BLANK;
                end
                PH_BLANK: begin
                    if (blank_step == 5'd24) begin
                        logical_x <= 0;
                        phase <= PH_ACTIVE;
                    end else begin
                        blank_step <= blank_step + 1'b1;
                    end
                end
                default: begin
                    if (logical_x == 9'd319) begin
                        logical_x <= 0;
                        if (logical_y == 8'd239) begin
                            logical_y <= 0;
                            phase <= PH_FRAME;
                        end else begin
                            logical_y <= logical_y + 1'b1;
                            blank_step <= 0;
                            phase <= PH_BLANK;
                        end
                    end else begin
                        logical_x <= logical_x + 1'b1;
                    end
                end
            endcase
        end
    end

    wire left_press;
    wire action_press;
    wire right_press;
    last_signal_input_mapper u_input_mapper (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .left_level(btn_left),
        .action_level(btn_action),
        .right_level(btn_right),
        .left_press(left_press),
        .action_press(action_press),
        .right_press(right_press)
    );

    wire [5:0] jump_timer;
    wire [6:0] invuln;
    wire [4:0] hit_flash;
    wire [4:0] action_flash;
    wire [2:0] prompt_slot;
    wire [3:0] chain;
    wire [23:0] high_score;
    wire [15:0] run_frames;
    wire [9:0] scroll;
    wire signed [5:0] curve;
    wire [`LS_ROWS-1:0] row_valid;
    wire [`LS_ROWS*8-1:0] row_depth;
    wire [`LS_ROWS*3-1:0] row_obstacle;
    wire [`LS_ROWS*3-1:0] row_pickup;
    wire [`LS_ROWS*2-1:0] row_kind;
    wire [`LS_ROWS-1:0] row_switched;
    wire [`LS_ROWS*8-1:0] row_y;
    wire [`LS_ROWS*8-1:0] row_spread;
    wire [`LS_ROWS*4-1:0] row_scale;

    last_signal_state u_state (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .left_press(left_press), .action_press(action_press),
        .right_press(right_press),
        .state(debug_state), .player_lane(debug_lane),
        .jump_timer(jump_timer), .health(debug_health),
        .invuln(invuln), .hit_flash(hit_flash),
        .action_flash(action_flash), .prompt_kind(debug_prompt),
        .prompt_slot(prompt_slot), .chain(chain), .score(debug_score),
        .high_score(high_score), .run_frames(run_frames),
        .relay_count(debug_relay_count), .scroll(scroll), .curve(curve),
        .row_valid_bus(row_valid), .row_depth_bus(row_depth),
        .row_obstacle_bus(row_obstacle), .row_pickup_bus(row_pickup),
        .row_kind_bus(row_kind), .row_switched_bus(row_switched),
        .row_y_bus(row_y), .row_spread_bus(row_spread),
        .row_scale_bus(row_scale)
    );

    last_signal_renderer u_renderer (
        .clk(clk), .resetn(resetn), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .state(debug_state), .player_lane(debug_lane),
        .jump_timer(jump_timer), .health(debug_health),
        .invuln_timer(invuln), .hit_flash(hit_flash),
        .action_flash(action_flash), .prompt_kind(debug_prompt),
        .prompt_slot(prompt_slot), .score(debug_score),
        .high_score(high_score), .run_frames(run_frames),
        .relay_count(debug_relay_count), .scroll(scroll), .curve(curve),
        .row_valid_bus(row_valid), .row_depth_bus(row_depth),
        .row_y_bus(row_y), .row_spread_bus(row_spread),
        .row_obstacle_bus(row_obstacle), .row_pickup_bus(row_pickup),
        .row_kind_bus(row_kind), .row_switched_bus(row_switched),
        .row_scale_bus(row_scale), .rgb(rgb)
    );

    reg [3:0] valid_pipe;
    reg [9:0] x_pipe0, x_pipe1, x_pipe2, x_pipe3;
    reg [9:0] y_pipe0, y_pipe1, y_pipe2, y_pipe3;
    always @(posedge clk) begin
        if (!resetn) begin
            valid_pipe <= 4'b0000;
            x_pipe0 <= 0;
            x_pipe1 <= 0;
            x_pipe2 <= 0;
            x_pipe3 <= 0;
            y_pipe0 <= 0;
            y_pipe1 <= 0;
            y_pipe2 <= 0;
            y_pipe3 <= 0;
        end else begin
            valid_pipe <= {valid_pipe[2:0], source_valid};
            x_pipe0 <= pixel_x;
            x_pipe1 <= x_pipe0;
            x_pipe2 <= x_pipe1;
            x_pipe3 <= x_pipe2;
            y_pipe0 <= pixel_y;
            y_pipe1 <= y_pipe0;
            y_pipe2 <= y_pipe1;
            y_pipe3 <= y_pipe2;
        end
    end

    assign pixel_valid = valid_pipe[3];
    assign debug_frame_tick = frame_tick;
    assign debug_hsync_n = 1'b1;
    assign debug_vsync_n = 1'b1;
    // Keep debug coordinates aligned with rgb/pixel_valid.  The SDL shell can
    // therefore prove that fast mode emits exactly the even representative of
    // every production 2x2 block instead of merely counting 76,800 pixels.
    assign debug_pixel_x = x_pipe3;
    assign debug_pixel_y = y_pipe3;
    assign debug_frontend_pressed = {btn_right, btn_action, btn_left};
    assign debug_resetn_pixel = resetn;

    wire _unused_ok = &{1'b0, chain};
endmodule

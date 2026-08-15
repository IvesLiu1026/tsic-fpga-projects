`timescale 1ns/1ps
`include "game/runner_defs.vh"

module runner_state #(
    parameter integer ROWS = `RUNNER_ROWS,
    parameter integer HIT_DEPTH = `RUNNER_HIT_DEPTH,
    parameter integer START_SPAWN = 46
) (
    input  wire                clk,
    input  wire                resetn,
    input  wire                frame_tick,
    input  wire                btn_left,
    input  wire                btn_right,
    input  wire                btn_jump,
    input  wire                btn_slide,
    input  wire                btn_phase,

    output reg  [1:0]          state,
    output reg  [1:0]          player_lane,
    output reg  [5:0]          jump_timer,
    output reg  [5:0]          slide_timer,
    output reg  [1:0]          health,
    output reg  [5:0]          invuln_timer,
    output reg  [4:0]          hit_flash,
    output reg  [3:0]          collect_flash,
    output reg  [4:0]          phase_timer,
    output reg  [4:0]          phase_energy,
    output reg  [3:0]          combo,
    output reg  [23:0]         score,
    output reg  [23:0]         high_score,
    output wire [27:0]         score_bcd,
    output wire [27:0]         high_score_bcd,
    output reg  [9:0]          speed_fp,
    output reg  [9:0]          scroll,
    output reg signed [5:0]    curve,

    output wire [ROWS-1:0]     row_valid_bus,
    output wire [ROWS*8-1:0]   row_depth_bus,
    output wire [ROWS*3-1:0]   row_coin_bus,
    output wire [ROWS*3-1:0]   row_obstacle_bus,
    output wire [ROWS-1:0]     row_kind_bus,
    output wire [ROWS*8-1:0]   row_y_bus,
    output wire [ROWS*8-1:0]   row_spread_bus,
    output wire [ROWS*4-1:0]   row_scale_bus
);
    reg row_valid [0:ROWS-1];
    reg [16:0] row_depth_fp [0:ROWS-1];
    reg [2:0] row_coin [0:ROWS-1];
    reg [2:0] row_obstacle [0:ROWS-1];
    reg row_kind [0:ROWS-1];
    reg [7:0] row_y [0:ROWS-1];
    reg [7:0] row_spread [0:ROWS-1];
    reg [3:0] row_scale [0:ROWS-1];

    genvar g;
    generate
        for (g = 0; g < ROWS; g = g + 1) begin : pack_rows
            assign row_valid_bus[g] = row_valid[g];
            assign row_depth_bus[g*8 +: 8] = row_depth_fp[g][15:8];
            assign row_coin_bus[g*3 +: 3] = row_coin[g];
            assign row_obstacle_bus[g*3 +: 3] = row_obstacle[g];
            assign row_kind_bus[g] = row_kind[g];
            assign row_y_bus[g*8 +: 8] = row_y[g];
            assign row_spread_bus[g*8 +: 8] = row_spread[g];
            assign row_scale_bus[g*4 +: 4] = row_scale[g];
        end
    endgenerate

    reg btn_left_d, btn_right_d, btn_jump_d, btn_slide_d, btn_phase_d;
    reg left_pending, right_pending;
    reg [2:0] jump_buffer, slide_buffer, phase_buffer;
    wire left_press  = btn_left  & ~btn_left_d;
    wire right_press = btn_right & ~btn_right_d;
    wire jump_press  = btn_jump  & ~btn_jump_d;
    wire slide_press = btn_slide & ~btn_slide_d;
    wire phase_press = btn_phase & ~btn_phase_d;
    wire phase_fire = ((phase_buffer != 0) || phase_press) &&
                      (phase_timer == 0) && (phase_energy[4] || phase_energy[3]);

    reg [5:0] spawn_clock;
    reg [3:0] pattern_id;
    reg [15:0] run_frames;
    reg [7:0] combo_clock;
    reg [23:0] pending_score_gain;
    reg score_add_pending;
    reg event_update_pending;
    reg [3:0] pending_coin_events;
    reg [3:0] pending_style_events;
    reg [3:0] pending_near_events;
    reg [3:0] pending_crash_events;
    reg pending_phase_event;
    reg [6:0] curve_clock;
    reg [2:0] curve_phase;
    wire [2:0] spawn_obstacle;
    wire [2:0] spawn_coins;
    wire spawn_kind;

    spawn_pattern u_spawn_pattern (
        .pattern_id(pattern_id),
        .obstacle_mask(spawn_obstacle),
        .coin_mask(spawn_coins),
        .obstacle_kind(spawn_kind)
    );

    wire score_bcd_busy, high_bcd_busy;
    wire score_bcd_done, high_bcd_done;
    bin2bcd_seq u_score_bcd (
        .clk(clk), .resetn(resetn), .start(frame_tick), .binary(score),
        .bcd(score_bcd), .busy(score_bcd_busy), .done(score_bcd_done)
    );
    bin2bcd_seq u_high_bcd (
        .clk(clk), .resetn(resetn), .start(frame_tick), .binary(high_score),
        .bcd(high_score_bcd), .busy(high_bcd_busy), .done(high_bcd_done)
    );

    integer i;
    reg [3:0] spawn_slot;
    reg [3:0] coin_events;
    reg [3:0] style_events;
    reg [3:0] near_events;
    reg [3:0] crash_events;
    reg phase_event;
    reg [6:0] combo_next;
    reg [2:0] energy_gain;
    reg [5:0] energy_sum;
    reg [16:0] next_depth;
    reg [23:0] score_gain;

    always @(posedge clk) begin
        if (!resetn) begin
            state          <= `STATE_TITLE;
            player_lane    <= 2'd1;
            jump_timer     <= 6'd0;
            slide_timer    <= 6'd0;
            health         <= 2'd3;
            invuln_timer   <= 6'd0;
            hit_flash      <= 5'd0;
            collect_flash  <= 4'd0;
            phase_timer    <= 5'd0;
            phase_energy   <= 5'd8;
            combo          <= 4'd0;
            combo_clock    <= 8'd0;
            pending_score_gain <= 24'd0;
            score_add_pending <= 1'b0;
            event_update_pending <= 1'b0;
            pending_coin_events <= 4'd0;
            pending_style_events <= 4'd0;
            pending_near_events <= 4'd0;
            pending_crash_events <= 4'd0;
            pending_phase_event <= 1'b0;
            score          <= 24'd0;
            high_score     <= 24'd0;
            speed_fp       <= 10'd288;
            scroll         <= 10'd0;
            curve          <= 6'sd0;
            curve_clock    <= 7'd0;
            curve_phase    <= 3'd0;
            spawn_clock    <= START_SPAWN;
            pattern_id     <= 4'd0;
            run_frames     <= 16'd0;
            btn_left_d     <= 1'b0;
            btn_right_d    <= 1'b0;
            btn_jump_d     <= 1'b0;
            btn_slide_d    <= 1'b0;
            btn_phase_d    <= 1'b0;
            left_pending   <= 1'b0;
            right_pending  <= 1'b0;
            jump_buffer    <= 3'd0;
            slide_buffer   <= 3'd0;
            phase_buffer   <= 3'd0;
            for (i = 0; i < ROWS; i = i + 1) begin
                row_valid[i]    <= 1'b0;
                row_depth_fp[i] <= 17'd0;
                row_coin[i]     <= 3'd0;
                row_obstacle[i] <= 3'd0;
                row_kind[i]     <= 1'b0;
            end
        end else begin
            if (!frame_tick) begin
                if (event_update_pending) begin
                    event_update_pending <= 1'b0;

                    score_gain = 24'd1 + (combo[3] ? 24'd1 : 24'd0);
                    if (pending_coin_events != 0)
                        score_gain = score_gain + 24'd10 + {16'd0, combo, 1'b0};
                    if (pending_style_events != 0)
                        score_gain = score_gain + 24'd35 + {15'd0, combo, 2'b00};
                    if (pending_near_events != 0)
                        score_gain = score_gain + 24'd18 + {16'd0, combo, 1'b0};
                    if (pending_phase_event)
                        score_gain = score_gain + 24'd75 + {17'd0, combo, 3'b000};
                    pending_score_gain <= score_gain;
                    score_add_pending <= 1'b1;

                    case ({pending_style_events != 0,
                           pending_near_events != 0,
                           pending_coin_events != 0})
                        3'b001: energy_gain = 3'd1;
                        3'b010: energy_gain = 3'd2;
                        3'b011: energy_gain = 3'd3;
                        3'b100: energy_gain = 3'd3;
                        3'b101: energy_gain = 3'd4;
                        3'b110: energy_gain = 3'd5;
                        3'b111: energy_gain = 3'd6;
                        default: energy_gain = 3'd0;
                    endcase
                    energy_sum = {1'b0, phase_energy} + {3'b000, energy_gain};
                    if (energy_gain != 0) begin
                        if (energy_sum[5] || (energy_sum[4] && energy_sum[3]))
                            phase_energy <= 5'd24;
                        else
                            phase_energy <= energy_sum[4:0];
                    end

                    if ((pending_crash_events != 0) && (invuln_timer == 0)) begin
                        combo         <= 4'd0;
                        combo_clock   <= 8'd0;
                        invuln_timer  <= 6'd55;
                        hit_flash     <= 5'd12;
                        if (speed_fp > 10'd320) speed_fp <= speed_fp - 10'd32;
                        if (health == 1) begin
                            health <= 2'd0;
                            state  <= `STATE_OVER;
                        end else begin
                            health <= health - 1'b1;
                        end
                    end else if ((pending_coin_events != 0) || (pending_style_events != 0) ||
                                  (pending_near_events != 0) || pending_phase_event) begin
                        combo_next = {3'd0,combo} + {3'd0,pending_coin_events} +
                                     {3'd0,pending_near_events} +
                                     {2'd0,pending_style_events,1'b0} +
                                     (pending_phase_event ? 7'd3 : 7'd0);
                        combo <= (combo_next > 15) ? 4'd15 : combo_next[3:0];
                        combo_clock <= 8'd180;
                        if (pending_coin_events != 0) collect_flash <= 4'd5;
                        if (pending_phase_event) collect_flash <= 4'd8;
                    end else if (combo_clock != 0) begin
                        combo_clock <= combo_clock - 1'b1;
                    end else if ((combo != 0) && (run_frames[4:0] == 0)) begin
                        combo <= combo - 1'b1;
                    end
                end else if (score_add_pending) begin
                    score <= score + pending_score_gain;
                    score_add_pending <= 1'b0;
                end
            end
            btn_left_d  <= btn_left;
            btn_right_d <= btn_right;
            btn_jump_d  <= btn_jump;
            btn_slide_d <= btn_slide;
            btn_phase_d <= btn_phase;
            if (left_press)   left_pending  <= 1'b1;
            if (right_press)  right_pending <= 1'b1;
            if (jump_press)   jump_buffer   <= 3'd7;
            if (slide_press)  slide_buffer  <= 3'd7;
            if (phase_press)  phase_buffer  <= 3'd7;

            if (frame_tick) begin
                if (hit_flash != 0) hit_flash <= hit_flash - 1'b1;
                if (collect_flash != 0) collect_flash <= collect_flash - 1'b1;
                if (phase_timer != 0) phase_timer <= phase_timer - 1'b1;
                if (curve_clock == 7'd127) begin
                    curve_clock <= 7'd0;
                    curve_phase <= curve_phase + 1'b1;
                end else begin
                    curve_clock <= curve_clock + 1'b1;
                end
                case (curve_phase)
                    3'd0: curve <=  6'sd0;
                    3'd1: curve <=  6'sd5;
                    3'd2: curve <=  6'sd10;
                    3'd3: curve <=  6'sd5;
                    3'd4: curve <=  6'sd0;
                    3'd5: curve <= -6'sd5;
                    3'd6: curve <= -6'sd10;
                    default: curve <= -6'sd5;
                endcase

                case (state)
                    `STATE_TITLE: begin
                        scroll <= scroll + 10'd5;
                        if ((jump_buffer != 0) || (slide_buffer != 0) || (phase_buffer != 0) ||
                            jump_press || slide_press || phase_press) begin
                            state         <= `STATE_PLAY;
                            player_lane   <= 2'd1;
                            jump_timer    <= 6'd0;
                            slide_timer   <= 6'd0;
                            health        <= 2'd3;
                            invuln_timer  <= 6'd0;
                            phase_timer   <= 5'd0;
                            phase_energy  <= 5'd8;
                            combo         <= 4'd0;
                            combo_clock   <= 8'd0;
                            score         <= 24'd0;
                            score_add_pending <= 1'b0;
                            event_update_pending <= 1'b0;
                            speed_fp      <= 10'd288;
                            scroll        <= 10'd0;
                            spawn_clock   <= 6'd14;
                            pattern_id    <= run_frames[7:4];
                            run_frames    <= 16'd0;
                            jump_buffer   <= 3'd0;
                            slide_buffer  <= 3'd0;
                            phase_buffer  <= 3'd0;
                            left_pending  <= 1'b0;
                            right_pending <= 1'b0;
                            for (i = 0; i < ROWS; i = i + 1) begin
                                row_valid[i]    <= 1'b0;
                                row_depth_fp[i] <= 17'd0;
                                row_coin[i]     <= 3'd0;
                                row_obstacle[i] <= 3'd0;
                            end
                        end
                    end

                    `STATE_PAUSE: begin
                        if ((jump_buffer != 0) || (slide_buffer != 0) || (phase_buffer != 0) ||
                            jump_press || slide_press || phase_press) begin
                            state        <= `STATE_PLAY;
                            jump_buffer  <= 3'd0;
                            slide_buffer <= 3'd0;
                            phase_buffer <= 3'd0;
                        end
                    end

                    `STATE_OVER: begin
                        scroll <= scroll + 10'd2;
                        if (score > high_score) high_score <= score;
                        if ((jump_buffer != 0) || (slide_buffer != 0) || (phase_buffer != 0) ||
                            jump_press || slide_press || phase_press) begin
                            state         <= `STATE_PLAY;
                            player_lane   <= 2'd1;
                            jump_timer    <= 6'd0;
                            slide_timer   <= 6'd0;
                            health        <= 2'd3;
                            invuln_timer  <= 6'd0;
                            phase_timer   <= 5'd0;
                            phase_energy  <= 5'd8;
                            combo         <= 4'd0;
                            combo_clock   <= 8'd0;
                            score         <= 24'd0;
                            score_add_pending <= 1'b0;
                            event_update_pending <= 1'b0;
                            speed_fp      <= 10'd288;
                            scroll        <= 10'd0;
                            spawn_clock   <= 6'd14;
                            pattern_id    <= pattern_id + 4'd5;
                            run_frames    <= 16'd0;
                            jump_buffer   <= 3'd0;
                            slide_buffer  <= 3'd0;
                            phase_buffer  <= 3'd0;
                            left_pending  <= 1'b0;
                            right_pending <= 1'b0;
                            phase_buffer  <= 3'd0;
                            for (i = 0; i < ROWS; i = i + 1) begin
                                row_valid[i]    <= 1'b0;
                                row_depth_fp[i] <= 17'd0;
                                row_coin[i]     <= 3'd0;
                                row_obstacle[i] <= 3'd0;
                            end
                        end
                    end

                    default: begin // STATE_PLAY
                        if (btn_left && btn_right) begin
                            state         <= `STATE_PAUSE;
                            left_pending  <= 1'b0;
                            right_pending <= 1'b0;
                            jump_buffer   <= 3'd0;
                            slide_buffer  <= 3'd0;
                            phase_buffer  <= 3'd0;
                        end else begin
                            run_frames <= run_frames + 1'b1;
                            scroll <= scroll + {4'd0, speed_fp[9:4]};
                            if ((run_frames[6:0] == 0) && (speed_fp < 10'd576))
                                speed_fp <= speed_fp + 10'd3;

                            if ((left_pending || left_press) && !(right_pending || right_press)) begin
                                if (player_lane != 0) player_lane <= player_lane - 1'b1;
                            end else if ((right_pending || right_press) && !(left_pending || left_press)) begin
                                if (player_lane != 2) player_lane <= player_lane + 1'b1;
                            end
                            left_pending  <= 1'b0;
                            right_pending <= 1'b0;

                            if (jump_timer != 0) jump_timer <= jump_timer - 1'b1;
                            if (slide_timer != 0) slide_timer <= slide_timer - 1'b1;
                            if (((jump_buffer != 0) || jump_press) && (jump_timer == 0) && (slide_timer == 0)) begin
                                jump_timer  <= 6'd42;
                                jump_buffer <= 3'd0;
                            end else if ((jump_buffer != 0) && !jump_press) begin
                                jump_buffer <= jump_buffer - 1'b1;
                            end
                            if (((slide_buffer != 0) || slide_press) && (slide_timer == 0) && (jump_timer < 6'd7)) begin
                                slide_timer  <= 6'd30;
                                slide_buffer <= 3'd0;
                            end else if ((slide_buffer != 0) && !slide_press) begin
                                slide_buffer <= slide_buffer - 1'b1;
                            end
                            if (phase_fire) begin
                                phase_timer  <= 5'd18;
                                phase_energy <= phase_energy - 5'd8;
                                phase_buffer <= 3'd0;
                            end else if ((phase_buffer != 0) && !phase_press) begin
                                phase_buffer <= phase_buffer - 1'b1;
                            end
                            if (invuln_timer != 0) invuln_timer <= invuln_timer - 1'b1;

                            coin_events  = 4'd0;
                            style_events = 4'd0;
                            near_events  = 4'd0;
                            crash_events = 4'd0;
                            phase_event  = 1'b0;
                            spawn_slot   = 4'hF;
                            for (i = 0; i < ROWS; i = i + 1) begin
                                if (!row_valid[i] && (spawn_slot == 4'hF))
                                    spawn_slot = i;
                                if (row_valid[i]) begin
                                    next_depth = row_depth_fp[i] + {7'd0, speed_fp};
                                    row_depth_fp[i] <= next_depth;
                                    if ((row_depth_fp[i][15:8] < HIT_DEPTH) &&
                                        (next_depth[15:8] >= HIT_DEPTH)) begin
                                        if (row_coin[i][player_lane]) begin
                                            coin_events = coin_events + 1'b1;
                                            row_coin[i][player_lane] <= 1'b0;
                                        end
                                        if (row_obstacle[i][player_lane]) begin
                                            if ((!row_kind[i] && (jump_timer > 6'd7)) ||
                                                ( row_kind[i] && (slide_timer > 6'd4)))
                                                style_events = style_events + 1'b1;
                                            else if (((phase_timer != 0) || phase_fire) && !phase_event) begin
                                                phase_event = 1'b1;
                                                phase_timer <= 5'd0;
                                            end
                                            else
                                                crash_events = crash_events + 1'b1;
                                        end else if (((((row_obstacle[i] << 1) |
                                                       (row_obstacle[i] >> 1)) &
                                                       (3'b001 << player_lane)) != 0)) begin
                                            near_events = near_events + 1'b1;
                                        end
                                    end
                                    if (next_depth[16:8] >= 9'd260)
                                        row_valid[i] <= 1'b0;
                                end
                            end

                            pending_coin_events  <= coin_events;
                            pending_style_events <= style_events;
                            pending_near_events  <= near_events;
                            pending_crash_events <= crash_events;
                            pending_phase_event  <= phase_event;
                            event_update_pending <= 1'b1;

                            if (spawn_clock != 0) begin
                                spawn_clock <= spawn_clock - 1'b1;
                            end else if (spawn_slot != 4'hF) begin
                                row_valid[spawn_slot]    <= 1'b1;
                                row_depth_fp[spawn_slot] <= 17'd256;
                                row_coin[spawn_slot]     <= spawn_coins;
                                row_obstacle[spawn_slot] <= spawn_obstacle;
                                row_kind[spawn_slot]     <= spawn_kind;
                                pattern_id <= pattern_id + 4'd5 + {2'b00, run_frames[9:8]};
                                if (run_frames[15:11] >= 5'd24)
                                    spawn_clock <= 6'd24;
                                else
                                    spawn_clock <= 6'd48 - run_frames[15:11];
                            end
                        end
                    end
                endcase
            end
        end
    end

    reg [1:0] project_state;
    reg [3:0] project_index;
    reg project_start;
    reg [7:0] project_depth;
    wire project_busy, project_done;
    wire [7:0] project_y, project_spread;
    wire [3:0] project_scale;

    projection_engine u_projector (
        .clk(clk), .resetn(resetn), .start(project_start), .depth(project_depth),
        .busy(project_busy), .done(project_done), .screen_y(project_y),
        .lane_spread(project_spread), .scale(project_scale)
    );

    integer j;
    always @(posedge clk) begin
        if (!resetn) begin
            project_state <= 2'd0;
            project_index <= 4'd0;
            project_start <= 1'b0;
            project_depth <= 8'd0;
            for (j = 0; j < ROWS; j = j + 1) begin
                row_y[j]      <= 8'd70;
                row_spread[j] <= 8'd8;
                row_scale[j]  <= 4'd1;
            end
        end else begin
            project_start <= 1'b0;
            if (frame_tick) begin
                project_index <= 4'd0;
                project_state <= 2'd1;
            end else begin
                case (project_state)
                    2'd1: begin
                        project_depth <= row_valid[project_index] ?
                                         row_depth_fp[project_index][15:8] : 8'd0;
                        project_start <= 1'b1;
                        project_state <= 2'd2;
                    end
                    2'd2: if (project_done) begin
                        row_y[project_index]      <= project_y;
                        row_spread[project_index] <= project_spread;
                        row_scale[project_index]  <= project_scale;
                        if (project_index == ROWS - 1) begin
                            project_state <= 2'd0;
                        end else begin
                            project_index <= project_index + 1'b1;
                            project_state <= 2'd1;
                        end
                    end
                    default: project_state <= 2'd0;
                endcase
            end
        end
    end
endmodule

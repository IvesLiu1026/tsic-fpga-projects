`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

// Deterministic 640x480 PPM capture for every World IC Cup presentation state.
// SCENE: 0 select, 1 play, 2 quiz, 3 kick, 4 good effect,
//        5 flood effect, 6 red-card effect, 7 over, 8 easter over, 9 flood play.
module rtl_frame_dump_tb;
    reg clk = 0;
    reg resetn = 0;
    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    integer output_file;
    integer pixel_count;
    integer scene;
    integer slot;
    reg [1023:0] output_path;

    always #1 clk = ~clk;

    coinfall_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(1'b0),
        .btn_right(1'b0),
        .btn_action(1'b0),
        .btn_kick(1'b0),
        .btn_menu(1'b0),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n)
    );

    initial begin
        if (!$value$plusargs("OUT=%s", output_path))
            output_path = "/tmp/world-ic-cup-rtl-select.ppm";
        if (!$value$plusargs("SCENE=%d", scene))
            scene = 0;

        repeat (5) @(posedge clk);
        resetn = 1;
        wait (dut.frame_tick);
        @(negedge clk);

        // Stable showcase values.  BCD outputs are forced because the shared
        // sequential converter intentionally updates over several cycles.
        force dut.score_bcd = 24'h001245;
        force dut.high_score_bcd = 24'h002610;
        force dut.rank2_score_bcd = 24'h002050;
        force dut.rank3_score_bcd = 24'h001880;
        force dut.time_bcd = 12'h045;
        force dut.combo_bcd = 12'h009;
        force dut.roulette_bcd = 12'h008;

        dut.u_state.frame_id = 16'd24;
        dut.u_state.selected_player = scene[2:0] % 5;
        dut.u_state.player_x = 9'd144;
        dut.u_state.time_left = 7'd45;
        dut.u_state.quiz_index = 3'd2;
        dut.u_state.quiz_choice = scene == 3;
        dut.u_state.quiz_correct_side = 1'b1;
        dut.u_state.last_answer_correct = 1'b1;
        dut.u_state.kick_timer = 6'd13;
        dut.u_state.effect_kind = `CF_EFFECT_VAR_SLOW;
        dut.u_state.effect_timer = 10'd280;
        dut.u_state.water_level = 7'd0;
        dut.u_state.flood_active = 1'b0;
        dut.u_state.letter_mask = 6'b001111;
        dut.u_state.easter_complete = 1'b0;
        dut.u_state.skill_cooldown = 10'd0;
        dut.u_state.skill_timer = 10'd0;
        dut.u_state.skill_flash = 6'd0;
        dut.u_state.skill_charge = 3'd3;
        dut.u_state.roulette_flash = 6'd0;
        dut.u_state.combo_count = 8'd9;
        dut.u_state.combo_bonus = `CF_BONUS_20;
        dut.u_state.combo_progress = 4'd9;
        dut.u_state.combo_flash = 6'd0;
        dut.u_state.collect_flash = 0;
        dut.u_state.hit_flash = 0;
        dut.u_state.drop_valid = 8'h00;
        dut.u_state.scan_active = 1'b0;
        dut.u_state.effect_sweep_mode = 2'd0;

        for (slot=0; slot<8; slot=slot+1) begin
            dut.u_state.drop_x[slot] = 9'd48 + slot*9'd30;
            dut.u_state.drop_y[slot] = 8'd72 + (slot[1:0] * 8'd20);
            dut.u_state.drop_type[slot] = slot[3:0];
            dut.u_state.drop_letter[slot] = slot % 6;
            dut.u_state.drop_bounced[slot] = 1'b0;
        end

        case (scene)
            0: begin
                dut.u_state.state = `CF_STATE_SELECT;
                dut.u_state.selected_player = 3'd2;
            end
            1: begin
                dut.u_state.state = `CF_STATE_PLAY;
                dut.u_state.selected_player = 3'd3;
                dut.u_state.skill_cooldown = 10'd900;
                dut.u_state.skill_timer = 10'd360;
                dut.u_state.skill_flash = 6'd30;
                force dut.u_state.u_skill_roulette.active_skill =
                    `CF_SKILL_DOUBLE_SCORE;
                force dut.u_state.u_skill_roulette.skill_timer = 8'd8;
                dut.u_state.roulette_flash = 6'd20;
                dut.u_state.drop_valid = 8'hFF;
            end
            2: begin
                dut.u_state.state = `CF_STATE_QUIZ;
                dut.u_state.quiz_choice = 1'b0;
            end
            3: begin
                dut.u_state.state = `CF_STATE_KICK;
                dut.u_state.quiz_choice = 1'b1;
            end
            4: begin
                dut.u_state.state = `CF_STATE_EFFECT;
                dut.u_state.last_answer_correct = 1'b1;
                dut.u_state.effect_kind = `CF_EFFECT_VAR_SLOW;
            end
            5: begin
                dut.u_state.state = `CF_STATE_EFFECT;
                dut.u_state.last_answer_correct = 1'b0;
                dut.u_state.effect_kind = `CF_EFFECT_FLOOD;
                dut.u_state.flood_active = 1'b1;
                dut.u_state.water_level = 7'd28;
            end
            6: begin
                dut.u_state.state = `CF_STATE_EFFECT;
                dut.u_state.last_answer_correct = 1'b0;
                dut.u_state.effect_kind = `CF_EFFECT_RED_CARD;
            end
            7: begin
                dut.u_state.state = `CF_STATE_OVER;
                dut.u_state.letter_mask = 6'b001111;
            end
            8: begin
                dut.u_state.state = `CF_STATE_OVER;
                dut.u_state.letter_mask = 6'h3F;
                dut.u_state.easter_complete = 1'b1;
            end
            default: begin
                dut.u_state.state = `CF_STATE_PLAY;
                dut.u_state.drop_valid = 8'hFF;
                dut.u_state.drop_type[6] = `CF_DROP_SPONGE;
                dut.u_state.drop_type[7] = `CF_DROP_RED_CARD;
                dut.u_state.flood_active = 1'b1;
                dut.u_state.water_level = 7'd31;
                dut.u_state.effect_timer = 0;
            end
        endcase

        wait (de);
        output_file = $fopen(output_path, "wb");
        if (!output_file)
            $fatal(1, "cannot open frame output");
        $fwrite(output_file, "P6\n640 480\n255\n");

        pixel_count = 0;
        while (pixel_count < 307200) begin
            @(negedge clk);
            if (de) begin
                $fwrite(output_file, "%c%c%c",
                        rgb[23:16], rgb[15:8], rgb[7:0]);
                pixel_count = pixel_count + 1;
            end
        end
        $fclose(output_file);
        $display("PASS: dumped World IC Cup scene %0d (%0d active pixels)",
                 scene, pixel_count);
        $finish;
    end
endmodule

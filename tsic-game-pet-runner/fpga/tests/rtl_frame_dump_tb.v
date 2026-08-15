`timescale 1ns/1ps
`include "game/pet_run_defs.vh"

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
    reg [1023:0] output_path;

    always #1 clk = ~clk;

    pet_run_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_jump(1'b0),
        .btn_slide(1'b0),
        .btn_pause(1'b0),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n)
    );

    task set_play_scene;
        begin
            dut.u_state.state = `PR_STATE_PLAY;
            dut.u_state.frame_id = 16'd24;
            dut.u_state.player_y_q4 = 12'd2656;
            dut.u_state.player_vy_q4 = 9'sd0;
            dut.u_state.jump_count = 2'd0;
            dut.u_state.air_frames = 6'd0;
            dut.u_state.slide_timer = 6'd0;
            dut.u_state.inv_timer = 7'd0;
            dut.u_state.shield = 1'b0;
            dut.u_state.magnet_timer = 9'd0;
            dut.u_state.double_timer = 9'd0;
            dut.u_state.spin_timer = 5'd0;
            dut.u_state.energy_q4 = 14'd12288;
            dut.u_state.jelly_total = 12'd37;
            dut.u_state.combo = 7'd18;
            dut.u_state.score = 24'd12840;
            dut.u_state.high_score = 24'd24680;
            dut.u_state.travel = 16'd1450;
            dut.u_state.scroll = 10'd96;
            dut.u_state.collect_flash = 5'd0;
            dut.u_state.hit_flash = 5'd0;
            dut.u_state.pattern_flash = 7'd0;
            dut.u_state.pattern_active = 1'b1;
            dut.u_state.pattern_id = 4'd4;
            dut.u_state.pattern_origin = 12'sd8;
            dut.u_state.jelly_collected = 18'b000000000000000011;
            dut.u_state.hazard_hit = 3'b000;
            dut.u_state.power_present = 1'b1;
            dut.u_state.power_kind = `PR_POWER_SHIELD;
            dut.u_state.power_got = 1'b0;
            dut.u_state.food_present = 1'b1;
            dut.u_state.food_got = 1'b0;
            dut.u_state.scan_active = 1'b0;

            // The dump starts immediately after forcing the scene, before the
            // next frame_tick. Override the converter wires with matching BCD
            // so the first scanline already contains the requested values.
            force dut.score_bcd = 28'h0012840;
            force dut.jelly_bcd = 12'h037;
        end
    endtask

    initial begin
        if (!$value$plusargs("OUT=%s", output_path))
            output_path = "/tmp/pet-run-rtl-title.ppm";
        if (!$value$plusargs("SCENE=%d", scene))
            scene = 0;

        repeat (5) @(posedge clk);
        resetn = 1;
        wait (dut.frame_tick);
        @(negedge clk);

        case (scene)
            0: begin
                dut.u_state.state = `PR_STATE_TITLE;
                dut.u_state.frame_id = 16'd16;
            end

            1: begin
                set_play_scene();
            end

            2: begin
                set_play_scene();
                dut.u_state.frame_id = 16'd30;
                dut.u_state.player_y_q4 = 12'd1696;
                dut.u_state.player_vy_q4 = -9'sd32;
                dut.u_state.jump_count = 2'd2;
                dut.u_state.air_frames = 6'd12;
                dut.u_state.spin_timer = 5'd15;
                dut.u_state.pattern_id = 4'd7;
                dut.u_state.pattern_origin = -12'sd24;
                dut.u_state.power_present = 1'b0;
                dut.u_state.food_present = 1'b0;
            end

            3: begin
                set_play_scene();
                dut.u_state.frame_id = 16'd40;
                dut.u_state.slide_timer = 6'd24;
                dut.u_state.pattern_id = 4'd2;
                dut.u_state.pattern_origin = 12'sd0;
                dut.u_state.power_present = 1'b0;
                dut.u_state.food_present = 1'b0;
                dut.u_state.jelly_collected = 18'd0;
            end

            4: begin
                set_play_scene();
                dut.u_state.state = `PR_STATE_PAUSE;
                dut.u_state.frame_id = 16'd48;
            end

            default: begin
                set_play_scene();
                dut.u_state.state = `PR_STATE_OVER;
                dut.u_state.frame_id = 16'd32;
                dut.u_state.pattern_active = 1'b0;
                dut.u_state.energy_q4 = 14'd0;
                dut.u_state.score = 24'd24680;
                dut.u_state.jelly_total = 12'd64;
                force dut.score_bcd = 28'h0024680;
                force dut.jelly_bcd = 12'h064;
            end
        endcase

        // de is delayed to match the renderer pipeline. Waiting for its first
        // assertion captures exactly the active 640x480 frame seen by TMDS.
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
        $display("PASS: dumped %0d active RTL pixels", pixel_count);
        $finish;
    end
endmodule

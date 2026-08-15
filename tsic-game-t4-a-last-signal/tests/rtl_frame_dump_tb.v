`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module rtl_frame_dump_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg btn_left = 1'b0;
    reg btn_action = 1'b0;
    reg btn_right = 1'b0;

    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    wire debug_frame_tick;
    wire [1:0] debug_state;
    wire [1:0] debug_player_lane;
    wire [1:0] debug_health;
    wire [1:0] debug_prompt_kind;
    wire [2:0] debug_prompt_slot;
    wire [1:0] debug_relay_count;
    wire [23:0] debug_score;
    wire [9:0] debug_pixel_x;
    wire [9:0] debug_pixel_y;

    reg [8*16-1:0] scene;
    reg [8*256-1:0] output_path;
    integer file_handle;
    integer active_count;
    integer nonblack_count;

    always #1 clk = ~clk;

    last_signal_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(btn_left),
        .btn_action(btn_action),
        .btn_right(btn_right),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .debug_frame_tick(debug_frame_tick),
        .debug_state(debug_state),
        .debug_player_lane(debug_player_lane),
        .debug_health(debug_health),
        .debug_prompt_kind(debug_prompt_kind),
        .debug_prompt_slot(debug_prompt_slot),
        .debug_relay_count(debug_relay_count),
        .debug_score(debug_score),
        .debug_pixel_x(debug_pixel_x),
        .debug_pixel_y(debug_pixel_y)
    );

    task wait_for_next_frame;
        begin
            @(negedge clk);
            while (debug_frame_tick) @(negedge clk);
            while (!debug_frame_tick) @(negedge clk);
        end
    endtask

    task force_graybox_scene;
        begin
            // Force packed renderer-facing wires.  This preserves the real
            // timing, blanking selector, pipeline, palette, and video core
            // while making screenshots deterministic and immediately useful.
            force dut.player_lane = 2'd1;
            if (scene == "jump") force dut.jump_timer = 6'd20;
            else force dut.jump_timer = 6'd0;
            force dut.health = 2'd3;
            force dut.invuln = 7'd0;
            if (scene == "hit") force dut.hit_flash = 5'd10;
            else force dut.hit_flash = 5'd0;
            force dut.action_flash = 5'd8;
            force dut.prompt_kind = `LS_PROMPT_SWITCH;
            force dut.prompt_slot = 3'd2;
            force dut.chain = 4'd5;
            force dut.score = 24'h0012A4;
            force dut.high_score = 24'h002580;
            force dut.run_frames = 16'h0108;
            force dut.relay_count = 2'd2;
            force dut.scroll = 10'd372;
            force dut.curve = -6'sd5;

            force dut.row_valid = 6'b00_1111;
            force dut.row_depth = {8'd0, 8'd0, 8'd214, 8'd176, 8'd140, 8'd96};
            force dut.row_y = {8'd70, 8'd70, 8'd210, 8'd166, 8'd128, 8'd92};
            force dut.row_spread = {8'd8, 8'd8, 8'd98, 8'd70, 8'd42, 8'd20};
            force dut.row_scale = {4'd1, 4'd1, 4'd7, 4'd6, 4'd4, 4'd2};
            force dut.row_obstacle = {
                3'b000, 3'b000, 3'b000, 3'b011, 3'b010, 3'b001
            };
            force dut.row_pickup = {
                3'b000, 3'b000, 3'b101, 3'b100, 3'b001, 3'b110
            };
            force dut.row_kind = {
                `LS_KIND_BLOCK, `LS_KIND_BLOCK, `LS_KIND_RELAY,
                `LS_KIND_SWITCH, `LS_KIND_JUMP, `LS_KIND_BLOCK
            };
            force dut.row_switched = 6'b00_0000;

            if (scene == "title") begin
                force dut.state = `LS_STATE_TITLE;
                // Production TITLE starts with no active traffic rows.  Keep
                // the forced showcase rows out of this poster-style proof.
                force dut.row_valid = 6'b00_0000;
            end else if (scene == "result") begin
                force dut.state = `LS_STATE_RESULT;
                force dut.health = 2'd0;
            end else begin
                force dut.state = `LS_STATE_PLAY;
            end
        end
    endtask

    initial begin
        scene = "play";
        output_path = "last-signal-frame.ppm";
        if (!$value$plusargs("SCENE=%s", scene)) begin end
        if (!$value$plusargs("OUT=%s", output_path)) begin end

        repeat (4) @(negedge clk);
        resetn = 1'b1;
        force_graybox_scene();

        // Warm the line selector and align capture to a true frame boundary.
        wait_for_next_frame();
        file_handle = $fopen(output_path, "wb");
        if (file_handle == 0)
            $fatal(1, "cannot open frame output %s", output_path);
        $fwrite(file_handle, "P6\n640 480\n255\n");

        active_count = 0;
        nonblack_count = 0;
        while (active_count < 640*480) begin
            if (de) begin
                if ((debug_pixel_x >= 640) || (debug_pixel_y >= 480))
                    $fatal(1, "pipeline coordinate mismatch while dumping frame");
                $fwrite(file_handle, "%c%c%c", rgb[23:16], rgb[15:8], rgb[7:0]);
                active_count = active_count + 1;
                if (rgb != 24'h000000) nonblack_count = nonblack_count + 1;
            end
            @(negedge clk);
        end
        $fclose(file_handle);

        if (nonblack_count < 1000)
            $fatal(1, "captured frame is unexpectedly blank");
        $display("PASS: wrote %0d active RTL pixels for %0s to %0s",
                 active_count, scene, output_path);
        $finish;
    end
endmodule

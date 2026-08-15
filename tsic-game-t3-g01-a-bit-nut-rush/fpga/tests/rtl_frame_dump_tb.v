`timescale 1ns/1ps
`include "bit_nut_defs.vh"

module rtl_frame_dump_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg left = 1'b0;
    reg right = 1'b0;
    reg jump = 1'b0;
    reg bank = 1'b0;
    reg menu = 1'b0;
    wire [23:0] rgb;
    wire de;
    wire hsync_n;
    wire vsync_n;
    wire frame_tick;
    wire [1:0] debug_mode;
    wire [1:0] debug_hp;
    wire [6:0] debug_risk;
    wire [19:0] debug_score;
    wire [6:0] debug_seconds;

    reg [8*32-1:0] scene;
    reg [8*256-1:0] output_path;
    integer file_handle;
    integer active_count;

    always #1 clk = ~clk;

    bit_nut_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(left),
        .btn_right(right),
        .btn_jump(jump),
        .btn_bank(bank),
        .btn_menu(menu),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n),
        .frame_tick_out(frame_tick),
        .debug_mode(debug_mode),
        .debug_hp(debug_hp),
        .debug_risk(debug_risk),
        .debug_score(debug_score),
        .debug_seconds(debug_seconds)
    );

    task wait_for_next_frame;
        begin
            @(negedge clk);
            while (frame_tick) @(negedge clk);
            while (!frame_tick) @(negedge clk);
        end
    endtask

    task force_play_scene;
        begin
            force dut.u_state.mode = `BN_STATE_PLAY;
            force dut.u_state.hp = 2'd3;
            force dut.u_state.banked = 20'd42;
            force dut.u_state.unbanked = 20'd17;
            force dut.u_state.risk = 7'd48;
            force dut.u_state.player_x = 9'd72;
            force dut.u_state.player_y_q4 = 13'sd2944;
            force dut.u_state.obstacle_active = 1'b1;
            force dut.u_state.obstacle_x = 9'd235;
            force dut.u_state.obstacle_type = 2'd2;
            force dut.u_state.terrain_active = 1'b0;
            force dut.u_state.terrain_x = 10'd0;
            force dut.u_state.terrain_type = `BN_TERRAIN_PLATFORM_LOW;
            // Force packed renderer nets instead of unpacked memory words;
            // Icarus cannot force an individual word of a variable array.
            force dut.slot_valid = 8'b0011_1111;
            force dut.slot_scattered = 8'b0010_0000;
            force dut.slot_x_packed = {
                9'd0, 9'd0, 9'd98, 9'd260,
                9'd215, 9'd184, 9'd148, 9'd112
            };
            force dut.slot_y_packed = {
                8'd0, 8'd0, 8'd164, 8'd142,
                8'd91, 8'd52, 8'd104, 8'd68
            };
            force dut.slot_type_packed = {
                4'd0, 4'd0, `BN_ITEM_COIN, `BN_ITEM_MINUS,
                `BN_ITEM_FLIGHT, `BN_ITEM_SHIELD,
                `BN_ITEM_GOLD, `BN_ITEM_COIN
            };
        end
    endtask

    initial begin
        scene = "title";
        output_path = "build/rtl-frames/bit-nut-title.ppm";
        if (!$value$plusargs("SCENE=%s", scene)) begin end
        if (!$value$plusargs("OUT=%s", output_path)) begin end

        repeat (4) @(negedge clk);
        resetn = 1'b1;
        if (scene != "title") begin
            force_play_scene();
            if (scene == "skills") begin
                force dut.u_state.risk = 7'd104;
                force dut.u_state.shield = 1'b1;
                force dut.u_state.flight_timer = 9'd210;
                force dut.u_state.magnet_timer = 9'd180;
                force dut.u_state.clone_timer = 9'd160;
                force dut.u_state.ghost_timer = 9'd140;
                force dut.u_state.double_timer = 9'd120;
            end else if (scene == "jump1") begin
                force dut.u_state.player_y_q4 = 13'sd1920;
                force dut.u_state.player_vy_q4 = -11'sd44;
                force dut.u_state.jump_stage = 2'd1;
            end else if (scene == "jump2") begin
                force dut.u_state.player_y_q4 = 13'sd1440;
                force dut.u_state.player_vy_q4 = -11'sd52;
                force dut.u_state.jump_stage = 2'd2;
            end else if (scene == "invert") begin
                force dut.u_state.risk = 7'd118;
                force dut.u_state.invert_timer = 9'd150;
                force dut.u_state.player_y_q4 = 13'sd512;
                force dut.slot_type_packed = {
                    4'd0, 4'd0, `BN_ITEM_COIN, `BN_ITEM_MINUS,
                    `BN_ITEM_FLIGHT, `BN_ITEM_INVERT,
                    `BN_ITEM_GOLD, `BN_ITEM_COIN
                };
            end else if (scene == "mirror") begin
                force dut.u_state.risk = 7'd86;
                force dut.u_state.mirror_timer = 9'd150;
            end else if (scene == "course") begin
                // Low first-jump route with food above and on the runway.
                force dut.u_state.obstacle_active = 1'b0;
                force dut.u_state.terrain_active = 1'b1;
                force dut.u_state.terrain_x = 10'd230; // [166,230)
                force dut.u_state.terrain_type =
                    `BN_TERRAIN_PLATFORM_LOW;
                force dut.u_state.player_x = 9'd176;
                force dut.u_state.player_y_q4 = 13'sd2432; // y=152
                force dut.u_state.jump_stage = 2'd0;
                force dut.slot_valid = 8'b0000_1111;
                force dut.slot_scattered = 8'd0;
                force dut.slot_x_packed = {
                    9'd0, 9'd0, 9'd0, 9'd0,
                    9'd265, 9'd205, 9'd170, 9'd118
                };
                force dut.slot_y_packed = {
                    8'd0, 8'd0, 8'd0, 8'd0,
                    8'd192, 8'd158, 8'd126, 8'd82
                };
                force dut.slot_type_packed = {
                    4'd0, 4'd0, 4'd0, 4'd0,
                    `BN_ITEM_PLUS, `BN_ITEM_GOLD,
                    `BN_ITEM_COIN, `BN_ITEM_SHIELD
                };
            end else if (scene == "platform") begin
                // High route: player feet align exactly with y=144.
                force dut.u_state.obstacle_active = 1'b0;
                force dut.u_state.terrain_active = 1'b1;
                force dut.u_state.terrain_x = 10'd190; // [126,190)
                force dut.u_state.terrain_type =
                    `BN_TERRAIN_PLATFORM_HIGH;
                force dut.u_state.player_x = 9'd150;
                force dut.u_state.player_y_q4 = 13'sd1920; // y=120
                force dut.u_state.jump_stage = 2'd0;
                force dut.slot_valid = 8'b0000_0111;
                force dut.slot_scattered = 8'd0;
                force dut.slot_x_packed = {
                    9'd0, 9'd0, 9'd0, 9'd0,
                    9'd0, 9'd218, 9'd168, 9'd116
                };
                force dut.slot_y_packed = {
                    8'd0, 8'd0, 8'd0, 8'd0,
                    8'd0, 8'd146, 8'd102, 8'd62
                };
                force dut.slot_type_packed = {
                    4'd0, 4'd0, 4'd0, 4'd0,
                    4'd0, `BN_ITEM_PLUS,
                    `BN_ITEM_GOLD, `BN_ITEM_COIN
                };
            end else if (scene == "gap") begin
                force dut.u_state.obstacle_active = 1'b0;
                force dut.u_state.terrain_active = 1'b1;
                force dut.u_state.terrain_x = 10'd220; // [156,220)
                force dut.u_state.terrain_type =
                    `BN_TERRAIN_GAP_WIDE;
                force dut.u_state.player_x = 9'd116;
                force dut.u_state.player_y_q4 = 13'sd2944;
                force dut.slot_valid = 8'b0000_0111;
                force dut.slot_scattered = 8'd0;
                force dut.slot_x_packed = {
                    9'd0, 9'd0, 9'd0, 9'd0,
                    9'd0, 9'd184, 9'd246, 9'd92
                };
                force dut.slot_y_packed = {
                    8'd0, 8'd0, 8'd0, 8'd0,
                    8'd0, 8'd194, 8'd112, 8'd74
                };
                force dut.slot_type_packed = {
                    4'd0, 4'd0, 4'd0, 4'd0,
                    4'd0, `BN_ITEM_COIN,
                    `BN_ITEM_SHIELD, `BN_ITEM_GOLD
                };
            end else if (scene == "rain-road") begin
                // Eight vertically separated descriptors exercise dense rain
                // without exceeding the renderer's three-items-per-row budget.
                force dut.u_state.terrain_active = 1'b0;
                force dut.u_state.obstacle_active = 1'b1;
                force dut.u_state.obstacle_x = 9'd232;
                force dut.u_state.obstacle_type = 2'd3;
                force dut.slot_valid = 8'hff;
                force dut.slot_scattered = 8'd0;
                force dut.slot_x_packed = {
                    9'd244, 9'd270, 9'd224, 9'd178,
                    9'd132, 9'd88, 9'd42, 9'd286
                };
                force dut.slot_y_packed = {
                    8'd50, 8'd192, 8'd154, 8'd130,
                    8'd106, 8'd82, 8'd58, 8'd34
                };
                force dut.slot_type_packed = {
                    `BN_ITEM_MINUS, `BN_ITEM_PLUS,
                    `BN_ITEM_FLIGHT, `BN_ITEM_GOLD,
                    `BN_ITEM_SHIELD, `BN_ITEM_COIN,
                    `BN_ITEM_GOLD, `BN_ITEM_COIN
                };
            end else if (scene == "pause") begin
                force dut.u_state.mode = `BN_STATE_PAUSE;
            end else if (scene == "over") begin
                force dut.u_state.mode = `BN_STATE_OVER;
                force dut.u_state.hp = 2'd0;
            end
        end

        // Let the shared sequential BCD unit refresh, then align to origin.
        wait_for_next_frame();
        repeat (100) @(negedge clk);
        wait_for_next_frame();

        file_handle = $fopen(output_path, "wb");
        if (file_handle == 0)
            $fatal(1, "cannot open frame output %s", output_path);
        $fwrite(file_handle, "P6\n640 480\n255\n");
        active_count = 0;
        while (active_count < 640*480) begin
            if (de) begin
                $fwrite(file_handle, "%c%c%c",
                        rgb[23:16], rgb[15:8], rgb[7:0]);
                active_count = active_count + 1;
            end
            @(negedge clk);
        end
        $fclose(file_handle);
        $display("PASS: wrote %0d active RTL pixels for %s to %s",
                 active_count, scene, output_path);
        $finish;
    end
endmodule

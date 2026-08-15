`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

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

    coinfall_video_core dut (
        .clk(clk),
        .resetn(resetn),
        .btn_left(1'b0),
        .btn_right(1'b0),
        .btn_jump(1'b0),
        .btn_slide(1'b0),
        .btn_magnet(1'b0),
        .rgb(rgb),
        .de(de),
        .hsync_n(hsync_n),
        .vsync_n(vsync_n)
    );

    initial begin
        if (!$value$plusargs("OUT=%s", output_path))
            output_path = "/tmp/coinfall-rtl-title.ppm";
        if (!$value$plusargs("SCENE=%d", scene))
            scene = 0;

        repeat (5) @(posedge clk);
        resetn = 1;
        wait (dut.frame_tick);
        @(negedge clk);

        if (scene != 0) begin
            dut.u_state.state = `CF_STATE_PLAY;
            dut.u_state.frame_id = 16'd24;
            dut.u_state.player_x = 9'd52;
            dut.u_state.player_y_q4 = 12'd2656;
            dut.u_state.player_vy_q4 = 0;
            dut.u_state.jump_count = 0;
            dut.u_state.slide_timer = 0;
            dut.u_state.inv_timer = scene == 2 ? 7'd40 : 0;
            dut.u_state.flight_timer = 0;
            dut.u_state.penalty_timer = 0;
            dut.u_state.penalty_kind = 0;
            dut.u_state.energy = 7'd47;
            dut.u_state.magnet_meter = 7'd38;
            dut.u_state.combo = 7'd4;
            dut.u_state.travel = 16'd720;
            dut.u_state.scroll = 10'd96;
            dut.u_state.collect_flash = 0;
            dut.u_state.hit_flash = scene == 2 ? 5'd10 : 0;
            dut.u_state.obstacle_active = 1;
            dut.u_state.obstacle_x = 9'd246;
            dut.u_state.obstacle_type =
                scene == 2 ? `CF_OBS_CRATE :
                scene == 3 ? `CF_OBS_TOWER : `CF_OBS_SPIKES;
            dut.u_state.drop_valid = 8'hFF;
            dut.u_state.drop_x[0] = 9'd104;
            dut.u_state.drop_y[0] = 8'd62;
            dut.u_state.drop_type[0] = `CF_DROP_COIN;
            dut.u_state.drop_x[1] = 9'd144;
            dut.u_state.drop_y[1] = 8'd62;
            dut.u_state.drop_type[1] = `CF_DROP_GOLD;
            dut.u_state.drop_x[2] = 9'd184;
            dut.u_state.drop_y[2] = 8'd62;
            dut.u_state.drop_type[2] = `CF_DROP_FLIGHT;
            dut.u_state.drop_x[3] = 9'd104;
            dut.u_state.drop_y[3] = 8'd86;
            dut.u_state.drop_type[3] = `CF_DROP_ENERGY;
            dut.u_state.drop_x[4] = 9'd144;
            dut.u_state.drop_y[4] = 8'd86;
            dut.u_state.drop_type[4] = `CF_DROP_REVERSE;
            dut.u_state.drop_x[5] = 9'd184;
            dut.u_state.drop_y[5] = 8'd86;
            dut.u_state.drop_type[5] = `CF_DROP_SLOW;
            dut.u_state.drop_x[6] = 9'd124;
            dut.u_state.drop_y[6] = 8'd110;
            dut.u_state.drop_type[6] = `CF_DROP_REPULSE;
            dut.u_state.drop_x[7] = 9'd164;
            dut.u_state.drop_y[7] = 8'd110;
            dut.u_state.drop_type[7] = `CF_DROP_STORM;

            if (scene == 4 || scene == 5) begin
                dut.u_state.player_x = scene == 5 ? 9'd168 : 9'd96;
                dut.u_state.player_y_q4 =
                    scene == 5 ? 12'd1984 : 12'd1280;
                dut.u_state.flight_timer =
                    scene == 5 ? 9'd60 : 9'd240;
                dut.u_state.obstacle_active = 0;
                dut.u_state.drop_valid = 8'h7F;
                dut.u_state.drop_x[0] = 9'd56;
                dut.u_state.drop_y[0] = 8'd156;
                dut.u_state.drop_type[0] = `CF_DROP_GOLD;
                dut.u_state.drop_x[1] = 9'd96;
                dut.u_state.drop_y[1] = 8'd138;
                dut.u_state.drop_type[1] = `CF_DROP_COIN;
                dut.u_state.drop_x[2] = 9'd136;
                dut.u_state.drop_y[2] = 8'd120;
                dut.u_state.drop_type[2] = `CF_DROP_COIN;
                dut.u_state.drop_x[3] = 9'd176;
                dut.u_state.drop_y[3] = 8'd102;
                dut.u_state.drop_type[3] = `CF_DROP_COIN;
                dut.u_state.drop_x[4] = 9'd216;
                dut.u_state.drop_y[4] = 8'd84;
                dut.u_state.drop_type[4] = `CF_DROP_GOLD;
                dut.u_state.drop_x[5] = 9'd176;
                dut.u_state.drop_y[5] = 8'd66;
                dut.u_state.drop_type[5] = `CF_DROP_COIN;
                dut.u_state.drop_x[6] = 9'd136;
                dut.u_state.drop_y[6] = 8'd48;
                dut.u_state.drop_type[6] = `CF_DROP_COIN;
            end

            if (scene >= 6) begin
                dut.u_state.penalty_timer = 8'd192;
                case (scene)
                    6:dut.u_state.penalty_kind =
                        `CF_PENALTY_REVERSE;
                    7:dut.u_state.penalty_kind =
                        `CF_PENALTY_SLOW;
                    8:dut.u_state.penalty_kind =
                        `CF_PENALTY_REPULSE;
                    default:dut.u_state.penalty_kind =
                        `CF_PENALTY_STORM;
                endcase
            end
            dut.u_state.scan_active = 0;
            dut.u_state.collision_pending = 0;
        end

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

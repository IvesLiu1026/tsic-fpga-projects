`timescale 1ns / 1ps

module rtl_frame_dump_tb;
reg clk = 0;
reg resetn = 0;
reg btn_left = 0;
reg btn_right = 0;
reg btn_up = 0;
reg btn_down = 0;
reg btn_fire = 0;
reg btn_start = 0;
wire out_valid;
wire [23:0] out_data;
wire [0:0] out_user;
reg out_ready = 1;

integer scene = 1;
integer fd;
integer pixels = 0;
reg armed = 0;
reg capturing = 0;
reg [1023:0] out_path;

always #5 clk = ~clk;

game_core dut (
	.clk(clk),
	.resetn(resetn),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_up(btn_up),
	.btn_down(btn_down),
	.btn_fire(btn_fire),
	.btn_start(btn_start),
	.out_axis_tvalid(out_valid),
	.out_axis_tready(out_ready),
	.out_axis_tdata(out_data),
	.out_axis_tuser(out_user)
);

task wait_frame_start;
	begin
		while (!(out_valid && out_user[0]))
			@(negedge clk);
		@(negedge clk);
	end
endtask

task clear_slots;
	integer i;
	begin
		for (i = 0; i < 6; i = i + 1) begin
			dut.u_air_game_ctrl.enemy_valid[i] = 0;
			dut.u_air_game_ctrl.enemy_x[i] = 0;
			dut.u_air_game_ctrl.enemy_y[i] = 0;
		end
		for (i = 0; i < 4; i = i + 1) begin
			dut.u_air_game_ctrl.pshot_valid[i] = 0;
			dut.u_air_game_ctrl.pshot_x[i] = 0;
			dut.u_air_game_ctrl.pshot_y[i] = 0;
			dut.u_air_game_ctrl.eshot_valid[i] = 0;
			dut.u_air_game_ctrl.eshot_x[i] = 0;
			dut.u_air_game_ctrl.eshot_y[i] = 0;
		end
	end
endtask

task apply_scene;
	begin
		clear_slots();
		dut.u_air_game_ctrl.player_x = 304;
		dut.u_air_game_ctrl.player_y = 360;
		dut.u_air_game_ctrl.player_hp = 3;
		dut.u_air_game_ctrl.damage_timer = 0;
		dut.u_air_game_ctrl.state = 0;
		dut.u_air_game_ctrl.score = 42;
		dut.u_air_game_ctrl.score_bcd = 12'h042;
		dut.u_air_game_ctrl.high_score_bcd = 12'h120;
		dut.u_air_game_ctrl.survival_bcd = 12'h007;
		dut.u_air_game_ctrl.pickup_valid = 0;

		if (scene == 1) begin
			dut.u_air_game_ctrl.shoot_unlocked = 0;
			dut.u_air_game_ctrl.pickup_valid = 1;
			dut.u_air_game_ctrl.pickup_x = 224;
			dut.u_air_game_ctrl.pickup_y = 186;
			dut.u_air_game_ctrl.enemy_valid[0] = 1;
			dut.u_air_game_ctrl.enemy_x[0] = 96;
			dut.u_air_game_ctrl.enemy_y[0] = 88;
			dut.u_air_game_ctrl.enemy_valid[1] = 1;
			dut.u_air_game_ctrl.enemy_x[1] = 420;
			dut.u_air_game_ctrl.enemy_y[1] = 142;
			dut.u_air_game_ctrl.enemy_valid[2] = 1;
			dut.u_air_game_ctrl.enemy_x[2] = 256;
			dut.u_air_game_ctrl.enemy_y[2] = 252;
		end else if (scene == 2) begin
			dut.u_air_game_ctrl.shoot_unlocked = 1;
			dut.u_air_game_ctrl.score = 170;
			dut.u_air_game_ctrl.score_bcd = 12'h170;
			dut.u_air_game_ctrl.player_x = 286;
			dut.u_air_game_ctrl.enemy_valid[0] = 1;
			dut.u_air_game_ctrl.enemy_x[0] = 286;
			dut.u_air_game_ctrl.enemy_y[0] = 72;
			dut.u_air_game_ctrl.enemy_valid[1] = 1;
			dut.u_air_game_ctrl.enemy_x[1] = 116;
			dut.u_air_game_ctrl.enemy_y[1] = 174;
			dut.u_air_game_ctrl.enemy_valid[2] = 1;
			dut.u_air_game_ctrl.enemy_x[2] = 466;
			dut.u_air_game_ctrl.enemy_y[2] = 226;
			dut.u_air_game_ctrl.pshot_valid[0] = 1;
			dut.u_air_game_ctrl.pshot_x[0] = 300;
			dut.u_air_game_ctrl.pshot_y[0] = 214;
			dut.u_air_game_ctrl.pshot_valid[1] = 1;
			dut.u_air_game_ctrl.pshot_x[1] = 300;
			dut.u_air_game_ctrl.pshot_y[1] = 294;
			dut.u_air_game_ctrl.eshot_valid[0] = 1;
			dut.u_air_game_ctrl.eshot_x[0] = 129;
			dut.u_air_game_ctrl.eshot_y[0] = 264;
			dut.u_air_game_ctrl.eshot_valid[1] = 1;
			dut.u_air_game_ctrl.eshot_x[1] = 479;
			dut.u_air_game_ctrl.eshot_y[1] = 316;
		end else begin
			dut.u_air_game_ctrl.shoot_unlocked = 1;
			dut.u_air_game_ctrl.player_hp = 0;
			dut.u_air_game_ctrl.score = 230;
			dut.u_air_game_ctrl.score_bcd = 12'h230;
			dut.u_air_game_ctrl.high_score_bcd = 12'h230;
			dut.u_air_game_ctrl.state = 1;
			dut.u_air_game_ctrl.enemy_valid[0] = 1;
			dut.u_air_game_ctrl.enemy_x[0] = 304;
			dut.u_air_game_ctrl.enemy_y[0] = 202;
		end
	end
endtask

always @(negedge clk) begin
	if (resetn && out_valid && out_ready) begin
		if (!capturing && armed && out_user[0]) begin
			fd = $fopen(out_path, "wb");
			if (fd == 0)
				$fatal(1, "cannot open output frame");
			$fwrite(fd, "P6\n640 480\n255\n");
			capturing = 1;
			pixels = 0;
		end

		if (capturing) begin
			$fwrite(fd, "%c%c%c", out_data[7:0], out_data[15:8], out_data[23:16]);
			pixels = pixels + 1;
			if (pixels == 640*480) begin
				$fclose(fd);
				$display("PASS: wrote scene %0d to %0s (%0d pixels)",
					scene, out_path, pixels);
				$finish;
			end
		end
	end
end

initial begin
	if (!$value$plusargs("SCENE=%d", scene))
		scene = 1;
	if (!$value$plusargs("OUT=%s", out_path))
		out_path = "art/rtl-preview/scene.ppm";

	repeat (5) @(negedge clk);
	resetn = 1;
	wait_frame_start();
	@(negedge clk);
	apply_scene();
	armed = 1;

	repeat (1000000) @(negedge clk);
	$fatal(1, "frame capture timeout");
end
endmodule

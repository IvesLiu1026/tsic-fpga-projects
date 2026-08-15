`timescale 1ns / 1ps
`include "game/dino_defs.vh"

module rtl_frame_dump_tb;
localparam FRAME_PIXELS = 640 * 480;

reg clk = 1'b0;
reg resetn = 1'b0;
reg btn_left = 1'b0;
reg btn_right = 1'b0;
reg btn_start = 1'b0;
reg btn_skill = 1'b0;
reg out_axis_tready = 1'b1;
wire out_axis_tvalid;
wire [23:0] out_axis_tdata;
wire [0:0] out_axis_tuser;

integer fd;
integer count;
integer guard;
reg [1023:0] output_path;

always #5 clk = ~clk;

game_core dut (
	.clk(clk),
	.resetn(resetn),
	.btn_left(btn_left),
	.btn_right(btn_right),
	.btn_start(btn_start),
	.btn_skill(btn_skill),
	.out_axis_tvalid(out_axis_tvalid),
	.out_axis_tready(out_axis_tready),
	.out_axis_tdata(out_axis_tdata),
	.out_axis_tuser(out_axis_tuser)
);

task reset_scene;
	input [2:0] requested_state;
	input [1:0] requested_skin;
	begin
		@(negedge clk);
		resetn = 1'b0;
		repeat (4) @(posedge clk);
		@(negedge clk);
		resetn = 1'b1;
		dut.u_dino_game_ctrl.game_state = requested_state;
		dut.u_dino_game_ctrl.timer = 8'd60;
		dut.u_dino_game_ctrl.score = 10'd18;
		dut.u_dino_game_ctrl.high_score = 10'd42;
		dut.u_dino_game_ctrl.player_x = 10'd288;
		dut.u_dino_menu.selected_skin = requested_skin;
	end
endtask

task write_pixel;
	begin
		// The design's AXIS convention is BGR888; PPM stores RGB bytes.
		$fwrite(fd, "%c%c%c", out_axis_tdata[7:0],
			out_axis_tdata[15:8], out_axis_tdata[23:16]);
	end
endtask

task capture_frame;
	input [1023:0] path;
	begin
		fd = $fopen(path, "wb");
		if (fd == 0)
			$fatal(1, "FAIL: cannot open frame output %0s", path);
		$fwrite(fd, "P6\n640 480\n255\n");

		guard = 0;
		while (!(out_axis_tvalid && out_axis_tready && out_axis_tuser[0])) begin
			@(posedge clk);
			#1;
			if ($isunknown(out_axis_tvalid))
				$fatal(1, "FAIL: X/Z video valid before %0s", path);
			if (out_axis_tvalid && $isunknown({out_axis_tuser, out_axis_tdata}))
				$fatal(1, "FAIL: X/Z valid payload before %0s", path);
			guard = guard + 1;
			if (guard > 64)
				$fatal(1, "FAIL: no SOF for %0s", path);
		end
		if ($isunknown({out_axis_tuser, out_axis_tdata}))
			$fatal(1, "FAIL: X/Z at first pixel of %0s", path);
		write_pixel();
		count = 1;

		while (count < FRAME_PIXELS) begin
			@(posedge clk);
			#1;
			if (out_axis_tvalid && out_axis_tready) begin
				if (out_axis_tuser[0])
					$fatal(1, "FAIL: early SOF at pixel %0d in %0s", count, path);
				if ($isunknown({out_axis_tuser, out_axis_tdata}))
					$fatal(1, "FAIL: X/Z at pixel %0d in %0s", count, path);
				write_pixel();
				count = count + 1;
			end
		end

		// Prove that the captured 307,200 pixels end exactly at a frame boundary.
		guard = 0;
		do begin
			@(posedge clk);
			#1;
			guard = guard + 1;
			if ($isunknown(out_axis_tvalid))
				$fatal(1, "FAIL: X/Z video valid after %0s", path);
			if (guard > 64)
				$fatal(1, "FAIL: stream stalled after %0s", path);
		end while (!(out_axis_tvalid && out_axis_tready));
		if ($isunknown({out_axis_tuser, out_axis_tdata}))
			$fatal(1, "FAIL: X/Z next-frame payload after %0s", path);
		if (!out_axis_tuser[0])
			$fatal(1, "FAIL: missing SOF after %0d pixels in %0s",
				FRAME_PIXELS, path);

		$fclose(fd);
		$display("WROTE: %0s (%0d pixels)", path, count);
	end
endtask

initial begin
	if (!$value$plusargs("OUT_TITLE=%s", output_path))
		output_path = "build/rtl-frames/title.ppm";
	reset_scene(`DINO_STATE_TITLE, 2'd0);
	capture_frame(output_path);

	if (!$value$plusargs("OUT_SKIN=%s", output_path))
		output_path = "build/rtl-frames/skin.ppm";
	reset_scene(`DINO_STATE_SKIN, 2'd2);
	capture_frame(output_path);

	if (!$value$plusargs("OUT_PLAY=%s", output_path))
		output_path = "build/rtl-frames/play.ppm";
	reset_scene(`DINO_STATE_PLAY, 2'd1);
	capture_frame(output_path);

	if (!$value$plusargs("OUT_PAUSE=%s", output_path))
		output_path = "build/rtl-frames/pause.ppm";
	reset_scene(`DINO_STATE_PAUSE, 2'd1);
	capture_frame(output_path);

	if (!$value$plusargs("OUT_GAME_OVER=%s", output_path))
		output_path = "build/rtl-frames/game-over.ppm";
	reset_scene(`DINO_STATE_OVER, 2'd1);
	capture_frame(output_path);

	$display("PASS: rtl_frame_dump_tb");
	$finish;
end

initial begin
	#200000000;
	$fatal(1, "FAIL: rtl_frame_dump_tb timeout");
end
endmodule

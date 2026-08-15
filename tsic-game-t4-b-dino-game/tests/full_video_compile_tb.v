`timescale 1ns / 1ps

module full_video_compile_tb;
localparam FRAME_PIXELS = 64 * 48;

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

integer accepted;
integer frame_count;
integer guard;
reg [23:0] held_data;
reg held_user;

always #5 clk = ~clk;

game_core #(
	.SVO_MODE("64x48T"),
	.SVO_FRAMERATE(2)
) dut (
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

	task sample_cycle;
	begin
		@(posedge clk);
		#1;
		if ($isunknown(out_axis_tvalid))
			$fatal(1, "FAIL: video valid contains X/Z");
		if (out_axis_tvalid && $isunknown({out_axis_tuser, out_axis_tdata}))
			$fatal(1, "FAIL: valid video payload contains X/Z");
	end
endtask

initial begin
	repeat (4) @(posedge clk);
	@(negedge clk);
	resetn = 1'b1;

	// Find the first complete output frame.
	guard = 0;
	while (!(out_axis_tvalid && out_axis_tready && out_axis_tuser[0])) begin
		sample_cycle();
		guard = guard + 1;
		if (guard > 32)
			$fatal(1, "FAIL: video stream never produced SOF");
	end

	accepted = 1;
	frame_count = 1;
	while (accepted < FRAME_PIXELS) begin
		sample_cycle();
		if (out_axis_tvalid && out_axis_tready) begin
			if (out_axis_tuser[0])
				$fatal(1, "FAIL: early SOF after %0d pixels", accepted);
			accepted = accepted + 1;
		end
	end

	// The next accepted pixel must be exactly the next frame's SOF.
	do begin
		sample_cycle();
	end while (!(out_axis_tvalid && out_axis_tready));
	if (!out_axis_tuser[0])
		$fatal(1, "FAIL: missing SOF after %0d pixels", FRAME_PIXELS);
	frame_count = frame_count + 1;

	// AXIS data/user must remain stable while downstream applies backpressure.
	@(negedge clk);
	out_axis_tready = 1'b0;
	@(posedge clk);
	#1;
	if (!out_axis_tvalid)
		$fatal(1, "FAIL: valid dropped at start of backpressure");
	held_data = out_axis_tdata;
	held_user = out_axis_tuser[0];
	repeat (4) begin
		@(posedge clk);
		#1;
		if (!out_axis_tvalid || out_axis_tdata !== held_data ||
			out_axis_tuser[0] !== held_user)
			$fatal(1, "FAIL: AXIS payload changed while stalled");
	end
	@(negedge clk);
	out_axis_tready = 1'b1;

	// Observe continued progress after releasing the stall.
	accepted = 0;
	guard = 0;
	while (accepted < 32) begin
		sample_cycle();
		if (out_axis_tvalid && out_axis_tready)
			accepted = accepted + 1;
		guard = guard + 1;
		if (guard > 64)
			$fatal(1, "FAIL: video stream did not resume after backpressure");
	end

	$display("PASS: full_video_compile_tb (%0d-pixel frame, %0d SOFs)",
		FRAME_PIXELS, frame_count);
	$finish;
end

initial begin
	#2000000;
	$fatal(1, "FAIL: full_video_compile_tb timeout");
end
endmodule

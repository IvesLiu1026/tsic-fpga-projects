`timescale 1ns / 1ps

module theme_preview_tb;
reg clk = 0;
reg resetn = 0;
wire out_axis_tvalid;
wire [23:0] out_axis_tdata;
wire [0:0] out_axis_tuser;

integer out_fd;
integer pixel_count;
integer target_state;
integer target_sector;
integer target_event;
integer armed;
integer capturing;
reg [1023:0] output_path;

always #20 clk = ~clk;

game_core dut (
	.clk(clk),
	.resetn(resetn),
	.btn_left(1'b0),
	.btn_right(1'b0),
	.btn_jump(1'b0),
	.btn_fire(1'b0),
	.btn_start(1'b0),
	.btn_skill(1'b0),
	.out_axis_tvalid(out_axis_tvalid),
	.out_axis_tready(1'b1),
	.out_axis_tdata(out_axis_tdata),
	.out_axis_tuser(out_axis_tuser)
);

initial begin
	target_state = 0;
	target_sector = 1;
	target_event = 0;
	output_path = "/tmp/tsic-theme.ppm";
	if (!$value$plusargs("STATE=%d", target_state))
		target_state = 0;
	if (!$value$plusargs("SECTOR=%d", target_sector))
		target_sector = 1;
	if (!$value$plusargs("EVENT=%d", target_event))
		target_event = 0;
	if (!$value$plusargs("OUT=%s", output_path))
		output_path = "/tmp/tsic-theme.ppm";

	armed = 0;
	capturing = 0;
	pixel_count = 0;
	out_fd = $fopen(output_path, "wb");
	if (!out_fd)
		$fatal(1, "cannot open preview output");
	$fwrite(out_fd, "P6\n640 480\n255\n");

	repeat (4) @(negedge clk);
	resetn = 1;
	@(negedge clk);
	dut.u_game_ctrl.state = target_state[2:0];
	dut.u_game_ctrl.sector = target_sector[2:0];
	dut.u_game_ctrl.reward_cursor = 0;
	if (target_event != 0) begin
		dut.u_game_ctrl.style_event = 0;
		dut.u_game_ctrl.style_timer = 30;
		dut.u_game_ctrl.feedback_kind = target_event >= 3 ? target_event - 2 : 0;
		dut.u_game_ctrl.feedback_negative = target_event == 2;
		dut.u_game_ctrl.feedback_bcd = target_event == 1 ? 8'h05 :
			target_event == 2 ? 8'h03 : target_event == 3 ? 8'h03 : 8'h01;
	end
	armed = 1;
end

always @(posedge clk) begin
	if (armed && out_axis_tvalid) begin
		if (!capturing && out_axis_tuser[0]) begin
			capturing = 1;
			pixel_count = 0;
		end

		if (capturing) begin
			$fwrite(out_fd, "%c%c%c",
				out_axis_tdata[7:0], out_axis_tdata[15:8], out_axis_tdata[23:16]);
			pixel_count = pixel_count + 1;
			if (pixel_count == 640 * 480) begin
				$fclose(out_fd);
				$display("Wrote %0s", output_path);
				$finish;
			end
		end
	end
end

initial begin
	#50000000;
	$fatal(1, "preview capture timed out");
end

endmodule

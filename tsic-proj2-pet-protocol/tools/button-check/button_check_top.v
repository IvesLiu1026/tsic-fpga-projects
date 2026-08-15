`timescale 1ns / 1ps

module top (
	input clk,
	input resetn,
	input btn_1,
	input btn_2,
	input btn_3,
	input btn_4,
	input btn_5,

	output tmds_clk_n,
	output tmds_clk_p,
	output [2:0] tmds_d_n,
	output [2:0] tmds_d_p
);

wire clk_p;
wire clk_p5;
wire pll_lock;
wire sys_resetn;
wire serdes_resetn;

wire btn_1_syn, btn_2_syn, btn_3_syn, btn_4_syn, btn_5_syn;
wire btn_1_deb, btn_2_deb, btn_3_deb, btn_4_deb, btn_5_deb;
wire [4:0] button_live;
reg [4:0] button_seen;

wire video_tvalid;
wire video_tready;
wire [23:0] video_tdata;
wire [0:0] video_tuser;

Gowin_CLKDIV u_clkdiv (
	.clkout(clk_p),
	.hclkin(clk_p5),
	.resetn(pll_lock)
);

Gowin_PLLVR u_pll (
	.clkout(clk_p5),
	.lock(pll_lock),
	.clkin(clk)
);

reset_sync u_reset_sync (
	.clk(clk_p),
	.ext_reset(resetn & pll_lock),
	.resetn(sys_resetn)
);

reset_sync u_serdes_reset_sync (
	.clk(clk_p5),
	.ext_reset(resetn & pll_lock),
	.resetn(serdes_resetn)
);

ff_sync u_btn_1_sync (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_1), .out(btn_1_syn)
);
ff_sync u_btn_2_sync (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_2), .out(btn_2_syn)
);
ff_sync u_btn_3_sync (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_3), .out(btn_3_syn)
);
ff_sync u_btn_4_sync (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_4), .out(btn_4_syn)
);
ff_sync u_btn_5_sync (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_5), .out(btn_5_syn)
);

debounce u_btn_1_debounce (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_1_syn), .out(btn_1_deb)
);
debounce u_btn_2_debounce (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_2_syn), .out(btn_2_deb)
);
debounce u_btn_3_debounce (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_3_syn), .out(btn_3_deb)
);
debounce u_btn_4_debounce (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_4_syn), .out(btn_4_deb)
);
debounce u_btn_5_debounce (
	.clk(clk_p), .resetn(sys_resetn), .in(btn_5_syn), .out(btn_5_deb)
);

assign button_live = {btn_5_deb, btn_4_deb, btn_3_deb, btn_2_deb, btn_1_deb};

always @(posedge clk_p) begin
	if (!sys_resetn)
		button_seen <= 0;
	else
		button_seen <= button_seen | button_live;
end

button_check_video u_button_check_video (
	.clk(clk_p),
	.resetn(sys_resetn),
	.button_live(button_live),
	.button_seen(button_seen),
	.out_axis_tvalid(video_tvalid),
	.out_axis_tready(video_tready),
	.out_axis_tdata(video_tdata),
	.out_axis_tuser(video_tuser)
);

svo_hdmi #(
	.SVO_MODE("640x480V")
) u_svo_hdmi (
	.resetn(sys_resetn),
	.resetn_5x(serdes_resetn),
	.clk_pixel(clk_p),
	.clk_5x_pixel(clk_p5),
	.locked(pll_lock),
	.in_axis_tvalid(video_tvalid),
	.in_axis_tready(video_tready),
	.in_axis_tdata(video_tdata),
	.in_axis_tuser(video_tuser),
	.tmds_clk_n(tmds_clk_n),
	.tmds_clk_p(tmds_clk_p),
	.tmds_d_n(tmds_d_n),
	.tmds_d_p(tmds_d_p)
);

endmodule

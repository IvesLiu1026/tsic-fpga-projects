module top (
	input clk,
	input resetn,
	input btn_left,
	input btn_right,
	input btn_jump,
	input btn_fire,
	input btn_start,
	input btn_skill,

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

// Raw pins are active-low. One shared sampler debounces all six controls.
wire btn_left_syn;
wire btn_right_syn;
wire btn_jump_syn;
wire btn_fire_syn;
wire btn_start_syn;
wire btn_skill_syn;
wire [5:0] buttons_pressed;

wire game_tvalid;
wire game_tready;
wire [23:0] game_tdata;
wire [0:0] game_tuser;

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

ff_sync u_btn_left_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_left),
	.out(btn_left_syn)
);

ff_sync u_btn_right_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_right),
	.out(btn_right_syn)
);

ff_sync u_btn_jump_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_jump),
	.out(btn_jump_syn)
);

ff_sync u_btn_fire_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_fire),
	.out(btn_fire_syn)
);

ff_sync u_btn_start_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_start),
	.out(btn_start_syn)
);

ff_sync u_btn_skill_syn (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in(btn_skill),
	.out(btn_skill_syn)
);

debounce_bank #(
	.WIDTH(6)
) u_button_debounce (
	.clk(clk_p),
	.resetn(sys_resetn),
	.in_n({btn_start_syn, btn_skill_syn, btn_fire_syn,
		btn_jump_syn, btn_right_syn, btn_left_syn}),
	.pressed(buttons_pressed)
);

game_core #(
	.SVO_MODE("640x480V")
) u_game_core (
	.clk(clk_p),
	.resetn(sys_resetn),

	.btn_left(buttons_pressed[0]),
	.btn_right(buttons_pressed[1]),
	.btn_jump(buttons_pressed[2]),
	.btn_fire(buttons_pressed[3]),
	.btn_skill(buttons_pressed[4]),
	.btn_start(buttons_pressed[5]),

	.out_axis_tvalid(game_tvalid),
	.out_axis_tready(game_tready),
	.out_axis_tdata(game_tdata),
	.out_axis_tuser(game_tuser)
);

svo_hdmi #(
	.SVO_MODE("640x480V")
) u_svo_hdmi (
	.resetn(sys_resetn),
	.resetn_5x(serdes_resetn),

	.clk_pixel(clk_p),
	.clk_5x_pixel(clk_p5),
	.locked(pll_lock),

	.in_axis_tvalid(game_tvalid),
	.in_axis_tready(game_tready),
	.in_axis_tdata(game_tdata),
	.in_axis_tuser(game_tuser),

	.tmds_clk_n(tmds_clk_n),
	.tmds_clk_p(tmds_clk_p),
	.tmds_d_n(tmds_d_n),
	.tmds_d_p(tmds_d_p)
);

endmodule

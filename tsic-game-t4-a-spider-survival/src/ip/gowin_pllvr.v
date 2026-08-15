`timescale 1ns/1ps

module Gowin_PLLVR (clkout, lock, clkin);
    output clkout;
    output lock;
    input clkin;

    wire unused_p;
    wire unused_d;
    wire unused_d3;
    wire vcc = 1'b1;
    wire gnd = 1'b0;

    PLLVR pllvr_inst (
        .CLKOUT(clkout),
        .LOCK(lock),
        .CLKOUTP(unused_p),
        .CLKOUTD(unused_d),
        .CLKOUTD3(unused_d3),
        .RESET(gnd),
        .RESET_P(gnd),
        .CLKIN(clkin),
        .CLKFB(gnd),
        .FBDSEL(6'b0),
        .IDSEL(6'b0),
        .ODSEL(6'b0),
        .PSDA(4'b0),
        .DUTYDA(4'b0),
        .FDLY(4'b0),
        .VREN(vcc)
    );
    defparam pllvr_inst.FCLKIN = "27";
    defparam pllvr_inst.DYN_IDIV_SEL = "false";
    defparam pllvr_inst.IDIV_SEL = 2;
    defparam pllvr_inst.DYN_FBDIV_SEL = "false";
    defparam pllvr_inst.FBDIV_SEL = 13;
    defparam pllvr_inst.DYN_ODIV_SEL = "false";
    defparam pllvr_inst.ODIV_SEL = 8;
    defparam pllvr_inst.PSDA_SEL = "0000";
    defparam pllvr_inst.DYN_DA_EN = "true";
    defparam pllvr_inst.DUTYDA_SEL = "1000";
    defparam pllvr_inst.CLKOUT_FT_DIR = 1'b1;
    defparam pllvr_inst.CLKOUTP_FT_DIR = 1'b1;
    defparam pllvr_inst.CLKOUT_DLY_STEP = 0;
    defparam pllvr_inst.CLKOUTP_DLY_STEP = 0;
    defparam pllvr_inst.CLKFB_SEL = "internal";
    defparam pllvr_inst.CLKOUT_BYPASS = "false";
    defparam pllvr_inst.CLKOUTP_BYPASS = "false";
    defparam pllvr_inst.CLKOUTD_BYPASS = "false";
    defparam pllvr_inst.DYN_SDIV_SEL = 2;
    defparam pllvr_inst.CLKOUTD_SRC = "CLKOUT";
    defparam pllvr_inst.CLKOUTD3_SRC = "CLKOUT";
    defparam pllvr_inst.DEVICE = "GW1NSR-4C";
endmodule

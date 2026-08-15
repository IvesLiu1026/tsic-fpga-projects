`timescale 1ns/1ps

module Gowin_CLKDIV (clkout, hclkin, resetn);
    output clkout;
    input hclkin;
    input resetn;
    wire gnd = 1'b0;

    CLKDIV clkdiv_inst (
        .CLKOUT(clkout),
        .HCLKIN(hclkin),
        .RESETN(resetn),
        .CALIB(gnd)
    );
    defparam clkdiv_inst.DIV_MODE = "5";
    defparam clkdiv_inst.GSREN = "false";
endmodule

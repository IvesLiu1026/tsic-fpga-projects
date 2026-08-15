`ifndef COINFALL_DEFS_VH
`define COINFALL_DEFS_VH

`define CF_STATE_TITLE 2'd0
`define CF_STATE_PLAY  2'd1
`define CF_STATE_OVER  2'd2

`define CF_DROP_COIN            3'b000
`define CF_DROP_GOLD            3'b001
`define CF_DROP_FLIGHT          3'b010
`define CF_DROP_ENERGY          3'b011
`define CF_DROP_REVERSE         3'b100
`define CF_DROP_SLOW            3'b101
`define CF_DROP_REPULSE         3'b110
`define CF_DROP_STORM           3'b111

`define CF_OBS_CRATE   2'd0
`define CF_OBS_SIGN    2'd1
`define CF_OBS_SPIKES  2'd2
`define CF_OBS_TOWER   2'd3

`define CF_PENALTY_REVERSE 2'd0
`define CF_PENALTY_SLOW    2'd1
`define CF_PENALTY_REPULSE 2'd2
`define CF_PENALTY_STORM   2'd3

`define CF_GROUND_Y        8'd198
`define CF_PLAYER_GROUND   8'd166
`define CF_PLAYER_X_MIN    9'd32
`define CF_PLAYER_X_MAX    9'd112
`define CF_FLIGHT_X_MIN    9'd16
`define CF_FLIGHT_X_MAX    9'd272
`define CF_PLAYER_W        9'd32
`define CF_PLAYER_H        8'd32
`define CF_DROP_SIZE       9'd8
`define CF_DROP_SLOTS      8

`endif

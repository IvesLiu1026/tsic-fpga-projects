`ifndef PET_RUN_DEFS_VH
`define PET_RUN_DEFS_VH

`define PR_STATE_TITLE 2'd0
`define PR_STATE_PLAY  2'd1
`define PR_STATE_PAUSE 2'd2
`define PR_STATE_OVER  2'd3

`define PR_HAZ_NONE   3'd0
`define PR_HAZ_CRATE  3'd1
`define PR_HAZ_WALL   3'd2
`define PR_HAZ_SIGN   3'd3
`define PR_HAZ_SPIKES 3'd4
`define PR_HAZ_PIT    3'd5

`define PR_POWER_MAGNET 2'd0
`define PR_POWER_SHIELD 2'd1
`define PR_POWER_DOUBLE 2'd2

`define PR_PROFILE_LINE 4'd0
`define PR_PROFILE_L7   4'd1
`define PR_PROFILE_L6   4'd2
`define PR_PROFILE_L5   4'd3
`define PR_PROFILE_H8   4'd4
`define PR_PROFILE_H9   4'd5
`define PR_PROFILE_G8   4'd6
`define PR_PROFILE_H7   4'd7
`define PR_PROFILE_G7   4'd8
`define PR_PROFILE_LOW4 4'd9

`define PR_GROUND_Y       8'd198
`define PR_PLAYER_X       9'd48
`define PR_PLAYER_GROUND  8'd166
`define PR_PLAYER_CENTER  9'd64

`endif

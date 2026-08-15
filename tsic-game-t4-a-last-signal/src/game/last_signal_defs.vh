`ifndef LAST_SIGNAL_DEFS_VH
`define LAST_SIGNAL_DEFS_VH

`define LS_ROWS 6

`define LS_STATE_TITLE  2'd0
`define LS_STATE_PLAY   2'd1
`define LS_STATE_PAUSE  2'd2
`define LS_STATE_RESULT 2'd3

`define LS_KIND_BLOCK   2'd0
`define LS_KIND_JUMP    2'd1
`define LS_KIND_SWITCH  2'd2
`define LS_KIND_RELAY   2'd3

`define LS_PROMPT_NONE   2'd0
`define LS_PROMPT_JUMP   2'd1
`define LS_PROMPT_SWITCH 2'd2
`define LS_PROMPT_LINK   2'd3

`define LS_HORIZON 8'd70
`define LS_HIT_DEPTH 8'd230

// A switch row is announced well before collision. ACTION consumes the
// registered prompt from the preceding frame, so the upper bound deliberately
// leaves many frames of reaction time at the production depth step.
`define LS_SWITCH_MIN_DEPTH 8'd112
`define LS_SWITCH_MAX_DEPTH 8'd190

`endif

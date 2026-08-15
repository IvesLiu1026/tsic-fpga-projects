`ifndef TETRIS_DEFS_VH
`define TETRIS_DEFS_VH

// Tetromino IDs.  The values are intentionally compact because the renderer
// uses them directly as palette indices (normally with one added for empty).
`define TET_I 3'd0
`define TET_J 3'd1
`define TET_L 3'd2
`define TET_O 3'd3
`define TET_S 3'd4
`define TET_T 3'd5
`define TET_Z 3'd6

// Public game states.  LOCK_SCAN, HARD_DROP and SPAWN are short internal
// pipeline stages but are exposed so a renderer/testbench can stay honest.
`define TET_STATE_ATTRACT   3'd0
`define TET_STATE_PLAY      3'd1
`define TET_STATE_LOCK_SCAN 3'd2
`define TET_STATE_CLEAR     3'd3
`define TET_STATE_PAUSE     3'd4
`define TET_STATE_GAMEOVER  3'd5
`define TET_STATE_HARD_DROP 3'd6
`define TET_STATE_SPAWN     3'd7

`define TET_BOARD_W 10
`define TET_BOARD_H 20

`endif

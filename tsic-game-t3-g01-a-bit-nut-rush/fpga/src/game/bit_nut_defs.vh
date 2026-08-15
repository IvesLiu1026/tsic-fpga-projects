`ifndef BIT_NUT_DEFS_VH
`define BIT_NUT_DEFS_VH

// Keep these IDs aligned with sim/model.js.  The numeric contract is shared
// by the Browser mirror, RTL state machine, renderer and deterministic tests.
`define BN_STATE_TITLE 2'd0
`define BN_STATE_PLAY  2'd1
`define BN_STATE_PAUSE 2'd2
`define BN_STATE_OVER  2'd3

`define BN_ITEM_COIN   4'd0
`define BN_ITEM_GOLD   4'd1
`define BN_ITEM_SHIELD 4'd2
`define BN_ITEM_FLIGHT 4'd3
`define BN_ITEM_MAGNET 4'd4
`define BN_ITEM_HEAL   4'd5
`define BN_ITEM_CLONE  4'd6
`define BN_ITEM_GHOST  4'd7
`define BN_ITEM_DOUBLE 4'd8
`define BN_ITEM_PLUS   4'd9
`define BN_ITEM_MINUS  4'd10
`define BN_ITEM_MIRROR 4'd11
`define BN_ITEM_INVERT 4'd12

// One scrolling course feature is shared by physics and the procedural
// renderer.  Platforms alternate with narrow/wide gaps to create a readable
// Mario-like route without a framebuffer or tile-map RAM.
`define BN_TERRAIN_PLATFORM_LOW  2'd0
`define BN_TERRAIN_PLATFORM_HIGH 2'd1
`define BN_TERRAIN_GAP_NARROW    2'd2
`define BN_TERRAIN_GAP_WIDE      2'd3

`define BN_PLAYER_W 9'd20
`define BN_PLAYER_H 8'd24
`define BN_GROUND_Y 8'd184
`define BN_CEILING_Y 8'd32

`endif

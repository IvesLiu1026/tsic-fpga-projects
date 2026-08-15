`define PLAY_X0 10'd0
`define PLAY_X1 10'd640
`define PLAY_Y0 10'd16
`define PLAY_Y1 10'd416

`define PLAYER_W 10'd32
`define PLAYER_H 10'd32
`define PLAYER_START_X 10'd304
`define PLAYER_START_Y 10'd360

`define ENEMY_W 10'd32
`define ENEMY_H 10'd32
`define PICKUP_W 10'd24
`define PICKUP_H 10'd24
`define PLAYER_SHOT_W 10'd4
`define PLAYER_SHOT_H 10'd12
`define ENEMY_SHOT_W 10'd6
`define ENEMY_SHOT_H 10'd10

// Compatibility aliases for the original teaching modules that remain in the
// project as uninstantiated references.
`define GAME_X0 `PLAY_X0
`define UI_TOP `PLAY_Y1
`define OBJ_W `ENEMY_W
`define OBJ_H `ENEMY_H
`define PLAYER_Y `PLAYER_START_Y

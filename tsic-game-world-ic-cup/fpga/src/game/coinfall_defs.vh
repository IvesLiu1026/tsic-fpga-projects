`ifndef COINFALL_DEFS_VH
`define COINFALL_DEFS_VH

// World IC Cup game states.
`define CF_STATE_SELECT 3'd0
`define CF_STATE_PLAY   3'd1
`define CF_STATE_QUIZ   3'd2
`define CF_STATE_KICK   3'd3
`define CF_STATE_EFFECT 3'd4
`define CF_STATE_OVER   3'd5

// Falling object kinds.  The bus is deliberately four bits wide: there are
// nine visible kinds and RED_CARD must not alias any normal pickup.
`define CF_DROP_PLUS1     4'd0
`define CF_DROP_PLUS3     4'd1
`define CF_DROP_PLUS5     4'd2
`define CF_DROP_MINUS3    4'd3
`define CF_DROP_MINUS5    4'd4
`define CF_DROP_TIME      4'd5
`define CF_DROP_LETTER    4'd6
`define CF_DROP_SPONGE    4'd7
`define CF_DROP_RED_CARD  4'd8
`define CF_DROP_CHARGE    4'd9

// Automatic charge-driven roulette.  These coexist with the five
// selected-player ACTION skills below the state module's public interface.
`define CF_SKILL_MAGNET       4'd0
`define CF_SKILL_DOUBLE_SCORE 4'd1
`define CF_SKILL_SPEED_BOOST  4'd2
`define CF_SKILL_GUARD        4'd3
`define CF_SKILL_SHIELD       4'd4
`define CF_SKILL_STAR_RAIN    4'd5
`define CF_SKILL_GAMBLER      4'd6
`define CF_SKILL_PORTAL       4'd7
`define CF_SKILL_SLOW_FALL    4'd8
`define CF_SKILL_TRAMPOLINE   4'd9
`define CF_SKILL_LIGHTNING    4'd10
`define CF_SKILL_COUNT        4'd11
`define CF_SKILL_CHARGE_MAX   3'd5

// A ten-catch milestone rolls one active score bonus.  Bad pickups or a
// final positive miss break both the streak and its bonus.
`define CF_COMBO_MILESTONE 4'd10
`define CF_BONUS_NONE       2'd0
`define CF_BONUS_10         2'd1
`define CF_BONUS_20         2'd2
`define CF_BONUS_50         2'd3

// Penalty-kick effects.
`define CF_EFFECT_THROW_IN     3'd0
`define CF_EFFECT_VAR_SLOW     3'd1
`define CF_EFFECT_GOAL_FRAME   3'd2
`define CF_EFFECT_VAR_REVERSAL 3'd3
`define CF_EFFECT_FLOOD        3'd4
`define CF_EFFECT_RED_CARD     3'd5

`define CF_DROP_SLOTS       8
`define CF_DROP_SIZE        9'd8
`define CF_PLAYER_W         9'd24
`define CF_PLAYER_H         8'd32
`define CF_PLAYER_Y         8'd166
`define CF_PLAYER_X_MIN     9'd8
`define CF_PLAYER_X_MAX     9'd288
`define CF_WATER_HIT_LEVEL  7'd42

// Legacy names are kept as harmless aliases so older frame-dump helpers can
// still include this header while the renderer is migrated.
`define CF_STATE_TITLE  `CF_STATE_SELECT
`define CF_DROP_COIN    `CF_DROP_PLUS1
`define CF_DROP_GOLD    `CF_DROP_PLUS3
`define CF_DROP_FLIGHT  `CF_DROP_PLUS5
`define CF_DROP_ENERGY  `CF_DROP_TIME
`define CF_DROP_REVERSE `CF_DROP_MINUS3
`define CF_DROP_SLOW    `CF_DROP_MINUS5
`define CF_DROP_REPULSE `CF_DROP_LETTER
`define CF_DROP_STORM   `CF_DROP_RED_CARD

`endif

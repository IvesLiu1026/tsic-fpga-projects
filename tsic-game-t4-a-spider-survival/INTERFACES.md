# Shared RTL interface contract

This contract keeps the parallel implementation pieces compatible. Coordinates are
logical 320x240 pixels. State changes only on `frame_tick`.

```verilog
module spider_survival_state #(
    parameter integer FPS = 60,
    parameter integer RUN_SECONDS = 60,
    parameter integer SPIDER_SECONDS = 12,
    parameter integer MAX_OBJ = 4
) (
    input  wire clk, resetn, frame_tick,
    input  wire btn_left, btn_action, btn_right,
    output wire [1:0] game_state,       // 0 title, 1 play, 2 result
    output wire       mode_spider,
    output wire [8:0] player_x,
    output wire [7:0] player_y,
    output wire [15:0] score,
    output wire [6:0] time_left,
    output wire [2:0] health,
    output wire       shield_on,
    output wire [3:0] hormone,         // 0..7; reward occurs at 8th web
    output wire [5:0] combo,
    output wire [7:0] obstacle_count,
    output wire [1:0] aim_step,         // 0..3 => 30,40,50,60 degrees
    output wire [5:0] web_charge,       // 0..31
    output wire       web_attached,
    output wire [8:0] anchor_x,
    output wire [7:0] anchor_y,
    output wire [6:0] spider_time,
    output wire [MAX_OBJ-1:0] obj_valid_bus,
    output wire [MAX_OBJ*3-1:0] obj_kind_bus,
    output wire [MAX_OBJ*9-1:0] obj_x_bus,
    output wire [MAX_OBJ*8-1:0] obj_y_bus,
    output wire hit_pulse, pickup_pulse, mode_pulse
);
```

Object kinds: 0 web, 1 emblem, 2 car, 3 shuriken, 4 billboard, 5 rooftop hazard.
Objects use top-left coordinates. Character bounds are 24x32; every object uses the
same fixed 24x24 atlas footprint in both state collision and renderer lookup.

```verilog
module spider_renderer #(parameter integer MAX_OBJ = 4) (
    input wire clk, resetn,
    input wire [9:0] pixel_x, pixel_y,
    input wire active, hsync_n_in, vsync_n_in,
    // all state outputs above, excluding pulses as needed
    output wire [23:0] rgb,
    output wire de, hsync_n, vsync_n
);
```

`spider_survival_video_core` instantiates timing, state, and renderer; it exposes RGB,
DE/sync and state/debug outputs needed by the SDL shell. `top` adds production clocks,
button synchronization/debounce, and TMDS only.

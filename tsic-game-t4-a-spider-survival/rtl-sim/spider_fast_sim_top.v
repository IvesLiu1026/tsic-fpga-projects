`timescale 1ns/1ps

// Fast interactive shell: production state + production renderer, but only
// one representative pixel from each 2x2 output block and no VGA blanking.
// This is the hand-feel target; exact timing/debounce live in full-spec.
module spider_fast_sim_top #(
    parameter integer MAX_OBJ = 4
) (
    input  wire        clk,
    input  wire        resetn,
    input  wire        btn_left_pressed,
    input  wire        btn_action_pressed,
    input  wire        btn_right_pressed,
    output wire [23:0] out_rgb,
    output wire        out_valid,
    output reg  [8:0]  out_x,
    output reg  [7:0]  out_y,
    output wire        frame_tick_out,
    output wire [1:0]  debug_game_state,
    output wire        debug_mode_spider,
    output wire [8:0]  debug_player_x,
    output wire [7:0]  debug_player_y,
    output wire [15:0] debug_score,
    output wire [2:0]  debug_health,
    output wire [5:0]  debug_web_charge,
    output wire        debug_web_attached
);
    reg [8:0] logical_x;
    reg [7:0] logical_y;
    reg frame_tick;
    reg [8:0] x_pipe;
    reg [7:0] y_pipe;
    reg [8:0] x_pipe_2;
    reg [7:0] y_pipe_2;
    reg [2:0] valid_pipe;

    always @(posedge clk) begin
        if (!resetn) begin
            logical_x <= 0;
            logical_y <= 0;
            frame_tick <= 0;
            x_pipe <= 0;
            y_pipe <= 0;
            x_pipe_2 <= 0;
            y_pipe_2 <= 0;
            out_x <= 0;
            out_y <= 0;
            valid_pipe <= 0;
        end else begin
            // Match production's pre-wrap registered enable: state commits on
            // the 319->0 wrap, before the first pixel of the next frame.
            frame_tick <= (logical_x == 318) && (logical_y == 239);
            if (logical_x == 319) begin
                logical_x <= 0;
                if (logical_y == 239) logical_y <= 0;
                else logical_y <= logical_y + 1'b1;
            end else begin
                logical_x <= logical_x + 1'b1;
            end
            x_pipe <= logical_x;
            y_pipe <= logical_y;
            x_pipe_2 <= x_pipe;
            y_pipe_2 <= y_pipe;
            out_x <= x_pipe_2;
            out_y <= y_pipe_2;
            valid_pipe <= {valid_pipe[1:0],1'b1};
        end
    end

    wire [1:0] game_state;
    wire mode_spider;
    wire [8:0] player_x;
    wire [7:0] player_y;
    wire [15:0] score;
    wire [6:0] time_left;
    wire [2:0] health;
    wire shield_on;
    wire [3:0] hormone;
    wire [5:0] combo;
    wire [7:0] obstacle_count;
    wire [1:0] aim_step;
    wire [5:0] web_charge;
    wire web_attached;
    wire [8:0] anchor_x;
    wire [7:0] anchor_y;
    wire [6:0] spider_time;
    wire [MAX_OBJ-1:0] obj_valid_bus;
    wire [MAX_OBJ*3-1:0] obj_kind_bus;
    wire [MAX_OBJ*9-1:0] obj_x_bus;
    wire [MAX_OBJ*8-1:0] obj_y_bus;
    wire hit_pulse, pickup_pulse, mode_pulse;

    spider_survival_state #(.MAX_OBJ(MAX_OBJ)) u_state (
        .clk(clk),.resetn(resetn),.frame_tick(frame_tick),
        .btn_left(btn_left_pressed),.btn_action(btn_action_pressed),
        .btn_right(btn_right_pressed),.game_state(game_state),
        .mode_spider(mode_spider),.player_x(player_x),.player_y(player_y),
        .score(score),.time_left(time_left),.health(health),
        .shield_on(shield_on),.hormone(hormone),.combo(combo),
        .obstacle_count(obstacle_count),.aim_step(aim_step),
        .web_charge(web_charge),.web_attached(web_attached),
        .anchor_x(anchor_x),.anchor_y(anchor_y),.spider_time(spider_time),
        .obj_valid_bus(obj_valid_bus),.obj_kind_bus(obj_kind_bus),
        .obj_x_bus(obj_x_bus),.obj_y_bus(obj_y_bus),
        .hit_pulse(hit_pulse),.pickup_pulse(pickup_pulse),.mode_pulse(mode_pulse)
    );

    wire renderer_de;
    wire renderer_hsync_n, renderer_vsync_n;
    spider_renderer #(.MAX_OBJ(MAX_OBJ)) u_renderer (
        .clk(clk),.resetn(resetn),
        .pixel_x({logical_x,1'b0}),.pixel_y({1'b0,logical_y,1'b0}),
        .active(1'b1),.hsync_n_in(1'b1),.vsync_n_in(1'b1),
        .game_state(game_state),.mode_spider(mode_spider),
        .player_x(player_x),.player_y(player_y),.score(score),
        .time_left(time_left),.health(health),.shield_on(shield_on),
        .hormone(hormone),.combo(combo),.obstacle_count(obstacle_count),
        .aim_step(aim_step),.web_charge(web_charge),.web_attached(web_attached),
        .anchor_x(anchor_x),.anchor_y(anchor_y),.spider_time(spider_time),
        .obj_valid_bus(obj_valid_bus),.obj_kind_bus(obj_kind_bus),
        .obj_x_bus(obj_x_bus),.obj_y_bus(obj_y_bus),
        .hit_pulse(hit_pulse),.pickup_pulse(pickup_pulse),.mode_pulse(mode_pulse),
        .rgb(out_rgb),.de(renderer_de),.hsync_n(renderer_hsync_n),
        .vsync_n(renderer_vsync_n)
    );

    assign out_valid = valid_pipe[2] && renderer_de;
    assign frame_tick_out = frame_tick;
    assign debug_game_state = game_state;
    assign debug_mode_spider = mode_spider;
    assign debug_player_x = player_x;
    assign debug_player_y = player_y;
    assign debug_score = score;
    assign debug_health = health;
    assign debug_web_charge = web_charge;
    assign debug_web_attached = web_attached;
endmodule

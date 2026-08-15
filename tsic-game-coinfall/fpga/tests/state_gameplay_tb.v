`timescale 1ns/1ps
`include "game/coinfall_defs.vh"

module state_gameplay_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg btn_left = 0;
    reg btn_right = 0;
    reg btn_jump = 0;
    reg btn_slide = 0;
    reg btn_magnet = 0;

    wire [1:0] state;
    wire [8:0] player_x;
    wire [11:0] player_y_q4;
    wire signed [8:0] player_vy_q4;
    wire [1:0] jump_count;
    wire [5:0] slide_timer;
    wire [8:0] flight_timer;
    wire [7:0] penalty_timer;
    wire [1:0] penalty_kind;
    wire [6:0] energy;
    wire [6:0] magnet_meter;
    wire [19:0] high_score;
    wire [`CF_DROP_SLOTS-1:0] drop_valid;
    integer index;
    reg [8:0] old_x;
    reg [7:0] old_y;
    reg [6:0] old_energy;
    reg [6:0] old_magnet;
    reg [15:0] expected_seed;
    reg [15:0] first_seed;
    integer expected_x;

    always #5 clk = ~clk;

`ifdef TSIC_WAVE
    initial begin
        $dumpfile("build/debug/state_gameplay.vcd");
        $dumpvars(0, state_gameplay_tb);
    end
`endif

    coinfall_state dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_left(btn_left),
        .btn_right(btn_right),
        .btn_jump(btn_jump),
        .btn_slide(btn_slide),
        .btn_magnet(btn_magnet),
        .state(state),
        .player_x(player_x),
        .player_y_q4(player_y_q4),
        .player_vy_q4(player_vy_q4),
        .jump_count(jump_count),
        .slide_timer(slide_timer),
        .flight_timer(flight_timer),
        .penalty_timer(penalty_timer),
        .penalty_kind(penalty_kind),
        .energy(energy),
        .magnet_meter(magnet_meter),
        .high_score(high_score),
        .drop_valid(drop_valid)
    );

    task next_frame;
        begin
            @(negedge clk);
            frame_tick = 1;
            @(negedge clk);
            frame_tick = 0;
            repeat (12) @(posedge clk);
        end
    endtask

    task tap_jump;
        begin
            @(negedge clk);
            btn_jump = 1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            btn_jump = 0;
        end
    endtask

    task spawn_normal;
        input [15:0] seed;
        input [15:0] at_travel;
        begin
            @(negedge clk);
            dut.flight_timer = 0;
            dut.penalty_timer = 0;
            dut.obstacle_active = 0;
            dut.obstacle_gap = 6'd63;
            dut.rain_gap = 0;
            dut.drop_valid = 0;
            dut.lfsr = seed;
            dut.frame_id = 16'd1;
            dut.travel = at_travel;
            next_frame();
            if (!drop_valid[0])
                $fatal(1, "forced normal spawn produced no drop");
            if (dut.drop_y[0] < 8'd24 || dut.drop_y[0] > 8'd39)
                $fatal(1, "normal spawn y out of range: %0d",
                       dut.drop_y[0]);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        resetn = 1;
        repeat (2) @(posedge clk);

        if (state !== `CF_STATE_TITLE) begin
            $fatal(1, "reset state=%0d", state);
        end

        repeat (5) next_frame();
        expected_seed = {8'hB6, 8'hD5 ^ dut.frame_id[7:0]};
        tap_jump();
        next_frame();
        if (state !== `CF_STATE_PLAY) begin
            $fatal(1, "action did not start run");
        end
        if (dut.lfsr !== expected_seed)
            $fatal(1, "run seed=%h expected=%h", dut.lfsr,
                   expected_seed);
        first_seed = dut.lfsr;

        old_x = player_x;
        btn_right = 1;
        repeat (4) next_frame();
        btn_right = 0;
        if (player_x <= old_x) begin
            $fatal(1, "right movement x=%0d old=%0d", player_x, old_x);
        end

        tap_jump();
        next_frame();
        if (player_y_q4 >= 12'd2656 || jump_count != 1) begin
            $fatal(1, "first jump y=%0d jumps=%0d",
                   player_y_q4, jump_count);
        end

        tap_jump();
        next_frame();
        if (jump_count != 2) begin
            $fatal(1, "double jump count=%0d", jump_count);
        end

        repeat (45) next_frame();
        if (player_y_q4 !== 12'd2656) begin
            $fatal(1, "player did not land y=%0d", player_y_q4);
        end

        btn_slide = 1;
        next_frame();
        if (slide_timer == 0) begin
            $fatal(1, "held slide did not start");
        end
        repeat (35) next_frame();
        if (slide_timer == 0) begin
            $fatal(1, "held slide ended without release");
        end
        btn_slide = 0;
        next_frame();
        if (slide_timer != 0) begin
            $fatal(1, "slide stayed active after release");
        end

        old_magnet = magnet_meter;
        btn_magnet = 1;
        repeat (3) next_frame();
        btn_magnet = 0;
        if (magnet_meter >= old_magnet) begin
            $fatal(1, "magnet did not drain old=%0d new=%0d",
                   old_magnet, magnet_meter);
        end

        repeat (28) next_frame();
        if (drop_valid == 0) begin
            $fatal(1, "rain scheduler produced no live drops");
        end

        @(negedge clk);
        dut.penalty_timer = 0;
        dut.obstacle_active = 0;
        dut.obstacle_gap = 6'd63;
        dut.rain_gap = 6'd63;
        dut.drop_valid = 0;
        dut.energy = 7'd63;
        dut.frame_id = 16'd64;
        next_frame();
        if (energy != 7'd63)
            $fatal(1, "energy drained before 128-frame cadence: %0d",
                   energy);

        @(negedge clk);
        dut.energy = 7'd63;
        dut.frame_id = 16'd127;
        next_frame();
        if (energy != 7'd62)
            $fatal(1, "128-frame energy drain failed: %0d", energy);

        @(negedge clk);
        dut.player_x = 9'd80;
        dut.penalty_timer = 8'd12;
        dut.penalty_kind = `CF_PENALTY_REVERSE;
        old_x = 9'd80;
        btn_right = 1;
        next_frame();
        btn_right = 0;
        if (player_x >= old_x)
            $fatal(1, "reverse penalty did not swap right input");

        @(negedge clk);
        dut.player_y_q4 = 12'd2656;
        dut.player_vy_q4 = 0;
        dut.jump_count = 0;
        dut.penalty_timer = 8'd12;
        dut.penalty_kind = `CF_PENALTY_SLOW;
        tap_jump();
        next_frame();
        if (player_vy_q4 <= -9'sd70)
            $fatal(1, "slow jump impulse remained too fast: %0d",
                   player_vy_q4);

        @(negedge clk);
        dut.player_y_q4 = 12'd2656;
        dut.player_vy_q4 = 0;
        dut.jump_count = 0;
        dut.penalty_timer = 8'd12;
        dut.penalty_kind = `CF_PENALTY_REPULSE;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = 9'd40;
        dut.drop_y[0] = 8'd110;
        dut.drop_type[0] = `CF_DROP_COIN;
        old_x = 9'd40;
        btn_magnet = 1;
        next_frame();
        btn_magnet = 0;
        if (dut.drop_x[0] >= old_x)
            $fatal(1, "repulse magnet did not push drop away");

        @(negedge clk);
        dut.penalty_timer = 8'd12;
        dut.penalty_kind = `CF_PENALTY_STORM;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = 9'd200;
        dut.drop_y[0] = 8'd70;
        dut.drop_type[0] = `CF_DROP_COIN;
        old_y = 8'd70;
        next_frame();
        if (dut.drop_y[0] < old_y + 3)
            $fatal(1, "storm did not accelerate rain");

        for (index = 0; index < 4; index = index + 1) begin
            @(negedge clk);
            dut.penalty_timer = 0;
            dut.obstacle_active = 0;
            dut.drop_valid = 8'h01;
            dut.drop_x[0] = player_x + 9'd10;
            dut.drop_y[0] = 8'd172;
            dut.drop_type[0] = {1'b1, index[1:0]};
            next_frame();
            if (penalty_timer == 0 ||
                penalty_kind != index[1:0])
                $fatal(1,
                       "visible penalty pickup kind=%0d expected=%0d",
                       penalty_kind, index);
        end

        @(negedge clk);
        dut.penalty_timer = 0;
        dut.obstacle_active = 0;
        dut.energy = 7'd30;
        dut.coin_total = 0;
        dut.frame_id = 16'd1;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = player_x + 9'd10;
        dut.drop_y[0] = 8'd172;
        dut.drop_type[0] = `CF_DROP_ENERGY;
        next_frame();
        if (energy != 7'd50)
            $fatal(1, "energy pack did not refill by 20: %0d", energy);
        if (dut.coin_total != 0)
            $fatal(1, "energy pack incorrectly counted as a coin");

        @(negedge clk);
        dut.penalty_timer = 0;
        dut.drop_valid = 8'h01;
        dut.drop_x[0] = player_x + 9'd10;
        dut.drop_y[0] = 8'd172;
        dut.drop_type[0] = `CF_DROP_FLIGHT;
        dut.obstacle_active = 1;
        dut.obstacle_x = 9'd319;
        dut.energy = 7'd20;
        dut.frame_id = 16'd1;
        old_energy = 7'd20;
        next_frame();
        if (flight_timer == 0)
            $fatal(1, "flight pickup did not start bonus stage");
        if (dut.obstacle_active)
            $fatal(1, "flight did not clear ground obstacle");
        if (energy != old_energy + 7'd14)
            $fatal(1, "flight pickup refill=%0d expected=34", energy);

        for (index = 0; index < `CF_DROP_SLOTS;
             index = index + 1) begin
            @(negedge clk);
            dut.rain_gap = 0;
            dut.drop_valid = 0;
            next_frame();
            case (index)
                0:expected_x = 56;
                1:expected_x = 96;
                2:expected_x = 136;
                3:expected_x = 176;
                4:expected_x = 216;
                5:expected_x = 176;
                6:expected_x = 136;
                default:expected_x = 96;
            endcase
            if (!drop_valid[0] ||
                dut.drop_x[0] != expected_x)
                $fatal(1,
                       "flight wave step=%0d x=%0d expected=%0d",
                       index, dut.drop_x[0], expected_x);
            if (dut.drop_type[0] != `CF_DROP_COIN &&
                dut.drop_type[0] != `CF_DROP_GOLD)
                $fatal(1, "flight spawned non-positive type");
        end

        @(negedge clk);
        dut.flight_timer = 9'd2;
        dut.player_x = 9'd168;
        dut.player_y_q4 = 12'd2624;
        repeat (2) next_frame();
        if (flight_timer != 0 || player_y_q4 != 12'd2656)
            $fatal(1, "flight did not return to ground");
        if (player_x > 9'd112)
            $fatal(1, "landing did not return to ground lane");

        spawn_normal(16'h0001, 16'd200);
        if (dut.drop_type[0] != `CF_DROP_FLIGHT)
            $fatal(1, "reward-only pool did not spawn flight");
        spawn_normal(16'h0080, 16'd200);
        if (dut.drop_type[0] != `CF_DROP_ENERGY)
            $fatal(1, "reward-only pool did not spawn energy");
        spawn_normal(16'h0A00, 16'd600);
        if (dut.drop_type[0] != `CF_DROP_GOLD)
            $fatal(1, "full pool did not spawn gold");
        spawn_normal(16'h0C00, 16'd600);
        if (dut.drop_type[0] != `CF_DROP_FLIGHT)
            $fatal(1, "full pool did not spawn flight");
        spawn_normal(16'h0D00, 16'd600);
        if (dut.drop_type[0] != `CF_DROP_ENERGY)
            $fatal(1, "full pool did not spawn energy");
        spawn_normal(16'h0E00, 16'd600);
        if (dut.drop_type[0] != `CF_DROP_REVERSE)
            $fatal(1, "full pool did not spawn reverse penalty");
        spawn_normal(16'h0E60, 16'd600);
        if (dut.drop_type[0] != `CF_DROP_STORM)
            $fatal(1, "mixed penalty selector did not spawn storm");

        @(negedge clk);
        dut.energy = 7'd63;
        dut.frame_id = 16'd1;
        dut.inv_timer = 0;
        dut.obstacle_active = 1;
        dut.obstacle_hit = 0;
        dut.obstacle_x = player_x + 9'd8;
        dut.obstacle_type = `CF_OBS_TOWER;
        old_energy = 7'd63;
        next_frame();
        if (energy != 7'd49)
            $fatal(1, "tower collision damage=%0d expected=49", energy);

        btn_left = 1;
        btn_right = 1;
        repeat (46) next_frame();
        if (state !== `CF_STATE_TITLE) begin
            $fatal(1, "L+R hold did not return home state=%0d", state);
        end
        if (high_score == 0)
            $fatal(1, "completed run was not recorded in leaderboard");

        btn_left = 0;
        btn_right = 0;
        repeat (5) next_frame();
        expected_seed = {8'hB6, 8'hD5 ^ dut.frame_id[7:0]};
        tap_jump();
        next_frame();
        if (dut.lfsr !== expected_seed || dut.lfsr === first_seed)
            $fatal(1, "title timing did not vary run seed: %h -> %h",
                   first_seed, dut.lfsr);

        $display("PASS: skills, long energy, mixed rain, rewards, penalties, tower, and home");
        $finish;
    end
endmodule

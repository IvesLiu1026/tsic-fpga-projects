`timescale 1ns/1ps

module skill_roulette_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg frame_tick = 1'b0;
    reg restart = 1'b0;
    reg force_start = 1'b0;
    reg [2:0] skill_charge = 3'd0;

    wire roulette_on;
    wire [3:0] roulette_candidate;
    wire [3:0] active_skill;
    wire [7:0] skill_timer;
    wire skill_on;
    wire skill_start;

    integer i;
    reg [5:0] frozen_spin_count;
    reg [1:0] frozen_step_count;

    always #5 clk = ~clk;

    coinfall_skill_roulette dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .restart(restart),
        .force_start(force_start),
        .skill_charge(skill_charge),
        .roulette_on(roulette_on),
        .roulette_candidate(roulette_candidate),
        .active_skill(active_skill),
        .skill_timer(skill_timer),
        .skill_on(skill_on),
        .skill_start(skill_start)
    );

    task frame;
        begin
            @(negedge clk);
            frame_tick = 1'b1;
            @(negedge clk);
            frame_tick = 1'b0;
            #1;
        end
    endtask

    task check_duration;
        input [3:0] skill_id;
        input [7:0] expected;
        begin
            if (dut.duration_for(skill_id) !== expected)
                $fatal(1, "skill %0d duration %0d, expected %0d",
                       skill_id, dut.duration_for(skill_id), expected);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        resetn = 1'b1;

        // The complete centralized duration table, including instant Flash.
        check_duration(4'd0,  8'd15);
        check_duration(4'd1,  8'd8);
        check_duration(4'd2,  8'd12);
        check_duration(4'd3,  8'd12);
        check_duration(4'd4,  8'd6);
        check_duration(4'd5,  8'd6);
        check_duration(4'd6,  8'd10);
        check_duration(4'd7,  8'd10);
        check_duration(4'd8,  8'd8);
        check_duration(4'd9,  8'd10);
        check_duration(4'd10, 8'd0);

        // Every in-range nibble maps directly to one ID; 11..15 are rejected.
        for (i = 0; i < 16; i = i + 1) begin
            force dut.rng = i;
            #1;
            if (dut.random_skill !== i[3:0])
                $fatal(1, "random ID %0d was folded or changed", i);
            if (dut.random_skill_valid !== (i < 11))
                $fatal(1, "random ID %0d validity is biased", i);
            release dut.rng;
        end

        // Four charges do nothing; five starts exactly one automatic spin.
        skill_charge = 3'd4;
        repeat (3) @(posedge clk);
        #1;
        if (roulette_on)
            $fatal(1, "roulette started below full charge");

        @(negedge clk);
        skill_charge = 3'd5;
        @(posedge clk);
        #1;
        if (!roulette_on || dut.spin_count !== 6'd47 ||
            dut.step_count !== 2'd3)
            $fatal(1, "full charge did not load the 48/4 cadence");

        // No supplied tick means a complete freeze even as clocks continue.
        frozen_spin_count = dut.spin_count;
        frozen_step_count = dut.step_count;
        repeat (6) @(posedge clk);
        #1;
        if (dut.spin_count !== frozen_spin_count ||
            dut.step_count !== frozen_step_count ||
            roulette_candidate !== 0)
            $fatal(1, "roulette advanced without frame_tick");

        // Candidate changes on the fourth frame, not before it.
        repeat (3) begin
            frame();
            if (roulette_candidate !== 0)
                $fatal(1, "candidate advanced before four frames");
        end
        frame();
        if (roulette_candidate !== 1)
            $fatal(1, "candidate did not advance on frame four");

        // A 48-frame spin remains active through frame 47.  Force a valid
        // result on frame 48 so cadence is independent of rejection testing.
        repeat (43) frame();
        if (!roulette_on || dut.spin_count !== 0)
            $fatal(1, "roulette did not remain active through frame 47");
        force dut.rng = 32'h0000_0000;
        frame();
        if (roulette_on || !skill_start || active_skill !== 0 ||
            skill_timer !== 15 || !skill_on)
            $fatal(1, "frame 48 did not activate Magnet for 15 seconds");
        release dut.rng;

        // skill_start is a pulse, and the timed skill freezes without a frame.
        @(posedge clk);
        #1;
        if (skill_start)
            $fatal(1, "skill_start lasted more than one clock");
        repeat (8) @(posedge clk);
        #1;
        if (skill_timer !== 15)
            $fatal(1, "skill timer advanced without frame_tick");

        // A new skill always receives a complete 60-frame first second,
        // regardless of the match clock's previous phase.
        repeat (59) frame();
        if (skill_timer !== 15 || dut.duration_frame_count !== 6'd59)
            $fatal(1, "skill lost time before its first full second");
        frame();
        if (skill_timer !== 14)
            $fatal(1, "skill timer did not decrement on frame 60");
        repeat (840) frame();
        if (skill_on || skill_timer !== 0)
            $fatal(1, "timed skill did not expire cleanly");

        // Charge was intentionally left full: armed blocks an instant repeat.
        repeat (4) @(posedge clk);
        #1;
        if (roulette_on)
            $fatal(1, "full charge retriggered without first dropping");

        // Dropping charge rearms the next full-charge spin.
        @(negedge clk);
        skill_charge = 3'd0;
        @(posedge clk);
        @(negedge clk);
        skill_charge = 3'd5;
        @(posedge clk);
        #1;
        if (!roulette_on)
            $fatal(1, "roulette did not rearm after charge dropped");

        // Restart clears a spin and all active/result state.
        frame();
        @(negedge clk);
        skill_charge = 3'd0;
        restart = 1'b1;
        @(posedge clk);
        #1;
        if (roulette_on || skill_on || skill_start || skill_timer != 0 ||
            active_skill != 0 || roulette_candidate != 0 ||
            dut.rng !== 32'hA5C3_1F27)
            $fatal(1, "restart did not cleanly reset roulette state");
        @(negedge clk);
        restart = 1'b0;

        // A forced reward starts at zero charge.  At the selection point every
        // out-of-range nibble must be rejected, extending the spin by one frame
        // per rejected sample, before valid ID 10 completes as an instant skill.
        force_start = 1'b1;
        @(posedge clk);
        #1;
        force_start = 1'b0;
        if (!roulette_on)
            $fatal(1, "force_start did not begin a zero-charge roulette");
        repeat (47) frame();
        if (dut.spin_count !== 0)
            $fatal(1, "forced roulette cadence was not 48 frames");
        for (i = 11; i < 16; i = i + 1) begin
            force dut.rng = i;
            frame();
            if (!roulette_on || skill_start)
                $fatal(1, "invalid random ID %0d was accepted", i);
            release dut.rng;
        end
        force dut.rng = 32'h0000_000A;
        frame();
        if (roulette_on || !skill_start || active_skill !== 10 ||
            skill_timer !== 0 || skill_on)
            $fatal(1, "valid instant Lightning result did not complete");
        release dut.rng;

        @(posedge clk);
        #1;
        if (skill_start)
            $fatal(1, "instant skill_start was not a one-clock pulse");

        $display("PASS: eleven-skill automatic roulette lifecycle");
        $finish;
    end
endmodule

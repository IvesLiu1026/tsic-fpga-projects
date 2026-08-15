`timescale 1ns/1ps

module input_mapper_tb;
    reg clk = 0, resetn = 0, frame_tick = 0, config_mode = 0;
    reg left_held = 0, right_held = 0, drop_held = 0;
    reg rotate_held = 0, hold_held = 0;
    wire move_left, move_right, soft_drop, rotate_cw, hard_drop;
    wire hold_action, pause_toggle, start_restart;
    wire [1:0] das_setting, arr_setting, sdf_setting;
    integer left_pulses = 0;

    input_mapper dut (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .config_mode(config_mode),
        .left_held(left_held), .right_held(right_held),
        .drop_held(drop_held), .rotate_held(rotate_held), .hold_held(hold_held),
        .move_left(move_left), .move_right(move_right),
        .soft_drop(soft_drop), .rotate_cw(rotate_cw),
        .hard_drop(hard_drop), .hold_action(hold_action), .pause_toggle(pause_toggle),
        .start_restart(start_restart), .das_setting(das_setting),
        .arr_setting(arr_setting), .sdf_setting(sdf_setting)
    );

    always #5 clk = ~clk;
    always @(posedge clk) if (move_left) left_pulses = left_pulses + 1;

    task frame;
        begin
            @(negedge clk); frame_tick = 1;
            @(negedge clk); frame_tick = 0;
        end
    endtask

    integer i;
    initial begin
        repeat (3) @(negedge clk); resetn = 1;

        // BTN3: immediate LEFT with adjustable DAS/ARR repeat.
        left_held = 1;
        for (i = 0; i < 20; i = i + 1) frame();
        if (left_pulses < 3) $fatal(1, "BTN3 DAS/ARR did not repeat");
        left_held = 0; frame();

        // BTN2: immediate, one-shot hard drop and restart pulse.
        drop_held = 1; frame();
        if (!hard_drop || !start_restart)
            $fatal(1, "BTN2 did not emit dedicated hard drop");
        frame();
        if (hard_drop || start_restart)
            $fatal(1, "BTN2 hard drop repeated while held");
        drop_held = 0; frame();

        // BTN3+BTN5: soft drop, never horizontal movement.
        left_held = 1; right_held = 1; frame();
        if (!soft_drop || move_left || move_right)
            $fatal(1, "BTN3+BTN5 did not produce clean soft drop");
        frame();
        if (!soft_drop) $fatal(1, "default SDF did not repeat every frame");
        left_held = 0; right_held = 0; frame();

        // BTN1: dedicated Hold after the two-frame pause-chord grace window.
        hold_held = 1; frame();
        if (hold_action) $fatal(1, "BTN1 hold ignored chord grace window");
        frame();
        if (hold_action) $fatal(1, "BTN1 hold grace window was too short");
        frame();
        if (!hold_action) $fatal(1, "BTN1 dedicated hold did not pulse");
        frame();
        if (hold_action) $fatal(1, "BTN1 hold repeated while held");
        hold_held = 0; frame();

        // BTN1+BTN4: long pause, with no leaked HOLD or ROTATE action.
        hold_held = 1; rotate_held = 1;
        for (i = 0; i < 30; i = i + 1) begin
            frame();
            if (hold_action || rotate_cw)
                $fatal(1, "pause chord leaked a gameplay action");
        end
        if (!pause_toggle) $fatal(1, "BTN1+BTN4 pause hold did not fire");
        frame();
        if (pause_toggle) $fatal(1, "pause hold fired twice");
        hold_held = 0; rotate_held = 0; frame();

        // Handling chords are ATTRACT-only. BTN1 first uses the grace window;
        // adding BTN3 changes DAS without leaking LEFT/HOLD.
        config_mode = 1;
        hold_held = 1; frame();
        left_held = 1; frame();
        if (das_setting != 3 || move_left || hold_action)
            $fatal(1, "ATTRACT handling chord did not update DAS cleanly");
        frame();
        if (das_setting != 3) $fatal(1, "handling chord repeated while held");
        hold_held = 0; left_held = 0; frame();

        // BTN1+BTN4 cycles SDF in ATTRACT rather than starting/rotating.
        hold_held = 1; frame();
        rotate_held = 1; frame();
        if (sdf_setting != 0 || rotate_cw || hold_action)
            $fatal(1, "ATTRACT SDF chord leaked or did not wrap");

        $display("PASS: canonical five-button mapper, chords and repeat");
        $finish;
    end
endmodule

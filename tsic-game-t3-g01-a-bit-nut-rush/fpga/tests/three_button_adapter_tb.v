`timescale 1ns/1ps

module three_button_adapter_tb;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg frame_tick = 1'b0;
    reg btn1 = 1'b0;
    reg btn2 = 1'b0;
    reg btn3 = 1'b0;
    wire left;
    wire right;
    wire jump;
    wire bank;
    wire menu;
    wire chord_active;
    wire [5:0] chord_frames;

    always #1 clk = ~clk;

    bit_nut_three_button_adapter dut (
        .clk(clk),
        .resetn(resetn),
        .frame_tick(frame_tick),
        .btn_1_pressed(btn1),
        .btn_2_pressed(btn2),
        .btn_3_pressed(btn3),
        .left(left),
        .right(right),
        .jump(jump),
        .bank(bank),
        .menu(menu),
        .chord_active_out(chord_active),
        .chord_frames_out(chord_frames)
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

    initial begin
        repeat (3) @(negedge clk);
        resetn = 1'b1;

        btn1 = 1'b1;
        #1;
        if (!left || right || bank || menu)
            $fatal(1, "BTN1 was not a clean LEFT");
        btn1 = 1'b0;
        btn2 = 1'b1;
        btn3 = 1'b1;
        #1;
        if (!right || !jump || left)
            $fatal(1, "BTN2/BTN3 mapping failed");
        btn2 = 1'b0;
        btn3 = 1'b0;

        // Two frames is intentionally rejected to absorb accidental overlap.
        btn1 = 1'b1;
        btn2 = 1'b1;
        repeat (2) frame();
        if (!chord_active || chord_frames != 2 || left || right)
            $fatal(1, "short chord tracking failed");
        btn1 = 1'b0;
        btn2 = 1'b0;
        #1;
        if (bank || menu)
            $fatal(1, "two-frame overlap emitted an event");
        frame();

        // Three-frame chord emits BANK on release.
        btn1 = 1'b1;
        btn2 = 1'b1;
        repeat (3) frame();
        btn2 = 1'b0;
        #1;
        if (!bank || left || right)
            $fatal(1, "short chord did not bank or leaked direction");
        frame();
        if (bank || !chord_active)
            $fatal(1, "bank was not a one-frame event");
        btn1 = 1'b0;
        frame();
        if (chord_active || chord_frames != 0)
            $fatal(1, "full release did not re-arm");

        // At 44 accumulated frames MENU is presented for sampling by the 45th
        // frame edge.  It fires only once even if the chord stays held.
        btn1 = 1'b1;
        btn2 = 1'b1;
        repeat (44) frame();
        if (!menu || chord_frames != 44)
            $fatal(1, "long-press menu threshold is not 45 frames");
        frame();
        if (menu)
            $fatal(1, "long-press menu repeated");
        repeat (8) frame();
        if (menu)
            $fatal(1, "held long chord retriggered");
        btn1 = 1'b0;
        btn2 = 1'b0;
        #1;
        if (bank)
            $fatal(1, "long chord also emitted bank");
        frame();

        // BTN3 never participates in the chord state.
        btn3 = 1'b1;
        #1;
        if (!jump || bank || menu)
            $fatal(1, "BTN3 action path failed after re-arm");

        $display("PASS: T3-A three-button short/long chord adapter");
        $finish;
    end
endmodule

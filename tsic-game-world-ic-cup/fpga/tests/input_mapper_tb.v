`timescale 1ns/1ps

module input_mapper_tb;
    reg clk = 0;
    reg resetn = 0;
    reg frame_tick = 0;
    reg [4:0] buttons = 0;
    wire left5, right5, action5, kick5, menu5;
    wire left3, right3, action3, kick3, menu3;
    integer menu_pulses;

    always #1 clk = ~clk;

    coinfall_input_mapper five_button (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .btn_1_pressed(buttons[0]), .btn_2_pressed(buttons[1]),
        .btn_3_pressed(buttons[2]), .btn_4_pressed(buttons[3]),
        .btn_5_pressed(buttons[4]),
        .left(left5), .right(right5), .action(action5),
        .kick(kick5), .menu(menu5)
    );

    coinfall_input_mapper #(
        .THREE_BUTTON_MODE(1'b1),
        .LONG_PRESS_FRAMES(6'd4)
    ) three_button (
        .clk(clk), .resetn(resetn), .frame_tick(frame_tick),
        .btn_1_pressed(buttons[0]), .btn_2_pressed(buttons[1]),
        .btn_3_pressed(buttons[2]), .btn_4_pressed(buttons[3]),
        .btn_5_pressed(buttons[4]),
        .left(left3), .right(right3), .action(action3),
        .kick(kick3), .menu(menu3)
    );

    task expect_five;
        input [4:0] value;
        begin
            buttons = value;
            #1;
            if ({menu5,kick5,action5,right5,left5} !== value)
                $fatal(1, "five-button map %b -> %b", value,
                       {menu5,kick5,action5,right5,left5});
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        resetn = 1;

        expect_five(5'b00000);
        expect_five(5'b00001);
        expect_five(5'b00010);
        expect_five(5'b00100);
        expect_five(5'b01000);
        expect_five(5'b10000);
        expect_five(5'b11111);

        buttons = 5'b00100;
        #1;
        if (!left3 || right3)
            $fatal(1, "pin 13 must be three-button LEFT");
        buttons = 5'b01000;
        #1;
        if (!right3 || left3)
            $fatal(1, "pin 17 must be three-button RIGHT");

        // Short pin-18 press emits ACTION and KICK together on release.
        buttons = 5'b10000;
        repeat (2) @(negedge clk);
        buttons = 0;
        @(negedge clk);
        if (!action3 || !kick3 || menu3)
            $fatal(1, "short confirm must emit ACTION+KICK only");
        @(negedge clk);
        if (action3 || kick3 || menu3)
            $fatal(1, "short confirm pulse must last one clock");

        // Long pin-18 hold emits MENU once and release emits no short press.
        menu_pulses = 0;
        buttons = 5'b10000;
        repeat (7) begin
            @(negedge clk);
            frame_tick = 1;
            @(negedge clk);
            if (menu3) menu_pulses = menu_pulses + 1;
            frame_tick = 0;
        end
        if (menu_pulses != 1)
            $fatal(1, "long confirm produced %0d MENU pulses", menu_pulses);
        buttons = 0;
        @(negedge clk);
        if (action3 || kick3 || menu3)
            $fatal(1, "long-press release must suppress ACTION/KICK");

        buttons = 5'b00011;
        #1;
        if (left3 || right3 || action3 || kick3 || menu3)
            $fatal(1, "pins 19/16 must be ignored in three-button mode");

        $display("PASS: five-button and right-side three-button mappings");
        $finish;
    end
endmodule

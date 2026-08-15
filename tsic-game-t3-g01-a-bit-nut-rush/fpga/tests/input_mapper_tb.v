`timescale 1ns/1ps

module input_mapper_tb;
    reg [4:0] buttons = 5'd0;
    wire left;
    wire right;
    wire jump;
    wire bank;
    wire menu;
    integer i;

    bit_nut_input_mapper dut (
        .btn_1_pressed(buttons[0]),
        .btn_2_pressed(buttons[1]),
        .btn_3_pressed(buttons[2]),
        .btn_4_pressed(buttons[3]),
        .btn_5_pressed(buttons[4]),
        .left(left),
        .right(right),
        .jump(jump),
        .bank(bank),
        .menu(menu)
    );

    initial begin
        for (i = 0; i < 32; i = i + 1) begin
            buttons = i[4:0];
            #1;
            if ({menu, bank, jump, right, left} !== buttons)
                $fatal(1, "button map %b -> %b", buttons,
                       {menu, bank, jump, right, left});
        end
        $display("PASS: T3-A five-button logical mapping");
        $finish;
    end
endmodule

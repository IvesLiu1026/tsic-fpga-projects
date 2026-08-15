`timescale 1ns/1ps

module input_mapper_tb;
    reg [4:0] buttons;
    wire left, right, jump, slide, magnet;

    coinfall_input_mapper dut (
        .btn_1_pressed(buttons[0]),
        .btn_2_pressed(buttons[1]),
        .btn_3_pressed(buttons[2]),
        .btn_4_pressed(buttons[3]),
        .btn_5_pressed(buttons[4]),
        .left(left),
        .right(right),
        .jump(jump),
        .slide(slide),
        .magnet(magnet)
    );

    task expect;
        input [4:0] value;
        begin
            buttons = value;
            #1;
            if ({magnet,slide,jump,right,left} !== value) begin
                $fatal(1, "input map %b -> %b", value,
                       {magnet,slide,jump,right,left});
            end
        end
    endtask

    initial begin
        expect(5'b00000);
        expect(5'b00001);
        expect(5'b00010);
        expect(5'b00100);
        expect(5'b01000);
        expect(5'b10000);
        expect(5'b11111);
        $display("PASS: canonical five-button mapping");
        $finish;
    end
endmodule

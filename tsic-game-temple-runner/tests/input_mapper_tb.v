`timescale 1ns/1ps

module input_mapper_tb;
    reg btn_1_pressed, btn_2_pressed, btn_3_pressed, btn_4_pressed, btn_5_pressed;
    wire left, right, jump, slide, phase;
    runner_input_mapper dut(.*);
    integer i;

    initial begin
        {btn_5_pressed,btn_4_pressed,btn_3_pressed,btn_2_pressed,btn_1_pressed}=5'b00000;
        for (i=0;i<5;i=i+1) begin
            {btn_5_pressed,btn_4_pressed,btn_3_pressed,btn_2_pressed,btn_1_pressed}=5'b00001<<i;
            #1;
            if ({phase,slide,jump,right,left} !== (5'b00001<<i))
                $fatal(1,"five-button semantic mapping failed at BTN%0d",i+1);
        end
        $display("PASS: BTN1..BTN5 map to left/right/jump/slide/phase");
        $finish;
    end
endmodule

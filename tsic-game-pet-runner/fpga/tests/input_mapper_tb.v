`timescale 1ns/1ps

module input_mapper_tb;
    reg btn_1_pressed=0,btn_2_pressed=0,btn_3_pressed=0,btn_4_pressed=0,btn_5_pressed=0;
    wire jump,slide,pause;
    pet_run_input_mapper dut(.*);

    initial begin
        #1;
        btn_1_pressed=1; #1; if(!jump||slide||pause) $fatal(1,"BTN1 must jump");
        btn_1_pressed=0; btn_2_pressed=1; #1; if(jump||!slide||pause) $fatal(1,"BTN2 must slide");
        btn_2_pressed=0; btn_3_pressed=1; #1; if(!jump||slide||pause) $fatal(1,"BTN3 must jump");
        btn_3_pressed=0; btn_4_pressed=1; #1; if(jump||!slide||pause) $fatal(1,"BTN4 must slide");
        btn_4_pressed=0; btn_5_pressed=1; #1; if(jump||slide||!pause) $fatal(1,"BTN5 must pause");
        $display("PASS: mirrored jump/slide controls and BTN5 pause");
        $finish;
    end
endmodule

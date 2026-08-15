`timescale 1ns/1ps

module pattern_rom_tb;
    reg [3:0] pattern_id;
    wire [8:0] core_width;
    wire [2:0] route_valid,hazard_valid;
    wire [26:0] route_base_bus,hazard_x_bus;
    wire [14:0] route_count_bus;
    wire [11:0] route_profile_bus;
    wire [4:0] jelly_count;
    wire [8:0] hazard_type_bus;
    wire [20:0] hazard_width_bus;
    integer i,total;
    reg [8:0] expected_width [0:9];
    reg [4:0] expected_jelly [0:9];

    pet_run_pattern dut(.*);

    initial begin
        expected_width[0]=128; expected_width[1]=152; expected_width[2]=160;
        expected_width[3]=208; expected_width[4]=224; expected_width[5]=256;
        expected_width[6]=240; expected_width[7]=272; expected_width[8]=344;
        expected_width[9]=336;
        expected_jelly[0]=7; expected_jelly[1]=7; expected_jelly[2]=6;
        expected_jelly[3]=8; expected_jelly[4]=10; expected_jelly[5]=11;
        expected_jelly[6]=8; expected_jelly[7]=9; expected_jelly[8]=16;
        expected_jelly[9]=18;
        for(i=0;i<10;i=i+1) begin
            pattern_id=i; #1;
            total=route_count_bus[4:0]+route_count_bus[9:5]+route_count_bus[14:10];
            if(core_width!==expected_width[i]) $fatal(1,"pattern %0d width %0d",i,core_width);
            if(jelly_count!==expected_jelly[i]||total!==expected_jelly[i])
                $fatal(1,"pattern %0d jelly count mismatch",i);
            if(jelly_count>18) $fatal(1,"pattern %0d exceeds route capacity",i);
        end
        pattern_id=2; #1;
        if(!hazard_valid[0]||hazard_type_bus[2:0]!==3'd3)
            $fatal(1,"DUCK LINE must contain a sign");
        pattern_id=6; #1;
        if(hazard_type_bus[2:0]!==3'd5||hazard_width_bus[6:0]!==7'd96)
            $fatal(1,"MOON GAP pit descriptor mismatch");
        $display("PASS: ten technical patterns keep distinct routes and hazards");
        $finish;
    end
endmodule

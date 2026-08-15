`timescale 1ns/1ps

module collision_rules_tb;
    reg crossing,jump_active,slide_active,phase_active,obstacle_kind;
    reg [1:0] player_lane;
    reg [2:0] obstacle_mask,coin_mask;
    wire collect,crash,style_clear,phase_clear,near_miss;
    collision_rules dut(.*);

    task check_outputs;
        input c,h,s,p,n;
        begin
            #1;
            if ({collect,crash,style_clear,phase_clear,near_miss}!={c,h,s,p,n}) begin
                $display("FAIL got collect=%b crash=%b style=%b phase=%b near=%b",
                         collect,crash,style_clear,phase_clear,near_miss);
                $fatal(1);
            end
        end
    endtask

    initial begin
        crossing=0; player_lane=1; jump_active=0; slide_active=0; phase_active=0;
        obstacle_mask=3'b010; coin_mask=3'b010; obstacle_kind=0;
        check_outputs(0,0,0,0,0);
        crossing=1; check_outputs(1,1,0,0,0);
        phase_active=1; check_outputs(1,0,0,1,0);
        jump_active=1; check_outputs(1,0,1,0,0); // correct action preserves phase
        jump_active=0; phase_active=0; obstacle_kind=1; slide_active=1; check_outputs(1,0,1,0,0);
        player_lane=0; coin_mask=3'b001; obstacle_mask=3'b010; slide_active=0; check_outputs(1,0,0,0,1);
        obstacle_mask=3'b100; check_outputs(1,0,0,0,0);
        $display("PASS: lane/depth collision, style, phase clear, and near miss rules");
        $finish;
    end
endmodule

`timescale 1ns/1ps
`include "spider_survival_defs.vh"

// Fixed, learnable source used by both production and deterministic tests.
// Difficulty changes cadence and velocity in spider_survival_state; it does
// not perturb this sequence, so a run can always be reproduced exactly.
module spider_survival_spawn_pattern (
    input  wire [4:0] pattern_id,
    input  wire       mode_spider,
    input  wire [1:0] difficulty,
    output reg  [2:0] kind,
    output reg  [8:0] spawn_x,
    output reg  [7:0] spawn_y
);
    always @* begin
        // Keep difficulty as an explicit interface input. Cadence and speed
        // are applied by the state core; this table itself never mutates.
        kind    = `SS_OBJ_WEB;
        spawn_x = 9'd304;
        spawn_y = 8'd188;

        if (!mode_spider) begin
            case (pattern_id[3:0])
                4'h0: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd188; end
                4'h1: begin kind=`SS_OBJ_CAR;       spawn_x=9'd304; spawn_y=8'd190; end
                4'h2: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd164; end
                4'h3: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd174; end
                4'h4: begin kind=`SS_OBJ_EMBLEM;    spawn_x=9'd304; spawn_y=8'd186; end
                4'h5: begin kind=`SS_OBJ_BILLBOARD; spawn_x=9'd48;  spawn_y=8'd4;   end
                4'h6: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd188; end
                4'h7: begin kind=`SS_OBJ_CAR;       spawn_x=9'd304; spawn_y=8'd190; end
                4'h8: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd150; end
                4'h9: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd188; end
                4'hA: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd176; end
                4'hB: begin kind=`SS_OBJ_BILLBOARD; spawn_x=9'd176; spawn_y=8'd4;   end
                4'hC: begin kind=`SS_OBJ_EMBLEM;    spawn_x=9'd304; spawn_y=8'd170; end
                4'hD: begin kind=`SS_OBJ_CAR;       spawn_x=9'd304; spawn_y=8'd190; end
                4'hE: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd188; end
                4'hF: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd158; end
            endcase
        end else begin
            case (pattern_id[3:0])
                4'h0: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd72;  end
                4'h1: begin kind=`SS_OBJ_ROOFTOP;   spawn_x=9'd304; spawn_y=8'd116; end
                4'h2: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd132; end
                4'h3: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd98;  end
                4'h4: begin kind=`SS_OBJ_EMBLEM;    spawn_x=9'd304; spawn_y=8'd82;  end
                4'h5: begin kind=`SS_OBJ_ROOFTOP;   spawn_x=9'd304; spawn_y=8'd164; end
                4'h6: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd178; end
                4'h7: begin kind=`SS_OBJ_BILLBOARD; spawn_x=9'd80;  spawn_y=8'd4;   end
                4'h8: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd104; end
                4'h9: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd150; end
                4'hA: begin kind=`SS_OBJ_ROOFTOP;   spawn_x=9'd304; spawn_y=8'd76;  end
                4'hB: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd156; end
                4'hC: begin kind=`SS_OBJ_EMBLEM;    spawn_x=9'd304; spawn_y=8'd126; end
                4'hD: begin kind=`SS_OBJ_ROOFTOP;   spawn_x=9'd304; spawn_y=8'd184; end
                4'hE: begin kind=`SS_OBJ_WEB;       spawn_x=9'd304; spawn_y=8'd88;  end
                4'hF: begin kind=`SS_OBJ_SHURIKEN;  spawn_x=9'd304; spawn_y=8'd120; end
            endcase
        end
    end
endmodule

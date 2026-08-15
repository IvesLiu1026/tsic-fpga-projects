`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

// Deterministic six-row source.  Every entry has at least one unblocked lane,
// at least one visible pickup, and no pickup hidden beneath an obstacle.  The
// same run therefore always produces the same learnable sequence.
module last_signal_spawn_pattern (
    input  wire [3:0] pattern_id,
    output reg  [2:0] obstacle_mask,
    output reg  [2:0] pickup_mask,
    output reg  [1:0] kind
);
    always @* begin
        obstacle_mask = 3'b001;
        pickup_mask   = 3'b110;
        kind          = `LS_KIND_BLOCK;
        case (pattern_id)
            4'h0: begin obstacle_mask=3'b001; pickup_mask=3'b110; kind=`LS_KIND_BLOCK;  end
            4'h1: begin obstacle_mask=3'b100; pickup_mask=3'b011; kind=`LS_KIND_BLOCK;  end
            4'h2: begin obstacle_mask=3'b010; pickup_mask=3'b101; kind=`LS_KIND_BLOCK;  end
            4'h3: begin obstacle_mask=3'b011; pickup_mask=3'b100; kind=`LS_KIND_BLOCK;  end
            4'h4: begin obstacle_mask=3'b110; pickup_mask=3'b001; kind=`LS_KIND_BLOCK;  end
            4'h5: begin obstacle_mask=3'b010; pickup_mask=3'b101; kind=`LS_KIND_JUMP;   end
            4'h6: begin obstacle_mask=3'b101; pickup_mask=3'b010; kind=`LS_KIND_JUMP;   end
            4'h7: begin obstacle_mask=3'b001; pickup_mask=3'b110; kind=`LS_KIND_JUMP;   end
            4'h8: begin obstacle_mask=3'b011; pickup_mask=3'b100; kind=`LS_KIND_SWITCH; end
            4'h9: begin obstacle_mask=3'b110; pickup_mask=3'b001; kind=`LS_KIND_SWITCH; end
            4'hA: begin obstacle_mask=3'b001; pickup_mask=3'b110; kind=`LS_KIND_SWITCH; end
            4'hB: begin obstacle_mask=3'b100; pickup_mask=3'b011; kind=`LS_KIND_SWITCH; end
            4'hC: begin obstacle_mask=3'b000; pickup_mask=3'b010; kind=`LS_KIND_RELAY;  end
            4'hD: begin obstacle_mask=3'b000; pickup_mask=3'b101; kind=`LS_KIND_RELAY;  end
            4'hE: begin obstacle_mask=3'b101; pickup_mask=3'b010; kind=`LS_KIND_BLOCK;  end
            4'hF: begin obstacle_mask=3'b110; pickup_mask=3'b001; kind=`LS_KIND_JUMP;   end
        endcase
    end
endmodule

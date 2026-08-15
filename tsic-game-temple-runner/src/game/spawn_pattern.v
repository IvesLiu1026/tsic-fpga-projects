`timescale 1ns/1ps

// Every obstacle row leaves at least one route and places coins on a safe lane.
// A row represents up to three coins using a lane mask, saving object slots.
module spawn_pattern (
    input  wire [3:0] pattern_id,
    output reg  [2:0] obstacle_mask,
    output reg  [2:0] coin_mask,
    output reg        obstacle_kind
);
    always @* begin
        obstacle_mask = 3'b000;
        coin_mask     = 3'b010;
        obstacle_kind = 1'b0;
        case (pattern_id)
            4'h0: begin obstacle_mask=3'b000; coin_mask=3'b010; obstacle_kind=1'b0; end
            4'h1: begin obstacle_mask=3'b001; coin_mask=3'b110; obstacle_kind=1'b0; end
            4'h2: begin obstacle_mask=3'b100; coin_mask=3'b011; obstacle_kind=1'b1; end
            4'h3: begin obstacle_mask=3'b010; coin_mask=3'b101; obstacle_kind=1'b0; end
            4'h4: begin obstacle_mask=3'b011; coin_mask=3'b100; obstacle_kind=1'b0; end
            4'h5: begin obstacle_mask=3'b110; coin_mask=3'b001; obstacle_kind=1'b1; end
            4'h6: begin obstacle_mask=3'b001; coin_mask=3'b010; obstacle_kind=1'b1; end
            4'h7: begin obstacle_mask=3'b100; coin_mask=3'b010; obstacle_kind=1'b0; end
            4'h8: begin obstacle_mask=3'b010; coin_mask=3'b001; obstacle_kind=1'b0; end
            4'h9: begin obstacle_mask=3'b010; coin_mask=3'b100; obstacle_kind=1'b1; end
            4'hA: begin obstacle_mask=3'b101; coin_mask=3'b010; obstacle_kind=1'b0; end
            4'hB: begin obstacle_mask=3'b001; coin_mask=3'b100; obstacle_kind=1'b1; end
            4'hC: begin obstacle_mask=3'b100; coin_mask=3'b001; obstacle_kind=1'b0; end
            4'hD: begin obstacle_mask=3'b000; coin_mask=3'b111; obstacle_kind=1'b0; end
            4'hE: begin obstacle_mask=3'b010; coin_mask=3'b101; obstacle_kind=1'b1; end
            4'hF: begin obstacle_mask=3'b001; coin_mask=3'b110; obstacle_kind=1'b1; end
        endcase
    end
endmodule

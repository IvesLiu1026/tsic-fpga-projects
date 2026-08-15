`timescale 1ns/1ps
`include "game/last_signal_defs.vh"

module spawn_pattern_tb;
    reg [3:0] pattern_id;
    wire [2:0] obstacle_mask;
    wire [2:0] pickup_mask;
    wire [1:0] kind;
    reg [2:0] rotated_obstacle;
    reg [2:0] rotated_pickup;
    integer i;
    integer block_count;
    integer jump_count;
    integer switch_count;
    integer relay_count;

    last_signal_spawn_pattern dut (.*);

    initial begin
        block_count = 0;
        jump_count = 0;
        switch_count = 0;
        relay_count = 0;
        for (i = 0; i < 16; i = i + 1) begin
            pattern_id = i[3:0];
            #1;
            if (obstacle_mask == 3'b111)
                $fatal(1, "pattern %0d blocks all lanes", i);
            if (pickup_mask == 0)
                $fatal(1, "pattern %0d has no guidance pickup", i);
            if ((obstacle_mask & pickup_mask) != 0)
                $fatal(1, "pattern %0d overlaps obstacle and pickup", i);
            if ((pickup_mask & ~obstacle_mask) == 0)
                $fatal(1, "pattern %0d has no safe pickup route", i);

            case (kind)
                `LS_KIND_BLOCK:  block_count = block_count + 1;
                `LS_KIND_JUMP:   jump_count = jump_count + 1;
                `LS_KIND_SWITCH: begin
                    switch_count = switch_count + 1;
                    rotated_obstacle = {obstacle_mask[1:0], obstacle_mask[2]};
                    rotated_pickup = {pickup_mask[1:0], pickup_mask[2]};
                    if ((rotated_obstacle == 3'b111) ||
                        ((rotated_obstacle & rotated_pickup) != 0) ||
                        ((rotated_pickup & ~rotated_obstacle) == 0))
                        $fatal(1, "rotated switch pattern %0d is unsafe", i);
                end
                `LS_KIND_RELAY: begin
                    relay_count = relay_count + 1;
                    if (obstacle_mask != 0)
                        $fatal(1, "relay pattern %0d unexpectedly blocks a lane", i);
                end
                default: $fatal(1, "pattern %0d has unknown kind", i);
            endcase
        end
        if ((block_count == 0) || (jump_count == 0) ||
            (switch_count == 0) || (relay_count == 0))
            $fatal(1, "pattern table does not exercise every row kind");

        $display("PASS: 16 deterministic patterns preserve safe original/rotated routes");
        $finish;
    end
endmodule

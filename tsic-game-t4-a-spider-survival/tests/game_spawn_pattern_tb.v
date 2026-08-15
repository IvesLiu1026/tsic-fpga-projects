`timescale 1ns/1ps
`include "spider_survival_defs.vh"

module game_spawn_pattern_tb;
    reg [4:0] pattern_id = 0;
    reg mode_spider = 0;
    reg [1:0] difficulty = 0;
    wire [2:0] kind;
    wire [8:0] spawn_x;
    wire [7:0] spawn_y;

    spider_survival_spawn_pattern dut (
        .pattern_id(pattern_id), .mode_spider(mode_spider),
        .difficulty(difficulty), .kind(kind),
        .spawn_x(spawn_x), .spawn_y(spawn_y)
    );

    initial begin
        // Force a real input transition after all time-zero initializers so
        // Icarus schedules the combinational table deterministically.
        pattern_id = 5'h1f;
        mode_spider = 1;
        difficulty = 3;
        #1;
        pattern_id = 0;
        mode_spider = 0;
        difficulty = 0;
        #1;
        if ((kind !== `SS_OBJ_WEB) || (spawn_x !== 304) || (spawn_y !== 188))
            $fatal(1, "Peter pattern 0 changed");
        pattern_id = 1;
        #1;
        if ((kind !== `SS_OBJ_CAR) || (spawn_y !== 190))
            $fatal(1, "Peter pattern 1 is not the first hazard");
        pattern_id = 4;
        #1;
        if (kind !== `SS_OBJ_EMBLEM)
            $fatal(1, "Peter emblem position changed");

        mode_spider = 1;
        pattern_id = 1;
        #1;
        if ((kind !== `SS_OBJ_ROOFTOP) || (spawn_y !== 116))
            $fatal(1, "Spider rooftop pattern changed");
        pattern_id = 0;
        difficulty = 2;
        #1;
        if ((kind !== `SS_OBJ_WEB) || (spawn_y !== 72))
            $fatal(1, "difficulty variation is not deterministic");

        $display("PASS: deterministic Peter/Spider spawn pattern");
        $finish;
    end
endmodule

`timescale 1ns/1ps

// Automatic, charge-driven roulette for the unified eleven-skill pool.
//
// The owner of skill_charge clears it after a normal skill_start.  A
// force_start (for example, a quiz reward) follows the same roulette path but
// does not require or consume stored charge.  Supplying frame_tick/sec_tick
// only while gameplay is active freezes both the spin and timed skills in all
// paused game states.
module coinfall_skill_roulette #(
    parameter integer ENABLE      = 1,
    parameter integer CHARGE_MAX  = 5,
    parameter integer SKILL_COUNT = 11,
    parameter integer SPIN_FRAMES = 48,
    parameter integer STEP_FRAMES = 4,
    parameter [31:0]  RNG_SEED     = 32'hA5C3_1F27
) (
    input  wire       clk,
    input  wire       resetn,
    input  wire       frame_tick,
    input  wire       restart,
    input  wire       force_start,
    input  wire [2:0] skill_charge,

    output reg        roulette_on,
    output reg  [3:0] roulette_candidate,
    output reg  [3:0] active_skill,
    output reg  [7:0] skill_timer,
    output wire       skill_on,
    output reg        skill_start
);
    // Fixed widths cover the intended 48-frame spin and 4-frame visual step
    // without synthesizing general-purpose counters or arithmetic.
    reg [5:0] spin_count;
    reg [1:0] step_count;
    reg [5:0] duration_frame_count;
    reg       armed;
    reg [31:0] rng;

    wire rng_feedback = rng[31] ^ rng[21] ^ rng[1] ^ rng[0];
    wire [3:0] random_skill = rng[3:0];
    wire random_skill_valid = random_skill < SKILL_COUNT;

    assign skill_on = skill_timer != 0;

    function [7:0] duration_for;
        input [3:0] skill_id;
        begin
            case (skill_id)
                4'd0:  duration_for = 8'd15; // Magnet
                4'd1:  duration_for = 8'd8;  // Double Score
                4'd2:  duration_for = 8'd12; // Speed Boost
                4'd3:  duration_for = 8'd12; // Guard
                4'd4:  duration_for = 8'd6;  // Shield
                4'd5:  duration_for = 8'd6;  // Star Rain
                4'd6:  duration_for = 8'd10; // Gambler
                4'd7:  duration_for = 8'd10; // Portal
                4'd8:  duration_for = 8'd8;  // Slow Fall
                4'd9:  duration_for = 8'd10; // Trampoline
                4'd10: duration_for = 8'd0;  // Lightning Flash (instant)
                default: duration_for = 8'd0;
            endcase
        end
    endfunction

    // This is the same maximal-length 32-bit LFSR used by the source game.
    // Rejection of 11..15, rather than modulo reduction, gives every skill ID
    // one direct four-bit outcome and avoids favoring IDs 0..4.
    always @(posedge clk) begin
        if (!resetn || restart)
            rng <= RNG_SEED;
        else if (roulette_on && frame_tick)
            rng <= {rng[30:0], rng_feedback};
    end

    always @(posedge clk) begin
        if (!resetn || restart) begin
            roulette_on        <= 1'b0;
            roulette_candidate <= 4'd0;
            active_skill       <= 4'd0;
            skill_timer        <= 8'd0;
            skill_start        <= 1'b0;
            spin_count         <= 6'd0;
            step_count         <= 2'd0;
            duration_frame_count <= 6'd0;
            armed              <= 1'b1;
        end else begin
            skill_start <= 1'b0;

            // Dropping below full charge arms exactly one future automatic
            // spin.  This also prevents an instant skill from retriggering if
            // its caller has not cleared charge yet.
            if (skill_charge < CHARGE_MAX)
                armed <= 1'b1;

            if (ENABLE && !roulette_on && !skill_on &&
                (force_start ||
                 (armed && skill_charge >= CHARGE_MAX))) begin
                roulette_on <= 1'b1;
                spin_count  <= SPIN_FRAMES - 1;
                step_count  <= STEP_FRAMES - 1;
                if (!force_start)
                    armed <= 1'b0;
            end else if (roulette_on && frame_tick) begin
                if (step_count == 0) begin
                    step_count <= STEP_FRAMES - 1;
                    if (roulette_candidate == SKILL_COUNT - 1)
                        roulette_candidate <= 4'd0;
                    else
                        roulette_candidate <= roulette_candidate + 1'b1;
                end else begin
                    step_count <= step_count - 1'b1;
                end

                if (spin_count == 0) begin
                    if (random_skill_valid) begin
                        roulette_on        <= 1'b0;
                        roulette_candidate <= random_skill;
                        active_skill       <= random_skill;
                        skill_timer        <= duration_for(random_skill);
                        duration_frame_count <= 6'd0;
                        skill_start        <= 1'b1;
                    end
                    // Invalid four-bit values are rejected.  spin_count stays
                    // at zero and the next frame samples the advanced LFSR.
                end else begin
                    spin_count <= spin_count - 1'b1;
                end
            end else if (frame_tick && skill_timer != 0) begin
                // Start a fresh 60-frame phase for every selected skill.  The
                // PLAY-gated frame_tick freezes this phase on PK/effect screens
                // and guarantees the advertised D seconds are all present.
                if (duration_frame_count == 6'd59) begin
                    duration_frame_count <= 6'd0;
                    skill_timer <= skill_timer - 1'b1;
                end else begin
                    duration_frame_count <= duration_frame_count + 1'b1;
                end
            end
        end
    end
endmodule

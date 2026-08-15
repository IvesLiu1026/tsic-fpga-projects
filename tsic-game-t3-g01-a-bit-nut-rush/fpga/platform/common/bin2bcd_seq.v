`timescale 1ns/1ps

// One small shift/add-3 datapath replaces several large combinational
// binary-to-decimal converters.  Source: World IC Cup verified platform copy;
// lineage is recorded in INTEGRATION_NOTES.md.
module bin2bcd_seq #(
    parameter integer BIN_BITS = 20,
    parameter integer DIGITS = 6,
    parameter integer COUNT_BITS = 5
) (
    input  wire                clk,
    input  wire                resetn,
    input  wire                start,
    input  wire [BIN_BITS-1:0] binary,
    output reg  [DIGITS*4-1:0] bcd,
    output reg                 busy,
    output reg                 done
);
    reg [BIN_BITS+DIGITS*4-1:0] shift;
    reg [BIN_BITS+DIGITS*4-1:0] work;
    reg [COUNT_BITS-1:0] count;
    integer i;

    always @(posedge clk) begin
        if (!resetn) begin
            bcd   <= {DIGITS*4{1'b0}};
            shift <= {(BIN_BITS+DIGITS*4){1'b0}};
            count <= {COUNT_BITS{1'b0}};
            busy  <= 1'b0;
            done  <= 1'b0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                shift <= {{DIGITS*4{1'b0}}, binary};
                count <= {COUNT_BITS{1'b0}};
                busy  <= 1'b1;
            end else if (busy) begin
                work = shift;
                for (i = 0; i < DIGITS; i = i + 1)
                    if (work[BIN_BITS+i*4 +: 4] >= 5)
                        work[BIN_BITS+i*4 +: 4] =
                            work[BIN_BITS+i*4 +: 4] + 4'd3;
                work = work << 1;
                shift <= work;
                if (count == BIN_BITS - 1) begin
                    bcd  <= work[BIN_BITS+DIGITS*4-1:BIN_BITS];
                    busy <= 1'b0;
                    done <= 1'b1;
                end else begin
                    count <= count + 1'b1;
                end
            end
        end
    end
endmodule

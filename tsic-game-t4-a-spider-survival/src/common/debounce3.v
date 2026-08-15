`timescale 1ns/1ps

// Shared sampler for three active-low inputs. Four consecutive equal samples
// are required before a debounced active-high pressed level changes. The
// production defaults take about 4 ms at 25.2 MHz.
module debounce3 #(
    parameter integer SAMPLE_COUNT = 25200,
    parameter integer COUNT_BITS = 15
) (
    input  wire       clk,
    input  wire       resetn,
    input  wire [2:0] pin_n,
    output reg  [2:0] pressed
);
    reg [COUNT_BITS-1:0] count;
    reg [3:0] history [0:2];
    integer i;

    always @(posedge clk) begin
        if (!resetn) begin
            count   <= {COUNT_BITS{1'b0}};
            pressed <= 3'b000;
            for (i = 0; i < 3; i = i + 1)
                history[i] <= 4'b0000;
        end else if (count == SAMPLE_COUNT - 1) begin
            count <= {COUNT_BITS{1'b0}};
            for (i = 0; i < 3; i = i + 1) begin
                history[i] <= {history[i][2:0], ~pin_n[i]};
                if ({history[i][2:0], ~pin_n[i]} == 4'b1111)
                    pressed[i] <= 1'b1;
                else if ({history[i][2:0], ~pin_n[i]} == 4'b0000)
                    pressed[i] <= 1'b0;
            end
        end else begin
            count <= count + 1'b1;
        end
    end
endmodule

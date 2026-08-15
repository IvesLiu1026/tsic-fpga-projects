`timescale 1ns / 1ps

// Asynchronous assertion, four-cycle synchronous release.
module reset_sync (
    input  wire clk,
    input  wire ext_reset,
    output wire resetn
);
    reg [3:0] release_pipe = 4'b0000;

    always @(posedge clk or negedge ext_reset) begin
        if (!ext_reset)
            release_pipe <= 4'b0000;
        else
            release_pipe <= {release_pipe[2:0], 1'b1};
    end

    assign resetn = release_pipe[3];
endmodule

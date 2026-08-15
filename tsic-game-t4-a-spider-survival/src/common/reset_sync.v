`timescale 1ns/1ps

// Asynchronous assertion with a four-cycle synchronous release. Instantiate
// this once per clock domain; reset release must never cross clock domains.
module reset_sync (
    input  wire clk,
    input  wire ext_resetn,
    output wire resetn
);
    reg [3:0] release_pipe = 4'b0000;

    always @(posedge clk or negedge ext_resetn) begin
        if (!ext_resetn)
            release_pipe <= 4'b0000;
        else
            release_pipe <= {release_pipe[2:0], 1'b1};
    end

    assign resetn = release_pipe[3];
endmodule

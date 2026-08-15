`timescale 1ns/1ps

module bit_nut_palette (
    input  wire [3:0]  index,
    output reg  [23:0] rgb
);
    always @* begin
        case (index)
            4'h0: rgb = 24'h0B1026;
            4'h1: rgb = 24'h231942;
            4'h2: rgb = 24'h263B66;
            4'h3: rgb = 24'h2DD4BF;
            4'h4: rgb = 24'h8FFFD3;
            4'h5: rgb = 24'hF9C74F;
            4'h6: rgb = 24'hF9844A;
            4'h7: rgb = 24'hE63946;
            4'h8: rgb = 24'hFFF1C1;
            4'h9: rgb = 24'h7A4930;
            4'hA: rgb = 24'h3A241A;
            4'hB: rgb = 24'h6B7A99;
            4'hC: rgb = 24'hFFFFFF;
            4'hD: rgb = 24'hB83BFF;
            4'hE: rgb = 24'h70C65A;
            default: rgb = 24'h182C42;
        endcase
    end
endmodule

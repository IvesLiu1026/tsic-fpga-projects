/*
 * TMDS encoder derived from the ISC-licensed SVO core by Clifford Wolf.
 * This self-contained copy keeps the proven disparity and two-stage timing
 * path used by the TSIC Tang Nano 4K reference designs.
 */
`timescale 1ns/1ps

module tmds_encoder (
    input  wire       clk,
    input  wire       resetn,
    input  wire       de,
    input  wire [1:0] ctrl,
    input  wire [7:0] data,
    output reg  [9:0] code
);
    function [3:0] ones;
        input [7:0] bits;
        integer k;
        begin
            ones = 0;
            for (k = 0; k < 8; k = k + 1)
                ones = ones + bits[k];
        end
    endfunction

    reg [8:0] qm;
    reg [9:0] next_code;
    reg signed [7:0] disparity;
    reg signed [7:0] next_disparity;
    reg signed [7:0] disparity_tmp;
    reg [3:0] qm_ones;
    reg [3:0] qm_zeros;
    reg [9:0] pipe;
    integer i;

    always @(posedge clk) begin
        if (!resetn) begin
            disparity <= 0;
            pipe <= 0;
            code <= 0;
        end else if (!de) begin
            disparity <= 0;
            case (ctrl)
                2'b00: next_code = 10'b1101010100;
                2'b01: next_code = 10'b0010101011;
                2'b10: next_code = 10'b0101010100;
                default: next_code = 10'b1010101011;
            endcase
            pipe <= next_code;
            code <= pipe;
        end else begin
            if ((ones(data) > 4) ||
                ((ones(data) == 4) && !data[0])) begin
                qm[0] = data[0];
                for (i = 1; i < 8; i = i + 1)
                    qm[i] = qm[i-1] ~^ data[i];
                qm[8] = 1'b0;
            end else begin
                qm[0] = data[0];
                for (i = 1; i < 8; i = i + 1)
                    qm[i] = qm[i-1] ^ data[i];
                qm[8] = 1'b1;
            end

            qm_ones = ones(qm[7:0]);
            qm_zeros = 4'd8 - qm_ones;
            if ((disparity == 0) || (qm_ones == qm_zeros)) begin
                next_code[9] = ~qm[8];
                next_code[8] = qm[8];
                next_code[7:0] = qm[8] ? qm[7:0] : ~qm[7:0];
                next_disparity = qm[8]
                    ? disparity + qm_ones - qm_zeros
                    : disparity + qm_zeros - qm_ones;
            end else if (((disparity > 0) && (qm_ones > qm_zeros)) ||
                         ((disparity < 0) && (qm_zeros > qm_ones))) begin
                next_code = {1'b1, qm[8], ~qm[7:0]};
                disparity_tmp = disparity + qm_zeros - qm_ones;
                next_disparity = qm[8]
                    ? disparity_tmp + 2
                    : disparity_tmp;
            end else begin
                next_code = {1'b0, qm[8], qm[7:0]};
                disparity_tmp = disparity + qm_ones - qm_zeros;
                next_disparity = qm[8]
                    ? disparity_tmp
                    : disparity_tmp - 2;
            end
            disparity <= next_disparity;
            pipe <= next_code;
            code <= pipe;
        end
    end
endmodule

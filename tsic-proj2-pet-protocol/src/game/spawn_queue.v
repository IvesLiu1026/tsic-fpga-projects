`timescale 1ns / 1ps

module spawn_queue #(
	parameter FIFO_DEPTH = 4,
	parameter FIFO_ADDR_W = 2,
	parameter [31:0] POS_SEED = 32'hACE1_1234,
	parameter [31:0] TYPE_SEED = 32'h1D2C_3B4A
) (
	input wire clk,
	input wire resetn,
	input wire enable,
	input wire [2:0] pattern_id,

	input wire pop,
	output reg [10:0] spawn_data,
	output wire empty,

	output wire full,
	output wire [FIFO_ADDR_W:0] level
);
localparam TYPE_COIN_1 = 0;
localparam TYPE_COIN_3 = 1;
localparam TYPE_COIN_5 = 2;
localparam TYPE_MINUS3 = 3;
localparam TYPE_MINUS5 = 4;
localparam TYPE_TIME = 5;
localparam TYPE_CHARGE = 6;

reg [2:0] route_step;
reg [2:0] active_pattern;
reg [3:0] route_lane;
reg [2:0] route_type;

assign empty = !enable;
assign full = 1'b0;
assign level = enable ? {{FIFO_ADDR_W{1'b0}}, 1'b1} : 0;

always @(posedge clk) begin
	if (!resetn) begin
		route_step <= 0;
		active_pattern <= 1;
	end else if (pattern_id != active_pattern) begin
		route_step <= 0;
		active_pattern <= pattern_id;
	end else if (pop) begin
		route_step <= route_step + 1'b1;
	end
end

// Four short, repeatable routes replace opaque random drops. The patterns are
// deterministic enough to learn, while their overlap still creates variation.
always @(*) begin
	route_lane = 7;
	route_type = TYPE_COIN_1;

	case (active_pattern)
		1: case (route_step)
			0: begin route_lane = 2;  route_type = TYPE_COIN_1; end
			1: begin route_lane = 4;  route_type = TYPE_COIN_1; end
			2: begin route_lane = 6;  route_type = TYPE_COIN_3; end
			3: begin route_lane = 8;  route_type = TYPE_COIN_1; end
			4: begin route_lane = 10; route_type = TYPE_COIN_5; end
			5: begin route_lane = 8;  route_type = TYPE_MINUS3; end
			6: begin route_lane = 6;  route_type = TYPE_COIN_3; end
			default: begin route_lane = 4; route_type = TYPE_CHARGE; end
		endcase

		2: case (route_step)
			0: begin route_lane = 3;  route_type = TYPE_COIN_1; end
			1: begin route_lane = 11; route_type = TYPE_COIN_3; end
			2: begin route_lane = 4;  route_type = TYPE_MINUS3; end
			3: begin route_lane = 10; route_type = TYPE_COIN_1; end
			4: begin route_lane = 5;  route_type = TYPE_COIN_5; end
			5: begin route_lane = 9;  route_type = TYPE_MINUS5; end
			6: begin route_lane = 6;  route_type = TYPE_COIN_3; end
			default: begin route_lane = 8; route_type = TYPE_TIME; end
		endcase

		3: case (route_step)
			0: begin route_lane = 3;  route_type = TYPE_COIN_1; end
			1: begin route_lane = 6;  route_type = TYPE_COIN_3; end
			2: begin route_lane = 9;  route_type = TYPE_COIN_5; end
			3: begin route_lane = 12; route_type = TYPE_MINUS3; end
			4: begin route_lane = 9;  route_type = TYPE_COIN_1; end
			5: begin route_lane = 6;  route_type = TYPE_COIN_3; end
			6: begin route_lane = 3;  route_type = TYPE_COIN_5; end
			default: begin route_lane = 7; route_type = TYPE_CHARGE; end
		endcase

		default: case (route_step)
			0: begin route_lane = 5;  route_type = TYPE_MINUS3; end
			1: begin route_lane = 9;  route_type = TYPE_MINUS5; end
			2: begin route_lane = 5;  route_type = TYPE_COIN_3; end
			3: begin route_lane = 9;  route_type = TYPE_MINUS3; end
			4: begin route_lane = 7;  route_type = TYPE_CHARGE; end
			5: begin route_lane = 3;  route_type = TYPE_COIN_5; end
			6: begin route_lane = 11; route_type = TYPE_MINUS5; end
			default: begin route_lane = 7; route_type = TYPE_COIN_5; end
		endcase
	endcase

	spawn_data = {route_lane, 4'd0, route_type};
end

endmodule

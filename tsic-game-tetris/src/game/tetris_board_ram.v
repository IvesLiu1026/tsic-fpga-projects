`timescale 1ns / 1ps

// 32x10 synchronous row store. Hardware mirrors writes into two semi-dual-port
// BSRAMs because GW1NSR-4C cannot place a true-dual-port block. Simulation uses
// one behavioral memory with equivalent independent game/video read outputs.
module tetris_board_ram (
    input  wire       clk,
    input  wire [4:0] video_addr,
    output wire [9:0] video_row,
    input  wire [4:0] game_addr,
    input  wire [9:0] game_wdata,
    input  wire       game_we,
    output wire [9:0] game_row
);
`ifdef TETRIS_SIM
    (* syn_ramstyle = "block_ram" *) reg [9:0] mem [0:31];
    integer init_row;

    reg [9:0] video_row_reg;
    reg [9:0] game_row_reg;
    assign video_row = video_row_reg;
    assign game_row = game_row_reg;

    initial begin
        video_row_reg = 10'd0;
        game_row_reg = 10'd0;
        for (init_row = 0; init_row < 32; init_row = init_row + 1)
            mem[init_row] = 10'd0;
    end

    always @(posedge clk) begin
        video_row_reg <= mem[video_addr];
        if (game_we)
            mem[game_addr] <= game_wdata;
        else
            game_row_reg <= mem[game_addr];
    end
`else
    // GW1NSR-4C has no true-dual-port BSRAM. Two mirrored SDP blocks keep a
    // dedicated synchronous read port for the renderer and for the game FSM.
    // They share the same write data/address so their playfields stay equal.
    wire [31:0] video_data;
    wire [31:0] game_data;
    wire [13:0] video_read_addr = {5'd0, video_addr, 4'b0000};
    wire [13:0] game_read_addr = {5'd0, game_addr, 4'b0000};
    // ADA[1:0] are the two byte write enables in 16-bit mode.
    wire [13:0] game_write_addr = {5'd0, game_addr, 4'b0011};

    assign video_row = video_data[9:0];
    assign game_row = game_data[9:0];

    SDP #(
        .READ_MODE(1'b0),
        .BIT_WIDTH_0(16),
        .BIT_WIDTH_1(16),
        .BLK_SEL(3'b000),
        .RESET_MODE("SYNC")
    ) u_video_bram (
        .DO(video_data),
        .DI({16'd0, 6'd0, game_wdata}),
        .BLKSEL(3'b000),
        .ADA(game_write_addr),
        .ADB(video_read_addr),
        .WREA(game_we),
        .WREB(1'b0),
        .CLKA(clk),
        .CLKB(clk),
        .CEA(1'b1),
        .CEB(1'b1),
        .OCE(1'b1),
        .RESETA(1'b0),
        .RESETB(1'b0)
    );

    SDP #(
        .READ_MODE(1'b0),
        .BIT_WIDTH_0(16),
        .BIT_WIDTH_1(16),
        .BLK_SEL(3'b000),
        .RESET_MODE("SYNC")
    ) u_game_bram (
        .DO(game_data),
        .DI({16'd0, 6'd0, game_wdata}),
        .BLKSEL(3'b000),
        .ADA(game_write_addr),
        .ADB(game_read_addr),
        .WREA(game_we),
        .WREB(1'b0),
        .CLKA(clk),
        .CLKB(clk),
        .CEA(1'b1),
        .CEB(1'b1),
        .OCE(1'b1),
        .RESETA(1'b0),
        .RESETB(1'b0)
    );
`endif
endmodule

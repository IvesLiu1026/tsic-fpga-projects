`timescale 1ns/1ps

module rtl_frame_dump_tb;
    // Match the four-slot production profile; state unit tests separately use
    // six slots as a parameterization stress case.
    localparam MAX_OBJ = 4;
    reg clk = 0;
    reg resetn = 0;
    reg [9:0] pixel_x = 0;
    reg [9:0] pixel_y = 0;
    reg active = 0;
    reg hsync_n_in = 1;
    reg vsync_n_in = 1;
    reg [1:0] game_state = 0;
    reg mode_spider = 0;
    reg [8:0] player_x = 40;
    reg [7:0] player_y = 188;
    reg [15:0] score = 0;
    reg [6:0] time_left = 60;
    reg [2:0] health = 3;
    reg shield_on = 0;
    reg [3:0] hormone = 0;
    reg [5:0] combo = 0;
    reg [7:0] obstacle_count = 0;
    reg [1:0] aim_step = 1;
    reg [5:0] web_charge = 0;
    reg web_attached = 0;
    reg [8:0] anchor_x = 144;
    reg [7:0] anchor_y = 48;
    reg [6:0] spider_time = 0;
    reg [MAX_OBJ-1:0] obj_valid_bus = 0;
    reg [MAX_OBJ*3-1:0] obj_kind_bus = 0;
    reg [MAX_OBJ*9-1:0] obj_x_bus = 0;
    reg [MAX_OBJ*8-1:0] obj_y_bus = 0;
    reg hit_pulse = 0;
    reg pickup_pulse = 0;
    reg mode_pulse = 0;
    wire [23:0] rgb;
    wire de, hsync_n, vsync_n;
    integer fd;
    integer scene;
    integer written;
    integer cycles;
    reg [1023:0] output_path;

    always #1 clk = ~clk;

    spider_renderer #(.MAX_OBJ(MAX_OBJ)) dut (
        .clk(clk),.resetn(resetn),.pixel_x(pixel_x),.pixel_y(pixel_y),
        .active(active),.hsync_n_in(hsync_n_in),.vsync_n_in(vsync_n_in),
        .game_state(game_state),.mode_spider(mode_spider),
        .player_x(player_x),.player_y(player_y),.score(score),
        .time_left(time_left),.health(health),.shield_on(shield_on),
        .hormone(hormone),.combo(combo),.obstacle_count(obstacle_count),
        .aim_step(aim_step),.web_charge(web_charge),.web_attached(web_attached),
        .anchor_x(anchor_x),.anchor_y(anchor_y),.spider_time(spider_time),
        .obj_valid_bus(obj_valid_bus),.obj_kind_bus(obj_kind_bus),
        .obj_x_bus(obj_x_bus),.obj_y_bus(obj_y_bus),
        .hit_pulse(hit_pulse),.pickup_pulse(pickup_pulse),.mode_pulse(mode_pulse),
        .rgb(rgb),.de(de),.hsync_n(hsync_n),.vsync_n(vsync_n)
    );

    task set_object;
        input integer slot;
        input [2:0] kind;
        input [8:0] x;
        input [7:0] y;
        begin
            obj_valid_bus[slot] = 1'b1;
            obj_kind_bus[slot*3 +: 3] = kind;
            obj_x_bus[slot*9 +: 9] = x;
            obj_y_bus[slot*8 +: 8] = y;
        end
    endtask

    task configure_scene;
        begin
            game_state=0; mode_spider=0; player_x=40; player_y=188;
            score=0; time_left=60; health=3; shield_on=0; hormone=0;
            combo=0; obstacle_count=0; aim_step=1; web_charge=0;
            web_attached=0; anchor_x=144; anchor_y=48; spider_time=0;
            obj_valid_bus=0; obj_kind_bus=0; obj_x_bus=0; obj_y_bus=0;
            hit_pulse=0; pickup_pulse=0; mode_pulse=0;
            case (scene)
                1: begin // Peter street
                    game_state=1; score=340; time_left=53; hormone=5; combo=7;
                    obstacle_count=12; player_x=68; player_y=188;
                    set_object(0,0,130,150); set_object(1,1,246,172);
                    set_object(2,2,202,190); set_object(3,3,281,136);
                    set_object(4,4,82,104);
                end
                2: begin // Spider rooftop, attached web
                    game_state=1; mode_spider=1; score=880; time_left=31;
                    health=2; shield_on=1; hormone=7; combo=12;
                    obstacle_count=24; player_x=145; player_y=112;
                    aim_step=2; web_charge=24; web_attached=1;
                    anchor_x=176; anchor_y=36; spider_time=9;
                    set_object(0,0,76,88); set_object(1,5,252,154);
                    set_object(2,3,215,92); set_object(3,0,292,130);
                end
                3: begin // Damage readability
                    game_state=1; score=120; time_left=42; health=1;
                    combo=0; obstacle_count=16; player_x=112; player_y=188;
                    set_object(0,2,139,188); set_object(1,3,238,158);
                    hit_pulse=1;
                end
                4: begin // Result
                    game_state=2; score=1640; time_left=0; health=0;
                    obstacle_count=47; combo=18;
                end
                default: begin end // title
            endcase
        end
    endtask

    initial begin
        if (!$value$plusargs("SCENE=%d",scene)) scene = 0;
        if (!$value$plusargs("OUT=%s",output_path)) output_path = "frame.ppm";
        configure_scene();
        fd = $fopen(output_path,"wb");
        if (!fd) begin $display("FAIL: cannot open output"); $fatal(1); end
        $fwrite(fd,"P6\n640 480\n255\n");
        repeat (4) @(posedge clk);
        resetn = 1;
        @(posedge clk);
        hit_pulse = 0;

        written = 0;
        cycles = 0;
        pixel_x = 0;
        pixel_y = 0;
        active = 1;
        while (written < 307200 && cycles < 310000) begin
            @(negedge clk);
            cycles = cycles + 1;
            if (de) begin
                $fwrite(fd,"%c%c%c",rgb[23:16],rgb[15:8],rgb[7:0]);
                written = written + 1;
            end
            if (pixel_x == 639) begin
                pixel_x = 0;
                if (pixel_y == 479) begin
                    pixel_y = 480;
                    active = 0;
                end else begin
                    pixel_y = pixel_y + 1'b1;
                end
            end else if (pixel_y < 480) begin
                pixel_x = pixel_x + 1'b1;
            end
        end
        $fclose(fd);
        if (written != 307200) begin
            $display("FAIL: wrote %0d active pixels in %0d cycles",written,cycles);
            $fatal(1);
        end
        $display("PASS: scene=%0d wrote=%0d path=%0s",scene,written,output_path);
        $finish;
    end
endmodule

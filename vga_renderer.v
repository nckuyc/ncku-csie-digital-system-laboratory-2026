module vga_renderer (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire        video_on,
    input  wire [1:0]  state,
    input  wire        game_init,
    input  wire        song_sel,
    input  wire        speed_sel,
    input  wire [31:0] time_ms,
    input  wire        ms_tick,
    input  wire [11:0] hit_result,
    input  wire [39:0] cur_pos,
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b
);

    // 座標常數（640 x 480）
    localparam [9:0] LANE_TOP     = 10'd40;
    localparam [9:0] LANE_BOTTOM  = 10'd440;
    localparam [9:0] LANE0_L      = 10'd180;
    localparam [9:0] LANE0_R      = 10'd300;
    localparam [9:0] LANE1_L      = 10'd340;
    localparam [9:0] LANE1_R      = 10'd460;
    localparam [9:0] JUDGE_TOP     = 10'd390;
    localparam [9:0] JUDGE_BOTTOM  = 10'd396;

    // 顏色常數（12 bit = {R[3:0], G[3:0], B[3:0]}）
    localparam [11:0] COLOR_BLACK = 12'h000;
    localparam [11:0] COLOR_WHITE = 12'hFFF;
    localparam [11:0] COLOR_BG    = 12'h012;
    localparam [11:0] COLOR_LANE  = 12'h042;

    wire in_lane_y = (pixel_y >= LANE_TOP) && (pixel_y < LANE_BOTTOM);
    wire in_lane0  = in_lane_y && (pixel_x >= LANE0_L) && (pixel_x < LANE0_R);
    wire in_lane1  = in_lane_y && (pixel_x >= LANE1_L) && (pixel_x < LANE1_R);
    wire in_judge_line = (pixel_y >= JUDGE_TOP) && (pixel_y < JUDGE_BOTTOM) && (pixel_x >= LANE0_L) && (pixel_x < LANE1_R);

    always @(*) begin
        if (!video_on) begin
            // 第 1 順位：螢幕可視區外，強制全黑
            {vga_r, vga_g, vga_b} = COLOR_BLACK;
        end else if (in_judge_line) begin
            // 第 2 順位：判定線
            {vga_r, vga_g, vga_b} = COLOR_WHITE;
        end else if (in_lane0 || in_lane1) begin
            // 第 3 順位：左軌或右軌
            {vga_r, vga_g, vga_b} = COLOR_LANE;
        end else begin
            // 背景
            {vga_r, vga_g, vga_b} = COLOR_BG;
        end
    end

endmodule
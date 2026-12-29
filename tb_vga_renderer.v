`timescale 1ns/1ps

// 測試用假 ROM（模擬真實 chart_rom_ip 的 2 拍讀取延遲，不影響正式合成）
module chart_rom_ip (
    input  wire        clock,
    input  wire [13:0] address,
    output reg  [31:0] q
);
    reg [31:0] stage1;
    reg [31:0] rom_val;

    always @(*) begin
        case (address)
            // 曲目 0 (song=0)
            14'h03FF: rom_val = 32'd2;     // song0 lane0 總數 = 2
            14'h0000: rom_val = 32'd1000;  // song0 lane0 第 0 顆 = 1000 ms
            14'h0001: rom_val = 32'd1400;  // song0 lane0 第 1 顆 = 1400 ms
            14'h07FF: rom_val = 32'd1;     // song0 lane1 總數 = 1
            14'h0400: rom_val = 32'd1200;  // song0 lane1 第 0 顆 = 1200 ms

            // 曲目 1 (song=1)
            14'h23FF: rom_val = 32'd1;     // song1 lane0 總數 = 1
            14'h2000: rom_val = 32'd2000;  // song1 lane0 第 0 顆 = 2000 ms
            14'h27FF: rom_val = 32'd1;     // song1 lane1 總數 = 1
            14'h2400: rom_val = 32'd2200;  // song1 lane1 第 0 顆 = 2200 ms

            default:  rom_val = 32'd0;
        endcase
    end

    always @(posedge clock) begin
        stage1 <= rom_val;
        q      <= stage1; // 2 拍延遲
    end
endmodule

module tb_vga_renderer;
    reg        clk        = 1'b0;
    reg        rst_n      = 1'b0;
    reg  [9:0] pixel_x    = 10'd0;
    reg  [9:0] pixel_y    = 10'd0;
    reg        video_on   = 1'b1;
    reg  [1:0] state      = 2'd0;
    reg        game_init  = 1'b0;
    reg        song_sel   = 1'b0;
    reg        speed_sel  = 1'b0;
    reg [31:0] time_ms    = 32'd0;
    reg        ms_tick    = 1'b0;
    reg [11:0] hit_result = 12'd0;
    reg [39:0] cur_pos    = 40'd0;

    wire [3:0] vga_r, vga_g, vga_b;
    wire [11:0] rgb = {vga_r, vga_g, vga_b};

    // 模擬時把停留時間縮短成 20 拍，方便快速驗證文字自動消失
    vga_renderer #(
        .JUDGE_HOLD_CLKS(25'd20)
    ) dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .pixel_x    (pixel_x),
        .pixel_y    (pixel_y),
        .video_on   (video_on),
        .state      (state),
        .game_init  (game_init),
        .song_sel   (song_sel),
        .speed_sel  (speed_sel),
        .time_ms    (time_ms),
        .ms_tick    (ms_tick),
        .hit_result (hit_result),
        .cur_pos    (cur_pos),
        .vga_r      (vga_r),
        .vga_g      (vga_g),
        .vga_b      (vga_b)
    );

    always #10 clk = ~clk; // 50 MHz

    integer errors = 0;

    task check_pixel;
        input [9:0]  tx;
        input [9:0]  ty;
        input        tvon;
        input [11:0] exp_rgb;
        input [8*32-1:0] label;
        begin
            pixel_x  = tx;
            pixel_y  = ty;
            video_on = tvon;
            #2;
            if (rgb !== exp_rgb) begin
                $display("FAIL [%0s] at (%0d,%0d): expected %h, got %h",
                         label, tx, ty, exp_rgb, rgb);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        // 1. 重置
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        // 2. 靜態畫面檢查（IDLE 狀態）
        check_pixel(10'd240, 10'd200, 1'b0, 12'h000, "video_on=0 black");
        check_pixel(10'd50,  10'd100, 1'b1, 12'h012, "background");
        check_pixel(10'd240, 10'd100, 1'b1, 12'h042, "lane0");
        check_pixel(10'd400, 10'd100, 1'b1, 12'h042, "lane1");
        check_pixel(10'd240, 10'd392, 1'b1, 12'hFFF, "judge_line");

        // 3. 開始曲目 0、慢速 (speed_sel = 0)
        song_sel  = 1'b0;
        speed_sel = 1'b0;
        state     = 2'd1; // PLAY
        game_init = 1'b1;
        @(negedge clk);
        game_init = 1'b0;
        repeat (100) @(negedge clk); // 等背景讀譜機讀完 18 步 (72 拍)

        // 曲目 0 慢速：time_ms=600 -> lane0(1000ms) dt=400 -> dy=100 -> y=293
        time_ms = 32'd600;
        check_pixel(10'd240, 10'd293, 1'b1, 12'h7DF, "song0 lane0 slow note");
        // 右軌 (1200ms) dt=600 -> dy=150 -> y=243
        check_pixel(10'd400, 10'd243, 1'b1, 12'hD9F, "song0 lane1 slow note");

        // 4. 切換快速 (speed_sel = 1)：dt=400 -> dy=200 -> y=193，原 y=293 變回軌道色
        speed_sel = 1'b1;
        check_pixel(10'd240, 10'd193, 1'b1, 12'h7DF, "song0 lane0 fast note");
        check_pixel(10'd240, 10'd293, 1'b1, 12'h042, "song0 lane0 disappeared");

        // 5. 打擊判定：左軌 PERFECT (3'd3, cur_pos[9:0] 0->1)
        speed_sel  = 1'b0;
        hit_result = {9'd0, 3'd3};
        cur_pos    = {30'd0, 10'd1};
        @(negedge clk);
        // PERFECT 第一個字母 'P' 左上角 (208, 444) 應為金黃色 12'hFD2
        check_pixel(10'd208, 10'd444, 1'b1, 12'hFD2, "PERFECT text");

        // 等讀譜機刷新後，原本 1000ms 那顆音符應已消失（y=293 變回軌道色）
        repeat (100) @(negedge clk);
        check_pixel(10'd240, 10'd293, 1'b1, 12'h042, "hit note disappeared");

        // 6. 右軌 GOOD (3'd2, cur_pos[19:10] 0->1)
        hit_result = {6'd0, 3'd2, 3'd0};
        cur_pos    = {20'd0, 10'd1, 10'd1};
        @(negedge clk);
        // GOOD 第一個字母 'G' 的亮點 (260, 444) 應為亮綠色 12'h6F6
        check_pixel(10'd260, 10'd444, 1'b1, 12'h6F6, "GOOD text");

        // 7. 最後一擊 MISS (3'd5) 後立刻進入 DONE 且 ms_tick=0！
        hit_result = {9'd0, 3'd5};
        cur_pos    = {20'd0, 10'd1, 10'd2};
        @(negedge clk);
        state   = 2'd2; // DONE
        ms_tick = 1'b0; // 計時器停止
        // 剛結束時 MISS 第一個字母 'M' 左上角 (256, 444) 應為亮紅色 12'hF44
        check_pixel(10'd256, 10'd444, 1'b1, 12'hF44, "MISS shown on DONE");

        // 經過 25 拍 (> JUDGE_HOLD_CLKS=20) 後，即使在 DONE 且 ms_tick=0 也必須自動消失！
        repeat (25) @(negedge clk);
        check_pixel(10'd256, 10'd444, 1'b1, 12'h012, "MISS disappeared");

        // 8. 切換到曲目 1 (song_sel = 1)，驗證新曲目左右軌音符
        state     = 2'd0; // IDLE
        @(negedge clk);
        song_sel  = 1'b1;
        speed_sel = 1'b0;
        cur_pos   = 40'd0;
        hit_result= 12'd0;
        state     = 2'd1; // PLAY
        game_init = 1'b1;
        @(negedge clk);
        game_init = 1'b0;
        repeat (100) @(negedge clk);

        // 曲目 1：lane0=2000ms, lane1=2200ms；在 time_ms=1600 時，lane0 y=293, lane1 y=243
        time_ms = 32'd1600;
        check_pixel(10'd240, 10'd293, 1'b1, 12'h7DF, "song1 lane0 note");
        check_pixel(10'd400, 10'd243, 1'b1, 12'hD9F, "song1 lane1 note");

        if (errors == 0)
            $display("PASS: all vga_renderer tests passed!");
        else
            $display("FAIL: %0d error(s) found.", errors);
        $finish;
    end
endmodule
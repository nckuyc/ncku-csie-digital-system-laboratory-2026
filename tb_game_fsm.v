`timescale 1ns/1ps

module tb_game_fsm;

    // 狀態編碼 STATUS CODE
    localparam IDLE = 2'd0;
    localparam PLAY = 2'd1;
    localparam DONE = 2'd2;

    // 測試訊號宣告
    reg        clk;       // 50 MHz
    reg        rst_n;     // Active-low
    reg        sw_song;   // SW0：選曲
    reg        sw_speed;  // SW1：下落速度
    reg        sw_start;  // SW2：開始／待機
    reg        all_done;  // 來自計分模組的 (all_lanes_done)

    wire       game_init; // 開局單週期脈衝
    wire       game_en;   // 遊戲中持續為 1
    wire       game_over; // 結束單週期脈衝
    wire       song_sel;  // 開局鎖住的曲目
    wire       speed_sel; // 開局鎖住的速度
    wire [1:0] state;     // 目前狀態

    // 甲、待測模組例化 (DUT)
    // --------------------
    game_fsm dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .sw_song   (sw_song),
        .sw_speed  (sw_speed),
        .sw_start  (sw_start),
        .all_done  (all_done),
        .game_init (game_init),
        .game_en   (game_en),
        .game_over (game_over),
        .song_sel  (song_sel),
        .speed_sel (speed_sel),
        .state     (state)
    );

    // 乙、時脈產生 (50 MHz，週期 20 ns)
    // ------------------------------
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // 丙、驗證輔助 Task
    // ----------------
    integer err_cnt = 0;

    task check(input cond, input [255:0] msg);
        begin
            if (!cond) begin
                $display("[FAIL] t=%0t: %0s", $time, msg);
                err_cnt = err_cnt + 1;
            end else begin
                $display("[PASS] t=%0t: %0s", $time, msg);
            end
        end
    endtask

    // 丁、測試情境流程
    // --------------
    initial begin
        // 初始重置
        rst_n    = 1'b0;
        sw_song  = 1'b0;
        sw_speed = 1'b0;
        sw_start = 1'b0;
        all_done = 1'b0;

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (4) @(negedge clk);

        // (a) 情境 1 & 6：正常一局 + 驗證 game_init / game_over 單週期脈衝
        $display("=== Test 1 & 6: Normal game & 1-cycle pulses ===");
        sw_song  = 1'b1;
        sw_speed = 1'b1;
        sw_start = 1'b1;

        // 2 拍同步 (s1, s2) + 1 拍狀態更新 = 第 3 個 posedge 後進入 PLAY
        repeat (3) @(posedge clk); #1;
        check(state == PLAY && game_en == 1'b1 && game_init == 1'b1 &&
              song_sel == 1'b1 && speed_sel == 1'b1,
              "Entered PLAY with game_init=1 and latched SW0/SW1");

        @(posedge clk); #1;
        check(game_init == 1'b0 && game_en == 1'b1,
              "game_init lasts exactly 1 clock cycle");

        // (b) 情境 2：遊戲中撥 SW0，曲目不變 + 整首打完進入 DONE
        $display("=== Test 2: Toggle SW0 mid-game ===");
        @(negedge clk);
        sw_song  = 1'b0;
        sw_speed = 1'b0;
        repeat (4) @(posedge clk); #1;
        check(song_sel == 1'b1 && speed_sel == 1'b1,
              "song_sel and speed_sel remain locked during PLAY");

        // 模擬整首打完
        @(negedge clk);
        all_done = 1'b1;
        @(posedge clk); #1;
        check(state == DONE && game_en == 1'b0 && game_over == 1'b1,
              "Entered DONE with game_over=1");

        @(posedge clk); #1;
        check(game_over == 1'b0 && state == DONE,
              "game_over lasts exactly 1 clock cycle");

        // 在 DONE 撥下 SW2 回 IDLE
        @(negedge clk);
        sw_start = 1'b0;
        all_done = 1'b0;
        repeat (3) @(posedge clk); #1;
        check(state == IDLE, "DONE -> IDLE when SW2 flipped to 0");

        // (c) 情境 3：遊戲中撥下 SW2，中途放棄回 IDLE
        $display("=== Test 3: Abort mid-game ===");
        @(negedge clk);
        sw_start = 1'b1;
        repeat (3) @(posedge clk); #1;
        check(state == PLAY && game_en == 1'b1, "Entered PLAY for abort test");

        @(negedge clk);
        sw_start = 1'b0;
        repeat (3) @(posedge clk); #1;
        check(state == IDLE && game_en == 1'b0 && game_over == 1'b0,
              "Mid-game SW2=0 returns to IDLE without game_over");

        // (d) 結果總結
        if (err_cnt == 0)
            $display("ALL TESTS PASSED!");
        else
            $display("FAILED with %0d error(s).", err_cnt);

        $finish;
    end

endmodule

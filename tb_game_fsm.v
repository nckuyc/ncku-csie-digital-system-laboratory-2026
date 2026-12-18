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

endmodule

module game_fsm (
    input  wire       clk,       // 50 MHz
    input  wire       rst_n,     // Active-low
    input  wire       sw_song,   // SW0：選曲
    input  wire       sw_speed,  // SW1：下落速度
    input  wire       sw_start,  // SW2：開始／待機
    input  wire       all_done,  // 來自計分模組的 (all_lanes_done)
    output reg        game_init, // 開局單週期脈衝
    output reg        game_en,   // 遊戲中持續為 1
    output reg        game_over, // 結束單週期脈衝
    output reg        song_sel,  // 開局鎖住的曲目
    output reg        speed_sel, // 開局鎖住的速度
    output reg  [1:0] state      // 目前狀態（Debugging provide to VGA & LED）
);

    // 狀態編碼 STATUS CODE
    localparam IDLE = 2'd0;
    localparam PLAY = 2'd1;
    localparam DONE = 2'd2;

    reg [1:0] next_state;

endmodule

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

    // 甲、外部開關兩級同步器
    // ------------------
    reg sw_song_s1,  sw_song_s2;
    reg sw_speed_s1, sw_speed_s2;
    reg sw_start_s1, sw_start_s2;
    reg sw_start_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_song_s1  <= 1'b0;
            sw_song_s2  <= 1'b0;
            sw_speed_s1 <= 1'b0;
            sw_speed_s2 <= 1'b0;
            sw_start_s1 <= 1'b1;
            sw_start_s2 <= 1'b1;
            sw_start_d  <= 1'b1;
        end else begin
            sw_song_s1  <= sw_song;
            sw_song_s2  <= sw_song_s1;
            sw_speed_s1 <= sw_speed;
            sw_speed_s2 <= sw_speed_s1;
            sw_start_s1 <= sw_start;
            sw_start_s2 <= sw_start_s1;
            sw_start_d  <= sw_start_s2;
        end
    end

    wire sw_start_rise =  sw_start_s2 & ~sw_start_d; // 撥上去 (0 -> 1)
    wire sw_start_fall = ~sw_start_s2 &  sw_start_d; // 撥下來 (1 -> 0)

    // 乙、All done 上升緣檢測
    // ---------------------
    reg all_done_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            all_done_d <= 1'b0;
        else
            all_done_d <= all_done;
    end

    wire all_done_rise = all_done & ~all_done_d;

    // 丙、三段 FSM
    // -----------

    // (a) 狀態暫存
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    // (b) 次態邏輯
    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                if (sw_start_rise)
                    next_state = PLAY;
            end

            PLAY: begin
                if (sw_start_fall)
                    next_state = IDLE;      // 中途放棄
                else if (all_done_rise)
                    next_state = DONE;      // 整首打完
            end

            DONE: begin
                if (sw_start_fall)
                    next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

    // (c) 暫存輸出
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            game_init <= 1'b0;
            game_en   <= 1'b0;
            game_over <= 1'b0;
            song_sel  <= 1'b0;
            speed_sel <= 1'b0;
        end else begin
            // 預設脈衝拉回 0，確保只維持一個時脈週期
            game_init <= 1'b0;
            game_over <= 1'b0;

            // game_en 與進入 PLAY 的那一拍完全對齊
            game_en   <= (next_state == PLAY);

            // IDLE -> PLAY：鎖住曲目與速度，並送出開局脈衝
            if (state == IDLE && next_state == PLAY) begin
                game_init <= 1'b1;
                song_sel  <= sw_song_s2;
                speed_sel <= sw_speed_s2;
            end

            // PLAY -> DONE：送出結束脈衝
            if (state == PLAY && next_state == DONE) begin
                game_over <= 1'b1;
            end
        end
    end

endmodule

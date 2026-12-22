module Top (
    input  wire       MAX10_CLK1_50,
    input  wire [9:0] SW,
    input  wire [1:0] KEY,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output wire [3:0] VGA_R, VGA_G, VGA_B,
    output wire       VGA_HS, VGA_VS
);

    // 甲、系統訊號
    // ------------------
    wire clk   = MAX10_CLK1_50;
    wire rst_n = ~SW[9];  // SW9 撥高重置
    wire mode  = 1'b0;    // 雙軌

    // 乙、遊戲流程及時間軸
    // ------------------
    wire        all_done;
    wire        game_init, game_en, game_over;
    wire        song_sel, speed_sel;
    wire [1:0]  state;
    wire [31:0] time_ms;
    wire        tick_ms;  // 每毫秒有效一拍

    game_fsm u_game_fsm (
        .clk            (clk),
        .rst_n          (rst_n),
        .sw_song        (SW[0]),
        .sw_speed       (SW[1]),
        .sw_start       (SW[2]),
        .all_done       (all_done),
        .game_init      (game_init),
        .game_en        (game_en),
        .game_over      (game_over),
        .song_sel       (song_sel),
        .speed_sel      (speed_sel),
        .state          (state)
    );

    game_timer u_game_timer (
        .clk            (clk),
        .rst_n          (rst_n),
        .clear          (game_init),
        .run            (game_en),
        .time_ms        (time_ms),
        .ms_tick        (tick_ms)
    );

    // 丙、按鍵及打擊判定
    // ------------------
    wire [3:0]  hit_event;  // 低兩位對應左右軌
    wire [11:0] hit_result;
    wire [39:0] cur_pos;

    button_detect u_button_detect (
        .f_clk          (clk),
        .clk            (tick_ms),
        .rst            (rst_n),
        .game_init      (game_init),
        .game_en        (game_en),
        .button         ({2'b00, ~KEY}),
        .mode           (mode),
        .hit_event      (hit_event)
    );

    hit_judge u_hit_judge (
        .f_clk          (clk),
        .clk            (tick_ms),
        .rst            (rst_n),
        .game_init      (game_init),
        .game_en        (game_en),
        .mode           (mode),
        .sheet          (song_sel),
        .hit_event      (hit_event),
        .hit_tim        (time_ms),
        .hit_result     (hit_result),
        .cur_pos        (cur_pos)
    );

    // 丁、計分及板上顯示
    // ------------------
    score_display_top u_score_display_top (
        .f_clk          (clk),
        .rst            (rst_n),
        .mode           (mode),
        .game_init      (game_init),
        .game_en        (game_en),
        .game_over      (game_over),
        .hit_result     (hit_result),
        .cur_pos        (cur_pos),
        .all_lanes_done (all_done),
        .hex0           (HEX0),
        .hex1           (HEX1),
        .hex2           (HEX2),
        .hex3           (HEX3),
        .hex4           (HEX4),
        .hex5           (HEX5),
        .ledr           (LEDR)
    );

    // 戊、VGA
    // ------------------
    wire [9:0] pixel_x, pixel_y;
    wire       video_on;

    vga_timing u_vga_timing (
        .clk            (clk),
        .rst_n          (rst_n),
        .pixel_x        (pixel_x),
        .pixel_y        (pixel_y),
        .video_on       (video_on),
        .hsync          (VGA_HS),
        .vsync          (VGA_VS)
    );

    vga_renderer u_vga_renderer (
        .clk            (clk),
        .rst_n          (rst_n),
        .pixel_x        (pixel_x),
        .pixel_y        (pixel_y),
        .video_on       (video_on),
        .state          (state),
        .game_init      (game_init),
        .song_sel       (song_sel),
        .speed_sel      (speed_sel),
        .time_ms        (time_ms),
        .ms_tick        (tick_ms),
        .hit_result     (hit_result),
        .cur_pos        (cur_pos),
        .vga_r          (VGA_R),
        .vga_g          (VGA_G),
        .vga_b          (VGA_B)
    );
endmodule

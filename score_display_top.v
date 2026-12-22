module score_display_top #(
    parameter [19:0] PERFECT_SCORE = 20'd100,
    parameter [19:0] GOOD_SCORE = 20'd50,
    parameter [19:0] MAX_SCORE = 20'd999999,
    parameter [11:0] MAX_COMBO = 12'd4095,
    parameter [11:0] COMBO_PER_LED = 12'd1
)(
    input wire f_clk,
    input wire rst,
    input wire game_init,
    input wire game_en,
    input wire game_over,
    input wire mode,
    input wire [11:0] hit_result,
    input wire [39:0] cur_pos,
    output wire [19:0] score,
    output wire [11:0] combo,
    output wire [19:0] final_score,
    output wire [19:0] highest_score,
    output wire is_new_record,
    output wire all_lanes_done,
    output wire [6:0] hex0,
    output wire [6:0] hex1,
    output wire [6:0] hex2,
    output wire [6:0] hex3,
    output wire [6:0] hex4,
    output wire [6:0] hex5,
    output wire [9:0] ledr
);
    wire lane0_done;
    wire lane1_done;
    wire lane2_done;
    wire lane3_done;

    assign lane0_done = (hit_result[2:0] == 3'd6);
    assign lane1_done = (hit_result[5:3] == 3'd6);
    assign lane2_done = (hit_result[8:6] == 3'd6);
    assign lane3_done = (hit_result[11:9] == 3'd6);
    assign all_lanes_done = mode ? (lane0_done && lane1_done && lane2_done && lane3_done)
        : (lane0_done && lane1_done);

    score_combo #(
        .PERFECT_SCORE(PERFECT_SCORE),
        .GOOD_SCORE(GOOD_SCORE),
        .MAX_SCORE(MAX_SCORE),
        .MAX_COMBO(MAX_COMBO)
    ) u_score_combo (
        .f_clk(f_clk),
        .rst(rst),
        .game_init(game_init),
        .game_en(game_en),
        .mode(mode),
        .hit_result(hit_result),
        .cur_pos(cur_pos),
        .score(score),
        .combo(combo)
    );

    score_settlement u_score_settlement (
        .f_clk(f_clk),
        .rst(rst),
        .game_init(game_init),
        .game_over(game_over),
        .score(score),
        .final_score(final_score),
        .highest_score(highest_score),
        .is_new_record(is_new_record)
    );

    seg7_display u_seg7_display (
        .f_clk(f_clk),
        .rst(rst),
        .score(score),
        .hex0(hex0),
        .hex1(hex1),
        .hex2(hex2),
        .hex3(hex3),
        .hex4(hex4),
        .hex5(hex5)
    );

    led_combo_display #(
        .COMBO_PER_LED(COMBO_PER_LED)
    ) u_led_combo_display (
        .combo(combo),
        .ledr(ledr)
    );
endmodule

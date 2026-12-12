//對接 hit_judge.v 的 hit_result[11:0]、cur_pos[47:0]、mode
module score_combo #(
    parameter [19:0] PERFECT_SCORE = 20'd100,
    parameter [19:0] GOOD_SCORE = 20'd50,
    parameter [19:0] MAX_SCORE = 20'd999999,
    parameter [11:0] MAX_COMBO = 12'd4095
)(
    input wire f_clk,
    input wire rst,// 輸入：非同步低電位重置訊號（0=重置）
    input wire game_init,
    input wire game_en,
    input wire mode,
    input wire [11:0] hit_result,
    input wire [47:0] cur_pos,
    output reg [19:0] score,
    output reg [11:0] combo

    localparam [2:0] RES_NONE = 3'd0;
    localparam [2:0] RES_MISS_EARLY = 3'd1;
    localparam [2:0] RES_GOOD_EARLY = 3'd2;
    localparam [2:0] RES_PERFECT = 3'd3;
    localparam [2:0] RES_GOOD_LATE = 3'd4;
    localparam [2:0] RES_MISS_LATE = 3'd5;
    localparam [2:0] RES_FINISH = 3'd6;

    reg [47:0] prev_cur_pos;
    wire [3:0] lane_active;
    wire [2:0] res0;
    wire [2:0] res1;
    wire [2:0] res2;
    wire [2:0] res3;
    wire [11:0] pos0;
    wire [11:0] pos1;
    wire [11:0] pos2;
    wire [11:0] pos3;
    wire [11:0] prev_pos0;
    wire [11:0] prev_pos1;
    wire [11:0] prev_pos2;
    wire [11:0] prev_pos3;
    wire [3:0] lane_event;
    wire [3:0] is_perfect;
    wire [3:0] is_good;
    wire [3:0] is_miss;
    wire [19:0] add0;
    wire [19:0] add1;
    wire [19:0] add2;
    wire [19:0] add3;
    wire [21:0] total_add;
    wire [21:0] next_score_raw;
    wire [2:0] hit_cnt;
    wire any_miss;
    wire [12:0] next_combo_raw;
)


    // 雙軌模式僅啟用第 0~1 軌，四軌模式全部 4 軌皆啟用
    assign lane_active = {mode, mode, 1'b1, 1'b1};

    // 擷取各軌的 3-bit 判定結果
    assign res0 = hit_result[2:0];
    assign res1 = hit_result[5:3];
    assign res2 = hit_result[8:6];
    assign res3 = hit_result[11:9];

    // 擷取各軌目前的音符索引
    assign pos0 = cur_pos[11:0];
    assign pos1 = cur_pos[23:12];
    assign pos2 = cur_pos[35:24];
    assign pos3 = cur_pos[47:36];

    // 擷取各軌上一拍的音符索引
    assign prev_pos0 = prev_cur_pos[11:0];
    assign prev_pos1 = prev_cur_pos[23:12];
    assign prev_pos2 = prev_cur_pos[35:24];
    assign prev_pos3 = prev_cur_pos[47:36];

    // 第 x 軌啟用且索引遞增時，代表剛完成一顆音符判定（僅維持 1 拍）
    assign lane_event[0] = lane_active[0] && (pos0 > prev_pos0);
    assign lane_event[1] = lane_active[1] && (pos1 > prev_pos1);
    assign lane_event[2] = lane_active[2] && (pos2 > prev_pos2);
    assign lane_event[3] = lane_active[3] && (pos3 > prev_pos3);

    // 判斷各軌是否為何種有效的命中
    assign is_perfect[0] = lane_event[0] && (res0 == RES_PERFECT);
    assign is_perfect[1] = lane_event[1] && (res1 == RES_PERFECT);
    assign is_perfect[2] = lane_event[2] && (res2 == RES_PERFECT);
    assign is_perfect[3] = lane_event[3] && (res3 == RES_PERFECT);
    assign is_good[0] = lane_event[0] && ((res0 == RES_GOOD_EARLY) || (res0 == RES_GOOD_LATE));
    assign is_good[1] = lane_event[1] && ((res1 == RES_GOOD_EARLY) || (res1 == RES_GOOD_LATE));
    assign is_good[2] = lane_event[2] && ((res2 == RES_GOOD_EARLY) || (res2 == RES_GOOD_LATE));
    assign is_good[3] = lane_event[3] && ((res3 == RES_GOOD_EARLY) || (res3 == RES_GOOD_LATE));
    assign is_miss[0] = lane_event[0] && ((res0 == RES_MISS_EARLY) || (res0 == RES_MISS_LATE));
    assign is_miss[1] = lane_event[1] && ((res1 == RES_MISS_EARLY) || (res1 == RES_MISS_LATE));
    assign is_miss[2] = lane_event[2] && ((res2 == RES_MISS_EARLY) || (res2 == RES_MISS_LATE));
    assign is_miss[3] = lane_event[3] && ((res3 == RES_MISS_EARLY) || (res3 == RES_MISS_LATE));

    // 計算各軌的本拍加分
    assign add0 = is_perfect[0] ? PERFECT_SCORE : (is_good[0] ? GOOD_SCORE : 20'd0);
    assign add1 = is_perfect[1] ? PERFECT_SCORE : (is_good[1] ? GOOD_SCORE : 20'd0);
    assign add2 = is_perfect[2] ? PERFECT_SCORE : (is_good[2] ? GOOD_SCORE : 20'd0);
    assign add3 = is_perfect[3] ? PERFECT_SCORE : (is_good[3] ? GOOD_SCORE : 20'd0);
    assign total_add = {2'd0, add0} + {2'd0, add1} + {2'd0, add2} + {2'd0, add3};
    assign next_score_raw = {2'd0, score} + total_add;
    assign hit_cnt = {2'd0, (is_perfect[0] | is_good[0])}
                    + {2'd0, (is_perfect[1] | is_good[1])}
                    + {2'd0, (is_perfect[2] | is_good[2])}
                    + {2'd0, (is_perfect[3] | is_good[3])};
    assign any_miss = |is_miss;
    assign next_combo_raw = {1'b0, combo} + {10'd0, hit_cnt};
    // ------------------------------------------------------------------------ // 更新分數、連擊與前一拍索引分隔線
    always @(posedge f_clk or negedge rst) begin
        if (!rst) begin
            score <= 20'd0;
            combo <= 12'd0;
            prev_cur_pos <= 48'd0;
        end
        else if (game_init) begin
            score <= 20'd0;
            combo <= 12'd0;
            prev_cur_pos <= cur_pos;
        end
        else begin
            prev_cur_pos <= cur_pos;
            if (game_en) begin
                if (next_score_raw > {2'd0, MAX_SCORE}) begin
                    score <= MAX_SCORE;
                end
                else begin
                    score <= next_score_raw[19:0];
                end
                if (any_miss) begin
                    combo <= 12'd0;
                end
                else if (hit_cnt != 3'd0) begin
                    if (next_combo_raw > {1'b0, MAX_COMBO}) begin
                        combo <= MAX_COMBO;
                    end
                    else begin
                        combo <= next_combo_raw[11:0];
                    end
                end
            end
        end
    end
endmodule

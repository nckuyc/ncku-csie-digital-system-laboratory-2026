module vga_renderer #(
    parameter [24:0] JUDGE_HOLD_CLKS = 25'd20_000_000  // 50 MHz 下 400 ms
)(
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

    // 1. 狀態與音符常數
    localparam [1:0]  STATE_PLAY     = 2'd1;
    localparam integer MAX_NOTES     = 8;
    localparam [9:0]  JUDGE_CENTER_Y = 10'd393;
    localparam [9:0]  NOTE_HALF_H    = 10'd8;
    localparam [9:0]  NOTE0_L        = 10'd196;
    localparam [9:0]  NOTE0_R        = 10'd284;
    localparam [9:0]  NOTE1_L        = 10'd356;
    localparam [9:0]  NOTE1_R        = 10'd444;
    localparam [11:0] COLOR_NOTE0    = 12'h7DF;
    localparam [11:0] COLOR_NOTE1    = 12'hD9F;

    // 2. 切出左右軌目前的音符編號（每軌 10 bit）
    wire [9:0] lane0_cur = cur_pos[9:0];
    wire [9:0] lane1_cur = cur_pos[19:10];

    // 3. 暫存兩軌總數、接下來 8 顆音符的目標時間與有效旗標
    reg [9:0]  lane0_len, lane1_len;
    reg [31:0] lane0_time  [0:MAX_NOTES-1];
    reg [31:0] lane1_time  [0:MAX_NOTES-1];
    reg [MAX_NOTES-1:0] lane0_valid;
    reg [MAX_NOTES-1:0] lane1_valid;

    // 4. 連接譜面 ROM IP
    reg  [13:0] rom_addr;
    wire [31:0] rom_q;

    chart_rom_ip u_vga_rom (
        .clock   (clk),
        .address (rom_addr),
        .q       (rom_q)
    );

    // 5. 背景讀譜機的計數器與索引計算
    reg  [4:0] load_step;
    reg  [1:0] load_wait;
    integer    m;

    wire [4:0] step_m2  = load_step - 5'd2;
    wire [4:0] step_m10 = load_step - 5'd10;
    wire [2:0] k0       = step_m2[2:0];
    wire [2:0] k1       = step_m10[2:0];
    wire [10:0] idx0    = {1'b0, lane0_cur} + {8'd0, k0};
    wire [10:0] idx1    = {1'b0, lane1_cur} + {8'd0, k1};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            load_step   <= 5'd0;
            load_wait   <= 2'd0;
            rom_addr    <= 14'd0;
            lane0_len   <= 10'd0;
            lane1_len   <= 10'd0;
            lane0_valid <= {MAX_NOTES{1'b0}};
            lane1_valid <= {MAX_NOTES{1'b0}};
            for (m = 0; m < MAX_NOTES; m = m + 1) begin
                lane0_time[m] <= 32'd0;
                lane1_time[m] <= 32'd0;
            end
        end else if (game_init) begin
            load_step   <= 5'd0;
            load_wait   <= 2'd0;
            lane0_valid <= {MAX_NOTES{1'b0}};
            lane1_valid <= {MAX_NOTES{1'b0}};
        end else begin
            if (load_wait == 2'd0) begin
                // 階段 0：依 load_step 送出 14-bit ROM 位址
                if (load_step == 5'd0) begin
                    rom_addr <= {song_sel, 3'd0, 10'd1023};
                end else if (load_step == 5'd1) begin
                    rom_addr <= {song_sel, 3'd1, 10'd1023};
                end else if (load_step >= 5'd2 && load_step <= 5'd9) begin
                    rom_addr <= {song_sel, 3'd0, idx0[9:0]};
                end else begin
                    rom_addr <= {song_sel, 3'd1, idx1[9:0]};
                end
                load_wait <= 2'd1;
            end else if (load_wait == 2'd3) begin
                // 階段 3：ROM 資料已穩定，把 rom_q 存進對應暫存器
                if (load_step == 5'd0) begin
                    lane0_len <= rom_q[9:0];
                end else if (load_step == 5'd1) begin
                    lane1_len <= rom_q[9:0];
                end else if (load_step >= 5'd2 && load_step <= 5'd9) begin
                    if (idx0 < {1'b0, lane0_len}) begin
                        lane0_time[k0]  <= rom_q;
                        lane0_valid[k0] <= 1'b1;
                    end else begin
                        lane0_valid[k0] <= 1'b0;
                    end
                end else begin
                    if (idx1 < {1'b0, lane1_len}) begin
                        lane1_time[k1]  <= rom_q;
                        lane1_valid[k1] <= 1'b1;
                    end else begin
                        lane1_valid[k1] <= 1'b0;
                    end
                end

                load_wait <= 2'd0;
                if (load_step == 5'd17)
                    load_step <= 5'd0;
                else
                    load_step <= load_step + 5'd1;
            end else begin
                // 階段 1、2：等待 ROM 讀出
                load_wait <= load_wait + 2'd1;
            end
        end
    end

    wire in_lane_y = (pixel_y >= LANE_TOP) && (pixel_y < LANE_BOTTOM);
    wire in_lane0  = in_lane_y && (pixel_x >= LANE0_L) && (pixel_x < LANE0_R);
    wire in_lane1  = in_lane_y && (pixel_x >= LANE1_L) && (pixel_x < LANE1_R);
    wire in_judge_line = (pixel_y >= JUDGE_TOP) && (pixel_y < JUDGE_BOTTOM) && (pixel_x >= LANE0_L) && (pixel_x < LANE1_R);

    // 6. 音符下落座標計算與命中像素判斷
    localparam [31:0] MAX_DY_UP   = 32'd353; // JUDGE_CENTER_Y(393) - LANE_TOP(40)
    localparam [31:0] MAX_DY_DOWN = 32'd47;  // LANE_BOTTOM(440) - JUDGE_CENTER_Y(393)

    wire in_note0_x = (pixel_x >= NOTE0_L) && (pixel_x < NOTE0_R);
    wire in_note1_x = (pixel_x >= NOTE1_L) && (pixel_x < NOTE1_R);

    reg        in_note0, in_note1;
    reg [31:0] dt, dy;
    reg [9:0]  note_y;
    reg        note_vis;
    integer    n;

    always @(*) begin
        in_note0 = 1'b0;
        in_note1 = 1'b0;
        dt       = 32'd0;
        dy       = 32'd0;
        note_y   = 10'd0;
        note_vis = 1'b0;

        // 只在遊戲進行中（STATE_PLAY）且 Y 在軌道範圍內才畫音符
        if (state == STATE_PLAY && in_lane_y) begin
            // 檢查左軌的 8 顆音符
            if (in_note0_x) begin
                for (n = 0; n < MAX_NOTES; n = n + 1) begin
                    if (lane0_valid[n]) begin
                        note_vis = 1'b0;
                        note_y   = 10'd0;
                        if (lane0_time[n] >= time_ms) begin
                            // 音符還沒到判定線：畫在判定線上方
                            dt = lane0_time[n] - time_ms;
                            dy = speed_sel ? (dt >> 1) : (dt >> 2);
                            if (dy <= MAX_DY_UP) begin
                                note_y   = JUDGE_CENTER_Y - dy[9:0];
                                note_vis = 1'b1;
                            end
                        end else begin
                            // 音符剛過判定線（還沒被判 Miss）：畫在判定線下方一點點
                            dt = time_ms - lane0_time[n];
                            dy = speed_sel ? (dt >> 1) : (dt >> 2);
                            if (dy <= MAX_DY_DOWN) begin
                                note_y   = JUDGE_CENTER_Y + dy[9:0];
                                note_vis = 1'b1;
                            end
                        end

                        if (note_vis &&
                            (pixel_y >= note_y - NOTE_HALF_H) &&
                            (pixel_y <  note_y + NOTE_HALF_H)) begin
                            in_note0 = 1'b1;
                        end
                    end
                end
            end else if (in_note1_x) begin
                for (n = 0; n < MAX_NOTES; n = n + 1) begin
                    if (lane1_valid[n]) begin
                        note_vis = 1'b0;
                        note_y   = 10'd0;
                        if (lane1_time[n] >= time_ms) begin
                            // 音符還沒到判定線：畫在判定線上方
                            dt = lane1_time[n] - time_ms;
                            dy = speed_sel ? (dt >> 1) : (dt >> 2);
                            if (dy <= MAX_DY_UP) begin
                                note_y   = JUDGE_CENTER_Y - dy[9:0];
                                note_vis = 1'b1;
                            end
                        end else begin
                            // 音符剛過判定線（還沒被判 Miss）：畫在判定線下方一點點
                            dt = time_ms - lane1_time[n];
                            dy = speed_sel ? (dt >> 1) : (dt >> 2);
                            if (dy <= MAX_DY_DOWN) begin
                                note_y   = JUDGE_CENTER_Y + dy[9:0];
                                note_vis = 1'b1;
                            end
                        end

                        if (note_vis &&
                            (pixel_y >= note_y - NOTE_HALF_H) &&
                            (pixel_y <  note_y + NOTE_HALF_H)) begin
                            in_note1 = 1'b1;
                        end
                    end
                end
            end
        end
    end

    // 7. 打擊判定鎖存與 400 ms 停留計時器（直接用 50 MHz clk 倒數，DONE 時也能正常消失）
    localparam [1:0] J_NONE    = 2'd0;
    localparam [1:0] J_PERFECT = 2'd1;
    localparam [1:0] J_GOOD    = 2'd2;
    localparam [1:0] J_MISS    = 2'd3;

    wire [2:0] res0 = hit_result[2:0];
    wire [2:0] res1 = hit_result[5:3];

    reg [9:0]  prev_lane0_cur, prev_lane1_cur;
    reg [1:0]  judge_type;
    reg [24:0] judge_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prev_lane0_cur <= 10'd0;
            prev_lane1_cur <= 10'd0;
            judge_type     <= J_NONE;
            judge_cnt      <= 25'd0;
        end else if (game_init || state == 2'd0) begin
            // 開局或待機狀態：同步索引並清除畫面提示字
            prev_lane0_cur <= lane0_cur;
            prev_lane1_cur <= lane1_cur;
            judge_type     <= J_NONE;
            judge_cnt      <= 25'd0;
        end else begin
            prev_lane0_cur <= lane0_cur;
            prev_lane1_cur <= lane1_cur;

            if (lane0_cur > prev_lane0_cur) begin
                if (res0 == 3'd3) begin
                    judge_type <= J_PERFECT;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end else if (res0 == 3'd2 || res0 == 3'd4) begin
                    judge_type <= J_GOOD;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end else if (res0 == 3'd1 || res0 == 3'd5) begin
                    judge_type <= J_MISS;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end
            end else if (lane1_cur > prev_lane1_cur) begin
                if (res1 == 3'd3) begin
                    judge_type <= J_PERFECT;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end else if (res1 == 3'd2 || res1 == 3'd4) begin
                    judge_type <= J_GOOD;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end else if (res1 == 3'd1 || res1 == 3'd5) begin
                    judge_type <= J_MISS;
                    judge_cnt  <= JUDGE_HOLD_CLKS;
                end
            end else if (judge_cnt > 25'd0) begin
                // 不管在 PLAY 或 DONE，每個 clk 都會倒數，到 0 就清除文字！
                if (judge_cnt == 25'd1) begin
                    judge_cnt  <= 25'd0;
                    judge_type <= J_NONE;
                end else begin
                    judge_cnt  <= judge_cnt - 25'd1;
                end
            end
        end
    end

    // 8. 打擊判定文字（8x8 點陣字放大 4 倍 -> 每字 32x32 px，置中於軌道下方）
    localparam [9:0] TEXT_TOP    = 10'd444;
    localparam [9:0] TEXT_BOTTOM = 10'd476;
    localparam [9:0] TEXT_L_7    = 10'd208; // PERFECT (7字 = 224px, 320-112=208)
    localparam [9:0] TEXT_R_7    = 10'd432;
    localparam [9:0] TEXT_L_4    = 10'd256; // GOOD / MISS (4字 = 128px, 320-64=256)
    localparam [9:0] TEXT_R_4    = 10'd384;

    localparam [11:0] COLOR_PERFECT = 12'hFD2; // 金黃色
    localparam [11:0] COLOR_GOOD    = 12'h6F6; // 亮綠色
    localparam [11:0] COLOR_MISS    = 12'hF44; // 亮紅色

    // 12 個用到的字母代號
    localparam [3:0] CH_NONE = 4'd0,
                     CH_P    = 4'd1,  CH_E = 4'd2,  CH_R = 4'd3,  CH_F = 4'd4,
                     CH_C    = 4'd5,  CH_T = 4'd6,  CH_G = 4'd7,  CH_O = 4'd8,
                     CH_D    = 4'd9,  CH_M = 4'd10, CH_I = 4'd11, CH_S = 4'd12;

    wire       in_text_y   = (pixel_y >= TEXT_TOP) && (pixel_y < TEXT_BOTTOM);
    wire [9:0] text_l      = (judge_type == J_PERFECT) ? TEXT_L_7 : TEXT_L_4;
    wire [9:0] text_r      = (judge_type == J_PERFECT) ? TEXT_R_7 : TEXT_R_4;
    wire       in_text_box = (judge_type != J_NONE) && in_text_y &&
                             (pixel_x >= text_l) && (pixel_x < text_r);

    wire [9:0] rel_x    = pixel_x - text_l;
    wire [9:0] rel_y    = pixel_y - TEXT_TOP;
    wire [2:0] char_idx = rel_x[7:5]; // 第幾個字 (0~6)
    wire [2:0] char_col = rel_x[4:2]; // 字內第幾欄 (0~7)
    wire [2:0] char_row = rel_y[4:2]; // 字內第幾列 (0~7)

    // 依 judge_type 與 char_idx 決定目前要查哪一個字母
    reg [3:0] char_code;
    always @(*) begin
        char_code = CH_NONE;
        if (judge_type == J_PERFECT) begin
            case (char_idx)
                3'd0: char_code = CH_P;
                3'd1: char_code = CH_E;
                3'd2: char_code = CH_R;
                3'd3: char_code = CH_F;
                3'd4: char_code = CH_E;
                3'd5: char_code = CH_C;
                3'd6: char_code = CH_T;
                default: char_code = CH_NONE;
            endcase
        end else if (judge_type == J_GOOD) begin
            case (char_idx)
                3'd0: char_code = CH_G;
                3'd1: char_code = CH_O;
                3'd2: char_code = CH_O;
                3'd3: char_code = CH_D;
                default: char_code = CH_NONE;
            endcase
        end else if (judge_type == J_MISS) begin
            case (char_idx)
                3'd0: char_code = CH_M;
                3'd1: char_code = CH_I;
                3'd2: char_code = CH_S;
                3'd3: char_code = CH_S;
                default: char_code = CH_NONE;
            endcase
        end
    end

    reg [7:0] font_row;
    always @(*) begin
        font_row = 8'b00000000;
        case (char_code)
            CH_P: case (char_row)
                3'd0: font_row = 8'b11111100;
                3'd1: font_row = 8'b11000110;
                3'd2: font_row = 8'b11000110;
                3'd3: font_row = 8'b11111100;
                3'd4: font_row = 8'b11000000;
                3'd5: font_row = 8'b11000000;
                3'd6: font_row = 8'b11000000;
                default: font_row = 8'b00000000;
            endcase
            CH_E: case (char_row)
                3'd0: font_row = 8'b11111110;
                3'd1: font_row = 8'b11000000;
                3'd2: font_row = 8'b11000000;
                3'd3: font_row = 8'b11111100;
                3'd4: font_row = 8'b11000000;
                3'd5: font_row = 8'b11000000;
                3'd6: font_row = 8'b11111110;
                default: font_row = 8'b00000000;
            endcase
            CH_R: case (char_row)
                3'd0: font_row = 8'b11111100;
                3'd1: font_row = 8'b11000110;
                3'd2: font_row = 8'b11000110;
                3'd3: font_row = 8'b11111100;
                3'd4: font_row = 8'b11011000;
                3'd5: font_row = 8'b11001100;
                3'd6: font_row = 8'b11000110;
                default: font_row = 8'b00000000;
            endcase
            CH_F: case (char_row)
                3'd0: font_row = 8'b11111110;
                3'd1: font_row = 8'b11000000;
                3'd2: font_row = 8'b11000000;
                3'd3: font_row = 8'b11111100;
                3'd4: font_row = 8'b11000000;
                3'd5: font_row = 8'b11000000;
                3'd6: font_row = 8'b11000000;
                default: font_row = 8'b00000000;
            endcase
            CH_C: case (char_row)
                3'd0: font_row = 8'b01111100;
                3'd1: font_row = 8'b11000110;
                3'd2: font_row = 8'b11000000;
                3'd3: font_row = 8'b11000000;
                3'd4: font_row = 8'b11000000;
                3'd5: font_row = 8'b11000110;
                3'd6: font_row = 8'b01111100;
                default: font_row = 8'b00000000;
            endcase
            CH_T: case (char_row)
                3'd0: font_row = 8'b11111110;
                3'd1, 3'd2, 3'd3, 3'd4, 3'd5, 3'd6: font_row = 8'b00111000;
                default: font_row = 8'b00000000;
            endcase
            CH_G: case (char_row)
                3'd0: font_row = 8'b01111100;
                3'd1: font_row = 8'b11000110;
                3'd2: font_row = 8'b11000000;
                3'd3: font_row = 8'b11001110;
                3'd4: font_row = 8'b11000110;
                3'd5: font_row = 8'b11000110;
                3'd6: font_row = 8'b01111100;
                default: font_row = 8'b00000000;
            endcase
            CH_O: case (char_row)
                3'd0: font_row = 8'b01111100;
                3'd1, 3'd2, 3'd3, 3'd4, 3'd5: font_row = 8'b11000110;
                3'd6: font_row = 8'b01111100;
                default: font_row = 8'b00000000;
            endcase
            CH_D: case (char_row)
                3'd0: font_row = 8'b11111000;
                3'd1: font_row = 8'b11001100;
                3'd2: font_row = 8'b11000110;
                3'd3: font_row = 8'b11000110;
                3'd4: font_row = 8'b11000110;
                3'd5: font_row = 8'b11001100;
                3'd6: font_row = 8'b11111000;
                default: font_row = 8'b00000000;
            endcase
            CH_M: case (char_row)
                3'd0: font_row = 8'b11000110;
                3'd1: font_row = 8'b11101110;
                3'd2: font_row = 8'b11111110;
                3'd3: font_row = 8'b11010110;
                3'd4: font_row = 8'b11000110;
                3'd5: font_row = 8'b11000110;
                3'd6: font_row = 8'b11000110;
                default: font_row = 8'b00000000;
            endcase
            CH_I: case (char_row)
                3'd0: font_row = 8'b01111100;
                3'd1, 3'd2, 3'd3, 3'd4, 3'd5: font_row = 8'b00111000;
                3'd6: font_row = 8'b01111100;
                default: font_row = 8'b00000000;
            endcase
            CH_S: case (char_row)
                3'd0: font_row = 8'b01111100;
                3'd1: font_row = 8'b11000110;
                3'd2: font_row = 8'b11000000;
                3'd3: font_row = 8'b01111100;
                3'd4: font_row = 8'b00000110;
                3'd5: font_row = 8'b11000110;
                3'd6: font_row = 8'b01111100;
                default: font_row = 8'b00000000;
            endcase
            default: font_row = 8'b00000000;
        endcase
    end

    // Bit 7 在最左邊、Bit 0 在最右邊，所以用 7 - char_col 取出這格要不要亮
    wire in_judge_text = in_text_box && font_row[3'd7 - char_col];

    always @(*) begin
        if (!video_on) begin
            // 第 1 順位：螢幕可視區外，強制全黑
            {vga_r, vga_g, vga_b} = COLOR_BLACK;
        end else if (in_judge_text) begin
            // 第 2 順位：打擊判定文字（依結果給金黃 / 亮綠 / 亮紅）
            if (judge_type == J_PERFECT)
                {vga_r, vga_g, vga_b} = COLOR_PERFECT;
            else if (judge_type == J_GOOD)
                {vga_r, vga_g, vga_b} = COLOR_GOOD;
            else
                {vga_r, vga_g, vga_b} = COLOR_MISS;
        end else if (in_judge_line) begin
            // 第 2 順位：判定線
            {vga_r, vga_g, vga_b} = COLOR_WHITE;
        end else if (in_note0) begin
            // 第 3 順位：左軌音符
            {vga_r, vga_g, vga_b} = COLOR_NOTE0;
        end else if (in_note1) begin
            // 第 4 順位：右軌音符
            {vga_r, vga_g, vga_b} = COLOR_NOTE1;
        end else if (in_lane0 || in_lane1) begin
            // 第 5 順位：左軌或右軌
            {vga_r, vga_g, vga_b} = COLOR_LANE;
        end else begin
            // 背景
            {vga_r, vga_g, vga_b} = COLOR_BG;
        end
    end

endmodule
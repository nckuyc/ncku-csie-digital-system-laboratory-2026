# ncku-csie-digital-system-laboratory-2026

國立成功大學 資訊工程學系 
National Cheng Kung University, Computer Science and Information Engineering
115-2 數位系統實驗 Experiment on Digital System, 2026 Fall

乙班 第一組 Class B, Group 1

DE10-Lite 雙軌節奏遊戲

## 輸入

- KEY0：左軌（lane 0）
- KEY1：右軌（lane 1）
- SW0：選曲（0／1）
- SW1：下落速度（0 慢／1 快），不影響判定時間窗
- SW2：0→1 開始；遊戲中 1→0 取消，不結算
- SW9：撥高重置系統

## 輸出

- VGA：雙軌音符、Perfect／Good／Miss
- HEX0–5：分數
- LEDR：連擊

## 模組介面

各模組的連接與訊號位寬以 [Top.v](Top.v) 為準。

- Top：使用 50 MHz 時脈，`rst_n = ~SW[9]`，低有效。雙軌模式固定為 `mode=0`，KEY 反相後按下為 1。
- FSM：開局發出 `game_init`（1 拍）並鎖定選曲、速度；`game_en` 在遊戲中為 1；收到 `all_lanes_done` 後發出 `game_over`（1 拍）。
- 計時：開局時 `time_ms[31:0]` 歸零，遊戲中每毫秒加 1，同時讓 `tick_ms` 維持高電位 1 個 50 MHz 時脈週期。判定與 VGA 共用 `time_ms`。
- 按鍵與判定：兩個模組都接收 `game_init` 和 `game_en`。開局時清除事件、判定結果與索引；遊戲停止時不處理新事件，保留判定結果與索引至下一局。
- 按鍵 → 判定：按鍵模組在 `tick_ms` 上升緣取樣，每次按下只產生一次事件。`hit_event[3:0]` 只用低兩位，分別對應左右軌。判定模組在緊接的 50 MHz 上升緣一併鎖定新事件與 `time_ms`，避免讀到上一次事件。
- 譜面 → 判定／VGA：判定與 VGA 各自使用獨立的 ROM，讀取同一份 `.mif`。14-bit 地址為 `{song, lane[2:0], note_idx[9:0]}`，資料為 32-bit 到達時間（ms）。索引 1023 的低 10 位為該軌音符數。
- 判定 → 計分／VGA：`hit_result[11:0]` 每軌 3 位，`cur_pos[39:0]` 每軌 10 位，lane 0 在最低位。結果與索引同一拍更新，索引前進時只處理一次新判定。
- 計分 → FSM：兩軌判定碼皆為 6 時，`all_lanes_done` 拉高，下一局開局時清除。
- VGA：`vga_timing` 輸出水平與垂直同步訊號，並提供像素座標 `pixel_x`、`pixel_y` 和有效顯示訊號 `video_on`。`vga_renderer` 使用共用的遊戲時間、曲目與速度，依遊戲狀態及判定結果輸出 RGB。

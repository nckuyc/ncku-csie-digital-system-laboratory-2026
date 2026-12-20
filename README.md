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

## 輸出

- VGA：雙軌音符、Perfect／Good／Miss
- HEX0–5：分數
- LEDR：連擊

## 模組介面

- Top：50 MHz、低有效 reset、`mode=0`。KEY 在 top 轉為按下＝1。
- FSM：開局發出 `game_init`（1 拍）並鎖定選曲、速度；`game_en` 在遊戲中為 1；收到 `all_lanes_done` 後發出 `game_over`（1 拍）。
- 計時：`tick_ms` 每毫秒有效 1 拍；`time_ms[31:0]` 開局歸零，由判定與 VGA 共用。
- 按鍵 → 判定：`hit_event[1:0]` 對應兩軌；每次按下只產生一次事件，判定取樣時一併鎖定時間。
- 譜面 → 判定／VGA：共用 `.mif`；14-bit 地址 `{song, lane[2:0], note_idx[9:0]}`，資料為 32-bit 到達時間（ms）。索引 1023 的低 10 位為該軌音符數。
- 判定 → 計分／VGA：每軌 3-bit 結果、10-bit 索引，lane 0 在最低位。索引前進時處理一次新判定；開局清除上一局的判定與索引。

// 遊戲時間軸：以毫秒累計遊戲時間
module game_timer #(
    parameter CLK_HZ = 50_000_000,   // DE10-Lite MAX10_CLK1_50
    parameter TIME_W = 32            // 與 hit_judge 的 hit_tim 同寬
)(
    input  wire              clk,
    input  wire              rst_n,    // 非同步重置，低態有效
    input  wire              clear,    // 歸零（開局初始化），優先於 run
    input  wire              run,      // 1：計時；0：暫停並保留時間
    output reg  [TIME_W-1:0] time_ms,  // 目前遊戲時間 (ms)
    output reg               ms_tick   // time_ms 每次加 1 時，拉高一個 clk
);
    localparam integer CYCLES_PER_MS = CLK_HZ / 1000;
    localparam integer CNT_W         = $clog2(CYCLES_PER_MS);
    localparam [TIME_W-1:0] TIME_MAX = {TIME_W{1'b1}};

    reg [CNT_W-1:0] cycle_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cycle_cnt <= {CNT_W{1'b0}};
            time_ms   <= {TIME_W{1'b0}};
            ms_tick   <= 1'b0;
        end else if (clear) begin
            cycle_cnt <= {CNT_W{1'b0}};
            time_ms   <= {TIME_W{1'b0}};
            ms_tick   <= 1'b0;
        end else begin
            ms_tick <= 1'b0;
            if (run) begin
                if (cycle_cnt == CYCLES_PER_MS - 1) begin
                    cycle_cnt <= {CNT_W{1'b0}};
                    if (time_ms != TIME_MAX) begin   // 到上限就停住，不繞回 0
                        time_ms <= time_ms + 1'b1;
                        ms_tick <= 1'b1;
                    end
                end else begin
                    cycle_cnt <= cycle_cnt + 1'b1;
                end
            end
        end
    end
endmodule

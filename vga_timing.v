// DE10-Lite：640 x 480，所有暫存器都使用同一個 50 MHz 時脈
module vga_timing (
    input  wire       clk,
    input  wire       rst_n,
    output reg  [9:0] pixel_x,
    output reg  [9:0] pixel_y,
    output wire       video_on,
    output wire       hsync,
    output wire       vsync
);
    // 每兩拍移動一個像素，相當於 25 MHz
    reg pixel_en;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_en <= 0;
            pixel_x  <= 0;
            pixel_y  <= 0;
        end else begin
            pixel_en <= ~pixel_en;
            if (pixel_en) begin
                if (pixel_x == 799) begin
                    pixel_x <= 0;          // 一行結束，回到最左邊
                    if (pixel_y == 524)
                        pixel_y <= 0;      // 一張畫面結束，回到最上面
                    else
                        pixel_y <= pixel_y + 1'b1;
                end else begin
                    pixel_x <= pixel_x + 1'b1;
                end
            end
        end
    end

    // 只有左上角的 640 x 480 可以畫圖，其餘時間由 renderer 輸出黑色
    assign video_on = rst_n && (pixel_x < 640) && (pixel_y < 480);

    // 順序：顯示區 + 前肩 + 同步脈衝 + 後肩。同步期間輸出 0
    // 水平：640 + 16 + 96 + 48 = 800 個像素時間
    // 垂直：480 + 10 +  2 + 33 = 525 行
    assign hsync = !((pixel_x >= 656) && (pixel_x < 752));
    assign vsync = !((pixel_y >= 490) && (pixel_y < 492));
endmodule

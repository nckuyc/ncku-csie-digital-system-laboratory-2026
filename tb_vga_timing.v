`timescale 1ns/1ps
module tb_vga_timing;
    reg clk = 0;
    reg rst_n = 0;
    wire [9:0] x, y;
    wire visible, hs, vs;
    integer i, col, row;

    vga_timing dut (.clk(clk), .rst_n(rst_n), .pixel_x(x), .pixel_y(y),
                    .video_on(visible), .hsync(hs), .vsync(vs));
    always #10 clk = ~clk;  // 20 ns 一拍

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        #1;  // 等待 video_on 更新後再檢查初始狀態
        // 用經過的拍數算出預期座標，包含下一幀的第一點
        for (i = 0; i <= 840000; i = i + 1) begin
            col = (i / 2) % 800;
            row = (i / 1600) % 525;
            if (x !== col || y !== row ||
                visible !== (col <= 639 && row <= 479) ||
                hs !== (col < 656 || col > 751) ||
                vs !== (row < 490 || row > 491)) begin
                $display("FAIL cycle %d expected (%d,%d) got (%d,%d) video/hs/vs=%b%b%b", i,col,row,x,y,visible,hs,vs);
                $finish;
            end
            @(negedge clk);
        end
        repeat (3200) @(negedge clk);
        rst_n = 0;
        #1;
        if ({x,y,visible,hs,vs} !== {20'd0,3'b011})
            $display("FAIL asynchronous reset");
        else
            $display("PASS full frame, wrap and reset");
        $finish;
    end
endmodule

// tb_game_timer 只用於模擬，不要設成 Top
`timescale 1ns/1ns
module tb_game_timer;
    reg clk = 0, rst_n = 0, clear = 0, run = 0;
    wire [3:0] time_ms;
    wire ms_tick;
    integer errors = 0;

    // 模擬時縮短：5 個 clk 當 1 ms，TIME_W=4 方便測上限
    game_timer #(.CLK_HZ(5000), .TIME_W(4)) dut (
        .clk(clk), .rst_n(rst_n), .clear(clear), .run(run),
        .time_ms(time_ms), .ms_tick(ms_tick));

    always #10 clk = ~clk;

    task step(input integer n);
        begin repeat (n) @(negedge clk); end
    endtask

    task check(input integer expected);
        if (time_ms !== expected) begin
            errors = errors + 1;
            $display("FAIL t=%0t time_ms=%0d expected=%0d", $time, time_ms, expected);
        end
    endtask

    initial begin
        step(2); rst_n = 1;
        step(10); check(0);              // 尚未開始
        run = 1; step(17); check(3);     // 開始：3 ms 又 2 cycles
        run = 0; step(20); check(3);     // 停止：保持
        run = 1; step(3);  check(4);     // 接續剛才的 2 cycles
        clear = 1; step(1); check(0);    // 歸零優先於 run
        clear = 0; step(5); check(1);
        step(100); check(15);            // 停在上限
        if (errors == 0) $display("ALL PASS");
        $finish;
    end
endmodule

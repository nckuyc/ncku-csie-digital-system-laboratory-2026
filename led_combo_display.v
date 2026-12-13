module led_combo_display #(
    parameter [11:0] COMBO_PER_LED = 12'd1// 每累計幾次連擊多點亮一顆 LED（預設1連擊=1顆燈）
)(
    input wire [11:0] combo,
    output reg [9:0] ledr
);
    always @(*) begin
        ledr[0] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd1));
        ledr[1] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd2));
        ledr[2] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd3));
        ledr[3] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd4));
        ledr[4] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd5));
        ledr[5] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd6));
        ledr[6] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd7));
        ledr[7] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd8));
        ledr[8] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd9));
        ledr[9] = ({4'd0, combo} >= ({4'd0, COMBO_PER_LED} * 16'd10));
    end
endmodule

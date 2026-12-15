module seg7_display (
    input wire f_clk,
    input wire rst,
    input wire [19:0] score,
    output wire [6:0] hex0,
    output wire [6:0] hex1,
    output wire [6:0] hex2,
    output wire [6:0] hex3,
    output wire [6:0] hex4,
    output wire [6:0] hex5
);
    reg converting;
    reg [4:0] bit_cnt;// 移位次數
    reg [19:0] shift_bin;// 待轉換的二進位分數
    reg [23:0] shift_bcd;// 轉換過程中的BCD 暫存器
    reg [19:0] latched_score;// 偵測分數是否變動
    reg [23:0] bcd_out;
    wire [3:0] adj_d0;
    wire [3:0] adj_d1;
    wire [3:0] adj_d2;
    wire [3:0] adj_d3;
    wire [3:0] adj_d4;
    wire [3:0] adj_d5;
    wire [23:0] next_bcd;
    wire [3:0] digit0;
    wire [3:0] digit1;
    wire [3:0] digit2;
    wire [3:0] digit3;
    wire [3:0] digit4;
    wire [3:0] digit5;

    // Double Dabble
    assign adj_d0 = (shift_bcd[3:0] >= 4'd5) ? (shift_bcd[3:0] + 4'd3) : shift_bcd[3:0];
    assign adj_d1 = (shift_bcd[7:4] >= 4'd5) ? (shift_bcd[7:4] + 4'd3) : shift_bcd[7:4];
    assign adj_d2 = (shift_bcd[11:8] >= 4'd5) ? (shift_bcd[11:8] + 4'd3) : shift_bcd[11:8];
    assign adj_d3 = (shift_bcd[15:12] >= 4'd5) ? (shift_bcd[15:12] + 4'd3) : shift_bcd[15:12];
    assign adj_d4 = (shift_bcd[19:16] >= 4'd5) ? (shift_bcd[19:16] + 4'd3) : shift_bcd[19:16];
    assign adj_d5 = (shift_bcd[23:20] >= 4'd5) ? (shift_bcd[23:20] + 4'd3) : shift_bcd[23:20];
    assign next_bcd = {adj_d5[2:0], adj_d4, adj_d3, adj_d2, adj_d1, adj_d0, shift_bin[19]};

    always @(posedge f_clk or negedge rst) begin
        if (!rst) begin
            converting <= 1'b0;
            bit_cnt <= 5'd0;
            shift_bin <= 20'd0;
            shift_bcd <= 24'd0;
            latched_score <= 20'd0;
            bcd_out <= 24'd0;
        end
        else if (!converting) begin
            if (score != latched_score) begin
                converting <= 1'b1;
                bit_cnt <= 5'd0;
                shift_bin <= score;
                shift_bcd <= 24'd0;
                latched_score <= score;
            end
        end
        else begin
            shift_bcd <= next_bcd;
            shift_bin <= {shift_bin[18:0], 1'b0};
            if (bit_cnt == 5'd19) begin
                bcd_out <= next_bcd;
                converting <= 1'b0;
                bit_cnt <= 5'd0;
            end
            else begin
                bit_cnt <= bit_cnt + 5'd1;
            end
        end
    end

    assign digit0 = bcd_out[3:0];
    assign digit1 = bcd_out[7:4];
    assign digit2 = bcd_out[11:8];
    assign digit3 = bcd_out[15:12];
    assign digit4 = bcd_out[19:16];
    assign digit5 = bcd_out[23:20];

    seg7_decoder u_hex0 (.bcd(digit0), .seg(hex0));
    seg7_decoder u_hex1 (.bcd(digit1), .seg(hex1));
    seg7_decoder u_hex2 (.bcd(digit2), .seg(hex2));
    seg7_decoder u_hex3 (.bcd(digit3), .seg(hex3));
    seg7_decoder u_hex4 (.bcd(digit4), .seg(hex4));
    seg7_decoder u_hex5 (.bcd(digit5), .seg(hex5));
endmodule

module seg7_decoder (
    input wire [3:0] bcd,
    output reg [6:0] seg
);
    always @(*) begin
        case (bcd)
            4'd0: seg = 7'b100_0000;
            4'd1: seg = 7'b111_1001;
            4'd2: seg = 7'b010_0100;
            4'd3: seg = 7'b011_0000;
            4'd4: seg = 7'b001_1001;
            4'd5: seg = 7'b001_0010;
            4'd6: seg = 7'b000_0010;
            4'd7: seg = 7'b111_1000;
            4'd8: seg = 7'b000_0000;
            4'd9: seg = 7'b001_0000;
            default: seg = 7'b111_1111;
        endcase
    end
endmodule

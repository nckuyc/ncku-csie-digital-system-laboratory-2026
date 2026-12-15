module score_settlement (
    input wire f_clk,
    input wire rst,
    input wire game_init,
    input wire game_over,
    input wire [19:0] score,
    output reg [19:0] final_score, // 本局最終分數
    output reg [19:0] highest_score, // 本次開機以來最高分
    output reg is_new_record // 輸出：本局是否刷新最高分
);
    reg game_over_d;

    always @(posedge f_clk or negedge rst) begin
        if (!rst) begin
            final_score <= 20'd0;
            highest_score <= 20'd0;
            is_new_record <= 1'b0;
            game_over_d <= 1'b0;
        end
        else begin
            game_over_d <= game_over;
            if (game_init) begin
                is_new_record <= 1'b0;
            end
            else if (game_over) begin
                final_score <= score;
                if (score > highest_score) begin
                    highest_score <= score;
                    is_new_record <= 1'b1;
                end
                else if (!game_over_d) begin
                    is_new_record <= 1'b0;
                end
            end
        end
    end
endmodule

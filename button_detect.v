/*
	mode=0 means two rail
	only button[0] button[1] value is meaningful
	time_cnt is regarded as processed beforehand
	
	mode=1 means four rail
	button[3:0]can refer all the status of the buttons
	hit_event records the button hitted at hit_tim
	
	we regard button hit as 1 and release as 0
	debounce mechanic ignores the detection after the player hit the button 
	for 10 millisecond and after that it starts the detection
	
	the two flip-flop connection is the shift register that prevent metastability
*/
module button_detect #(
	parameter dbc_tim = 10
)
(
	input wire [3:0] button,
	input wire mode,
	input wire game_init,
	input wire game_en,
	input wire f_clk,
	input wire clk,
	input wire rst,
	output reg [3:0] hit_event
);
	reg [3:0] last_button;
	reg [3:0] inst [0:3];
	reg [2:0] i;
	reg [2:0] pro_cnt;
	reg pos_clk;
	wire [3:0] but1;
	wire [3:0] but2;
	flip_flop f1(f_clk,rst,button,but1);
	flip_flop f2(f_clk,rst,but1,but2);
	always @(posedge f_clk or negedge rst)begin
		if (~rst||game_init)begin
			hit_event <= 4'd0;
			last_button <= 4'd0;
			pos_clk <= 0;
			pro_cnt <= 0;
			if (~mode) pro_cnt <= 2'd1;
			else pro_cnt <= 2'd3;
			for (i=0; i<4; i=i+1) inst[i] <= dbc_tim;
		end
		else if (game_en)begin
			if (clk && !pos_clk) begin
				pos_clk<=1;
				last_button<=but2;
				for (i=0; i<=pro_cnt; i=i+1)begin
					if (inst[i]==dbc_tim)begin
						if ((but2[i]&(~last_button[i]))==1)begin
							inst[i]<=0;
							hit_event[i]<=1;
						end
						else begin
							hit_event[i]<=0;
						end
					end
					else if (inst[i]<dbc_tim)begin
						inst[i]<=inst[i]+1;
						hit_event[i]<=1;
					end
				end
				if (~mode) hit_event[3:2]<=2'd0;
			end
			else if (!clk && pos_clk) pos_clk<=0;
		end
	end
endmodule

module flip_flop(
	input wire clk,
	input wire rst,
	input wire [3:0] button,
	output reg [3:0] out_but
);
	always @(posedge clk or negedge rst)begin
		if (!rst) out_but <= 4'd0;
		else out_but<=button;
	end
endmodule
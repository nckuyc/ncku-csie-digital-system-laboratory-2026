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
	localparam COUNT_W = (dbc_tim < 1) ? 1 : $clog2(dbc_tim + 1);
	reg [COUNT_W-1:0] cooldown [0:3];
	integer i;
	reg pos_clk;
	wire [3:0] but1;
	wire [3:0] but2;
	flip_flop f1(f_clk,rst,button,but1);
	flip_flop f2(f_clk,rst,but1,but2);

	always @(posedge f_clk or negedge rst) begin
		if (!rst) begin
			hit_event <= 0;
			last_button <= 0;
			pos_clk <= 0;
			for (i=0; i<4; i=i+1) cooldown[i] <= 0;
		end else if (game_init) begin
			// New game: clear on the system clock.
			hit_event <= 0;
			last_button <= 0;
			pos_clk <= 0;
			for (i=0; i<4; i=i+1) cooldown[i] <= 0;
		end else if (game_en) begin
			pos_clk <= clk;
			if (clk && !pos_clk) begin
				last_button <= but2;
				for (i=0; i<4; i=i+1) begin
					hit_event[i] <= 0;
					if (!mode && i>=2) begin
						cooldown[i] <= 0;
					end else if (cooldown[i] != 0) begin
						cooldown[i] <= cooldown[i] - 1'b1;
					end else if (but2[i] && !last_button[i]) begin
						hit_event[i] <= 1;
						cooldown[i] <= dbc_tim[COUNT_W-1:0];
					end
				end
			end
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
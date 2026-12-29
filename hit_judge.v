/*
	hit_result has 6 states:
	- 0: didn't hit and is too early
	- 1: hit too early and miss
	- 2: hit early but in good range     (good early hit)
	- 3: hit in perfect range            (perfect hit)
	- 4: hit late but in good range      (good late hit)
	- 5: too late and miss
	- 6: finish the lane
	cur_pos stores the next upcoming block that the player is about to hit

	there are two clocks:clk and f_clk
	clk is the millisecond clock
	f_clk is the original clock(50M)

	rom_from_mif:
	
	this part is very important and We shall revise til we make an agreement,
	so dont fuck it up
	
	the rom package I assumed was input {sheet(1),lane(3),current dealing note(10)}:14 bits
	and output {the time the note hit the line(32)}:32 bits
	the tail data (current note set to 10'd1023) will output {22'd0,the number of note(10)}
	
	if the input is invalid, then it output 32'd0
	when request=1, wait till wait_loading is 1
	when request=0, wait_loading is asynchronously set to 0, so my code wait
	til wait_loading is zero then start making the request
*/
module hit_judge#(
	parameter [31:0] miss_len = 32'd160,//unit in tim
	parameter [31:0] good_len = 32'd100,
	parameter [31:0] perfect_len = 32'd50
)(
	input wire [3:0]  hit_event,
	input wire [31:0] hit_tim,
	input wire mode,
	input wire sheet,
	input wire game_init,
	input wire game_en,
	input wire f_clk,
	input wire clk,
	input wire rst,
	output reg [11:0] hit_result,
	output reg [39:0] cur_pos
);
	reg [2:0] pro_cnt;
	reg [2:0] i;
	reg start_loop = 1'd0;
	reg[9:0] len;
	reg [1:0] request;
	reg [1:0] up_req;
	reg clk_pos;
	wire [31:0] cp;
	wire wait_loading;
	
	read_lane_info reader(f_clk,rst,request,sheet,i,cur_pos,cp,wait_loading);
	always @(posedge f_clk or negedge rst)begin
		if (~rst)begin
			i <= 3'd0;
			start_loop <= 1'd0;
			request <= 2'd0;
			hit_result <= 12'd0;
			cur_pos <= 40'd0;
			clk_pos <= 1'd0;
			up_req<=2'd1;
			if (~mode) pro_cnt <=  3'd2;
			else pro_cnt <= 3'd4;
		end
		else if (game_init)begin
			i <= 3'd0;
			start_loop <= 1'd0;
			request <= 2'd0;
			hit_result <= 12'd0;
			cur_pos <= 40'd0;
			clk_pos <= 1'd0;
			up_req<=2'd1;
			if (~mode) pro_cnt <=  3'd2;
			else pro_cnt <= 3'd4;
		end
		else if (game_en)begin
			if (clk&&!clk_pos)begin
				clk_pos<=1'd1;
				if (!start_loop)begin
					start_loop<=1'd1;
					i<=3'd0;
				end
			end
			else if (!clk) clk_pos<=1'd0;
			if (start_loop==1'd1)begin
				if (i==pro_cnt)begin
					i<=3'd0;
					start_loop<=1'd0;
					up_req<=2'd1;
				end
				else if (request==2'd0)begin
					if (wait_loading==1'd0) request<=up_req;
				end
				else if (request==2'd1 && wait_loading==1'd1 && i<pro_cnt)begin
					len <= cp[9:0];
					request<=2'd0;
					up_req<=2'd2;
				end
				else if (request==2'd2 && wait_loading==1'd1 && i<pro_cnt)begin
					request<=2'd0;
					up_req<=2'd1;
					i<=i+3'd1;
					if (cur_pos[10*i+:10]==len)begin
						hit_result[i*3+:3] <= 3'd6;
					end
					else begin
						if (hit_tim >= cp + good_len)begin
							cur_pos[10*i+:10] <= cur_pos[10*i+:10] + 10'd1;
							hit_result[i*3+:3] <= 3'd5;
						end
						else if (hit_event[i]==1'd1)begin
							if (hit_tim + miss_len < cp)begin
								hit_result[i*3+:3] <= 3'd0;
							end
							else if (hit_tim + good_len < cp)begin
								cur_pos[10*i+:10] <= cur_pos[10*i+:10] + 10'd1;
								hit_result[i*3+:3] <= 3'd1;
							end
							else if (hit_tim + perfect_len < cp)begin
								cur_pos[10*i+:10] <= cur_pos[10*i+:10] + 10'd1;
								hit_result[i*3+:3] <= 3'd2;
							end
							else if (hit_tim < cp + perfect_len)begin
								cur_pos[10*i+:10] <= cur_pos[10*i+:10] + 10'd1;
								hit_result[i*3+:3] <= 3'd3;
							end
							else if (hit_tim < cp + good_len)begin
								cur_pos[10*i+:10] <= cur_pos[10*i+:10] + 10'd1;
								hit_result[i*3+:3] <= 3'd4;
							end
						end
						else hit_result[i*3+:3] <= 3'd0;
					end
				end
			end
		end
	end
endmodule

module read_lane_info(
	input wire clk,
	input wire rst,
	input wire [1:0] request,
	input wire sheet,
	input wire [2:0] lane,
	input wire [39:0] cur_pos,
	output reg [31:0] tim,
	output reg out_wait
);
	wire wait_loading;
	reg  [13:0] rom_addr;
	wire [31:0] rom_q;
	reg req;
	rom_from_mif read(clk,req,rom_addr,rom_q,wait_loading);
	always @(posedge clk or negedge rst) begin
		if (!rst) begin
			rom_addr <= 14'd0;
			req<=1'd0;
		end
		else begin
			if (request==2'd1)begin
				req<=1'd1;
				rom_addr <= {sheet,lane,10'b1111111111};
			end
			else if (request==2'd2)begin
				req<=1'd1;
				rom_addr <= {sheet,lane,cur_pos[10*lane +: 10]};
			end
			else req<=1'd0;
		end
	end
	always @(posedge clk or negedge rst) begin
		if (!rst) begin
			tim <= 32'd0;
			out_wait<=1'd0;
		end
		else begin
			tim <= rom_q;
			out_wait<=wait_loading;
		end
	end
endmodule

module rom_from_mif(//this is the rom part that has to be careful about
	input wire clk,  //if not written carefully, the hit_judge will not work properly
	input wire request,
	input wire [13:0] addr,
	output wire [31:0] q,
	output wire wait_loading
);

	reg first_cycle;
    reg ready;

    chart_rom_ip rom_ip (
        .clock   (clk),
        .address (addr),
        .q       (q)
    );

    always @(posedge clk) begin
        if (!request) begin
            first_cycle <= 1'b0;
            ready       <= 1'b0;
        end else begin
            first_cycle <= 1'b1;
            ready       <= first_cycle;
        end
    end

    assign wait_loading = request && ready;
	
endmodule
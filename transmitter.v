// Code your design here
module transmitter(input clk ,
       input rst ,
       input tx_enable , tx_start ,
        input [7:0] tx_data,
       output tx , tx_busy);
  //
  localparam idle =3'd0 , wait_tick = 3'd1 , start = 3'd2 , data = 3'd3 , stop = 3'd4 ; 
  reg [2:0] state , next_state ;
  reg [7:0] shift_reg ;
  reg[2:0] count ;
  // state transition  , tx_start is same as wr_enable ,for tb
  always @(*) begin
    case(state)
      idle : next_state = tx_start ? wait_tick : idle ;
      wait_tick : next_state = tx_enable ? start : wait_tick ;
      start : next_state = tx_enable ? data : start ;
      data : next_state = (tx_enable==1 && count==3'd7) ? stop:data ;
      stop : next_state = tx_enable ? idle : stop ;
      default : next_state = idle ;
    endcase
        
  end
  // sequential logic 
  always @(posedge clk)
    begin
    if(rst)
      state <= idle ;
  else 
    state <= next_state;
    end
  //datapath logic 
  always @(posedge clk)
    begin 
      if (rst)
        begin
          shift_reg <= 8'b0 ;
        end 
      else if(state==idle && tx_start) begin 
        shift_reg <= tx_data ;
      end
      else if(state==data && tx_enable) begin
        shift_reg <= {1'b0,shift_reg[7:1]};
      end
    end
  //
  always @(posedge clk) 
    begin
      if(rst)
      count <= 3'b0 ;
      else if(state!=data)
      count <= 3'b0 ;
      else if(state==data && tx_enable && count==3'd7)
      count <= 3'b0 ;
      else if(state==data && tx_enable)
      count <= count + 1'b1 ;
    end
  // output 
  assign tx_busy = state!=idle ; //tx_busy = state[1] | state[0]; busy in all states except idle
  assign tx = (state == idle) ? 1'b1 : 
    (state==start) ? 1'b0 :
    (state==data) ? shift_reg[0] :
    						1'b1 ;
  
endmodule
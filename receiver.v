module receiver(input clk , rst ,
                input rx_enable ,
                input rx,
                output reg [7:0] rx_data,
                output reg rx_done,
                output reg framing_error);
reg rx_sync1 , rx_sync2 ; // for synchronizing the rx signal to clk domain
localparam idle = 2'd0 , start = 2'd1 , data = 2'd2 , stop = 2'd3 ;
reg [1:0] state , next_state ;
reg [7:0] rx_shift_reg ;
reg [2:0] bit_count ;

// synchronizer 
              always @(posedge clk)
              begin
                if(rst)
                begin
                  rx_sync1<=1'b1;
                  rx_sync2<=1'b1;
                end
                else begin
                rx_sync1 <= rx ;
                rx_sync2 <= rx_sync1 ;
                end
              end
// counter for sampling the data bits
reg [3:0] s_count ;
                always @(posedge clk)
                begin
                  if (rst|| state == idle)
                  s_count <= 4'd0;
                  else if(rx_enable)
                  begin
                    if((state == start && s_count == 4'd7) || s_count == 4'd15)
                    s_count <= 4'd0 ;
                    else 
                    s_count <= s_count + 1'b1 ;
                  end

                end


                // counter for counting the number of bits received
                always @(posedge clk)
                begin
                  if(rst || state != data)
                  bit_count <= 3'd0 ;
                  else if(rx_enable && s_count == 4'd15)
                  bit_count <= bit_count + 1'b1 ;
                end

                // FSM 
                // seq logic
                always @(posedge clk) 
                begin
                  if(rst)
                  state <= idle ;
                  else 
                  state <= next_state ;
                end
                // next state logic
                always @(*)
                begin
                  case(state)
                    idle : if(rx_sync2 == 1'b0 && rx_enable)
                            next_state = start ;
                            else 
                            next_state = idle ;
                  start : if(rx_enable && s_count  == 4'd7 && !rx_sync2)
                          next_state = data ;
                          else if(rx_enable && s_count  == 4'd7 && rx_sync2)
                          next_state = idle ;
                          else
                          next_state = start ;
                  data : if(rx_enable &&s_count == 4'd15 && bit_count == 3'd7)
                          next_state = stop ;
                          else 
                          next_state = data ;
                  stop : if(rx_enable && s_count == 4'd15)
                          next_state = idle ;
                          else 
                          next_state = stop ;
                  default : next_state = idle ;
                  
                  endcase
                end
 //  data path logic 
                always @(posedge clk)
                begin
                  if(rst)
                  rx_shift_reg <= 8'd0 ;
                  else if(state == data && rx_enable && s_count == 4'd15)
                  rx_shift_reg <= {rx_sync2,rx_shift_reg[7:1]};
                end
                // output logic
                         always @(posedge clk) begin
                          if (rst) begin
                              rx_data       <= 8'd0;
                              rx_done       <= 1'b0;
                              framing_error <= 1'b0;
                          end
                          else begin
                              rx_done <= 1'b0;

                              if (state == idle && next_state == start)
                                  framing_error <= 1'b0;

                              if (state == stop && rx_enable && s_count == 4'd15 && rx_sync2) begin
                                  rx_data <= rx_shift_reg;
                                  rx_done <= 1'b1;
                              end

                              if (state == stop && rx_enable && s_count == 4'd15 && !rx_sync2)
                                  framing_error <= 1'b1;
                          end
end


endmodule
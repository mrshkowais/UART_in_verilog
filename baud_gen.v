module baud_gen #(
    parameter CLK_FREQ = 125000000,// FOR BAUD RATE 9600 , CLK FREQ 125MHZ ;(CYCLES=(FREQ/BAUDRATE))
    parameter BAUD_RATE = 9600) // FOR SAMPLING (CYCLES=(FREQ/16*BAUDRATE))
    (
    input  wire clk,
    input  wire rst,
    output wire tx_enable,
    output wire rx_enable
);
//  before
// localparam tx_div = (CLK_FREQ/BAUD_RATE);
// localparam rx_div = (CLK_FREQ/(16*BAUD_RATE));

// after rounds off 
localparam tx_div = (CLK_FREQ + BAUD_RATE/2) / BAUD_RATE;
localparam rx_div = (CLK_FREQ + 8*BAUD_RATE) / (16*BAUD_RATE);

    reg[$clog2(tx_div)-1:0] count_tx;
    reg[$clog2(rx_div)-1:0] count_rx;
 // clk for transmitter
    always @(posedge clk)
    begin
        if(count_tx== (tx_div-1) || rst)
        count_tx <={$clog2(tx_div){1'b0}} ;
        else
        count_tx <= count_tx + 1'b1 ;
    end
  assign tx_enable = (count_tx==(tx_div-1)) ? 1'b1 :1'b0 ;
  // clk for reciever
   always @(posedge clk)
   begin
    if(rst||count_rx == (rx_div-1))
    count_rx <= {$clog2(rx_div){1'b0}} ;
    else 
    count_rx <= count_rx + 1'b1 ;

   end
   assign rx_enable = (count_rx == (rx_div-1)) ? 1'b1 : 1'b0;


    
endmodule
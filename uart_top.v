module uart_top (
    input  clk,
    input  rst,
    input tx_start,
    input [7:0] tx_data,
    output  tx_busy,
    output  [7:0] rx_data,
    output  rx_done,
    output  framing_error
);
    wire tx_enable, rx_enable;
    wire serial;                  // loopback

    baud_gen ub (
        .clk(clk),
        .rst(rst),
        .tx_enable(tx_enable),
        .rx_enable(rx_enable)
    );

    transmitter u_tx (
        .clk(clk),
        .rst(rst),
        .tx_enable(tx_enable),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(serial),
        .tx_busy(tx_busy)
    );

    receiver u_rx (
        .clk(clk),
        .rst(rst),
        .rx_enable(rx_enable),
        .rx(serial),
        .rx_data(rx_data),
        .rx_done(rx_done),
        .framing_error(framing_error)
    );

endmodule
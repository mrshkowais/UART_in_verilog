`timescale 1ns/1ns

module tb_receiver;
    localparam DIV      = 4;          // clk cycles per rx_enable tick (small for fast sim)
    localparam BIT_CLKS = 16 * DIV;   // clk cycles per UART bit

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    reg        rx  = 1'b1;
    reg        rx_enable = 1'b0;
    wire [7:0] rx_data;
    wire       rx_done, framing_error;

    receiver dut (
        .clk(clk), .rst(rst), .rx_enable(rx_enable), .rx(rx),
        .rx_data(rx_data), .rx_done(rx_done), .framing_error(framing_error)
    );

    always #4 clk = ~clk;             // 125 MHz

    // one-clock 16x tick
    integer div_cnt = 0;
    always @(posedge clk) begin
        rx_enable <= (div_cnt == DIV - 1);
        div_cnt   <= (div_cnt == DIV - 1) ? 0 : div_cnt + 1;
    end

    // monitors
    integer errors = 0, done_count = 0, ferr_count = 0;
    reg done_d = 1'b0, ferr_d = 1'b0;
    always @(negedge clk) begin
        if (rx_done === 1'b1) begin
            done_count = done_count + 1;
            if (done_d) fail("rx_done longer than one clock");
        end
        if (framing_error === 1'b1 && !ferr_d) ferr_count = ferr_count + 1;
        done_d = (rx_done === 1'b1);
        ferr_d = (framing_error === 1'b1);
    end

    task fail(input [8*40-1:0] msg);
        begin
            errors = errors + 1;
            $display("FAIL at %0t: %0s", $time, msg);
        end
    endtask

    task send_bit(input b);
        begin
            rx = b;
            repeat (BIT_CLKS) @(negedge clk);
        end
    endtask

    task send_frame(input [7:0] d, input stop_bit);
        integer i;
        begin
            send_bit(1'b0);
            for (i = 0; i < 8; i = i + 1) send_bit(d[i]);
            send_bit(stop_bit);
            rx = 1'b1;
        end
    endtask

    task check_good(input [7:0] d);
        integer d0, f0;
        begin
            d0 = done_count; f0 = ferr_count;
            send_frame(d, 1'b1);
            if (done_count != d0 + 1) fail("expected one rx_done pulse");
            if (rx_data !== d)        fail("wrong rx_data");
            if (ferr_count != f0)     fail("unexpected framing_error");
            $display("sent %h, received %h", d, rx_data);
        end
    endtask

    integer i, d0, f0;
    reg [7:0] last;

    initial begin
        repeat (5) @(negedge clk);
        if (rx_data !== 8'd0 || rx_done !== 1'b0 || framing_error !== 1'b0)
            fail("outputs not clear in reset");
        rst = 1'b0;
        repeat (BIT_CLKS) @(negedge clk);

        // fixed patterns, back to back
        check_good(8'h00); check_good(8'hFF); check_good(8'h55);
        check_good(8'hAA); check_good(8'hA5); check_good(8'h01);
        check_good(8'h80);

        // random bytes with random idle gaps (varies tick alignment)
        for (i = 0; i < 20; i = i + 1) begin
            repeat ($urandom % 50) @(negedge clk);
            check_good($urandom);
        end

        // short glitch must be ignored
        repeat (BIT_CLKS) @(negedge clk);
        d0 = done_count; last = rx_data;
        rx = 1'b0; repeat (3 * DIV) @(negedge clk); rx = 1'b1;
        repeat (12 * BIT_CLKS) @(negedge clk);
        if (done_count != d0 || rx_data !== last) fail("glitch accepted as frame");

        // bad stop bit
        d0 = done_count; f0 = ferr_count; last = rx_data;
        send_frame(8'h3C, 1'b0);
        repeat (2 * BIT_CLKS) @(negedge clk);
        if (ferr_count != f0 + 1) fail("framing_error not raised");
        if (done_count != d0)     fail("rx_done on bad frame");
        if (rx_data !== last)     fail("rx_data changed on bad frame");

        check_good(8'hC3);            // recovery

        // reset in the middle of a frame
        d0 = done_count;
        send_bit(1'b0); send_bit(1'b1); send_bit(1'b0); send_bit(1'b1);
        rst = 1'b1; rx = 1'b1;
        repeat (4) @(negedge clk);
        rst = 1'b0;
        repeat (12 * BIT_CLKS) @(negedge clk);
        if (done_count != d0) fail("rx_done after mid-frame reset");
        if (rx_data !== 8'd0) fail("rx_data not cleared by reset");

        check_good(8'h5A);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d CHECKS FAILED", errors);
        $finish;
    end

    initial begin
        #(BIT_CLKS * 8 * 1000);
        $display("TIMEOUT");
        $finish;
    end

    initial begin
        $dumpfile("receiver.vcd");
        $dumpvars(0, tb_receiver);
    end
endmodule
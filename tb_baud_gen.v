`timescale 1ns/1ns

module tb_baud_gen;
    parameter CLK_FREQ  = 125000000;
    parameter BAUD_RATE = 9600;

    localparam EXP_TX = (CLK_FREQ + BAUD_RATE/2) / BAUD_RATE; // expected count with round off
    localparam EXP_RX = (CLK_FREQ + 8*BAUD_RATE) / (16*BAUD_RATE);

    reg  clk = 1'b0;
    reg  rst = 1'b1;
    wire tx_enable;
    wire rx_enable;

    integer errors = 0;
    integer n;

    baud_gen #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk),
        .rst(rst),
        .tx_enable(tx_enable),
        .rx_enable(rx_enable)
    );

    // #4 clock period → 8 ns , f=125 MHz
    always #4 clk = ~clk;

    // waveform
    initial begin
        $dumpfile("baud_gen.vcd");
        $dumpvars(0, tb_baud_gen);
    end

    task check;
        input [8*24-1:0] name;
        input integer got;
        input integer exp;
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL %0s: got %0d, expected %0d", name, got, exp);
            end else begin
                $display("PASS %0s: %0d", name, got);
            end
        end
    endtask

    // Count rising-to-rising / negedge-to-negedge steps until the next tick
    // sel: 1 = tx_enable, 0 = rx_enable
    task wait_tick;
        input sel;
        output integer count_cycles;
        begin
            count_cycles = 0;
            @(negedge clk);
            count_cycles = count_cycles + 1;
            while ((sel ? tx_enable : rx_enable) !== 1'b1) begin
                @(negedge clk);
                count_cycles = count_cycles + 1;
            end
        end
    endtask

    task test_output;
        input sel;
        input integer exp_period;
        input [8*2-1:0] id;
        integer cycles;
        integer i;
        begin
            // Align to a tick first
            wait_tick(sel, cycles);

            // Check 3 consecutive full periods
            for (i = 0; i < 3; i = i + 1) begin
                wait_tick(sel, cycles);
                check({id, " period"}, cycles, exp_period);
            end

            // Verify enable is a 1-cycle pulse (low on the next check)
            @(negedge clk);
            check({id, " pulse ends"}, sel ? tx_enable : rx_enable, 0);
        end
    endtask

    initial begin
        // Hold reset for 3 clock cycles, then deassert on negedge clk
        repeat (3) @(negedge clk);
        check("tx low in reset", tx_enable, 0);
        check("rx low in reset", rx_enable, 0);
        rst = 1'b0;

        // Verify steady-state spacing and pulse width for TX and RX enables
        test_output(1'b1, EXP_TX, "TX");
        test_output(1'b0, EXP_RX, "RX");

        // Mid-count synchronous reset check
        repeat (100) @(negedge clk);
        rst = 1'b1;
        repeat (2) @(negedge clk);
        rst = 1'b0;

        wait_tick(1'b1, n);
        check("TX restart after reset", n, EXP_TX - 1);

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("%0d CHECKS FAILED", errors);

        $finish;
    end

    // Watchdog timeout (generous enough for 5 TX periods at 8 ns/cycle)
    initial begin
        #(EXP_TX * 8 * 6);
        $display("TIMEOUT: a tick never arrived");
        $finish;
    end
endmodule
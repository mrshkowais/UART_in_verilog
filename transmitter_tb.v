// Self-checking testbench for the UART transmitter.
// Uses a FREE-RUNNING tick (like baud_gen), so it catches start-bit alignment bugs.
// Checks every clock of every frame: idle, WAIT hold, start, 8 data bits (LSB first), stop.
// Run with N=8 for easy waveforms; also try N=13 (not a power of two).
`timescale 1ns/1ns
module tb_transmitter;
  parameter N = 8;                       // clocks per bit; tick is free-running
  reg clk = 0, rst = 1, tx_start = 0;
  reg [7:0] tx_data = 0;
  reg [15:0] c = 0;
  wire tx_enable = (c == N-1);
  wire tx, tx_busy;
  integer errors = 0, checks = 0;

  transmitter dut(.clk(clk), .rst(rst), .tx_enable(tx_enable), .tx_start(tx_start),
                  .tx_data(tx_data), .tx(tx), .tx_busy(tx_busy));
  always #5 clk = ~clk;
  always @(posedge clk) c <= (c == N-1) ? 0 : c + 1;

  initial begin
    $dumpfile("tb_transmitter.vcd");
    $dumpvars(0, tb_transmitter);
  end

  task chk(input cond, input [8*44-1:0] msg);
    begin
      checks = checks + 1;
      if (!cond) begin
        errors = errors + 1;
        if (errors <= 8) $display("FAIL t=%0t: %0s", $time, msg);
      end
    end
  endtask

  // Send one byte; tx_start is raised when the tick counter equals 'phase'.
  // poke=1 also pulses tx_start again in the middle of DATA (must be ignored).
  task send(input [7:0] b, input integer phase, input integer poke);
    integer k, j, t; reg e;
    begin
      @(negedge clk); while (c != phase) @(negedge clk);
      tx_data = b; tx_start = 1;
      @(negedge clk); tx_start = 0; tx_data = ~b;      // data changes after the request
      t = 0;
      while (tx !== 1'b0 && t < N + 3) begin
        chk(tx === 1'b1 && tx_busy === 1'b1, "waiting: tx high and busy high");
        @(negedge clk); t = t + 1;
      end
      chk(tx === 1'b0,  "start bit begins within one bit time");
      chk(c == 0,       "start bit begins on a tick boundary");
      for (k = 0; k < 10; k = k + 1) begin             // 0=start, 1..8=data, 9=stop
        e = (k == 0) ? 1'b0 : (k == 9) ? 1'b1 : b[k-1];
        for (j = 0; j < N; j = j + 1) begin
          tx_start = (poke && k == 4 && j == 2);
          tx_data  = tx_start ? (~b ^ 8'h0F) : ~b;
          chk(tx === e && tx_busy === 1'b1, "every clock of every bit is correct");
          @(negedge clk);
        end
      end
      tx_start = 0;
      chk(tx === 1'b1 && tx_busy === 1'b0, "idle right after the stop bit");
    end
  endtask

  task reset_test;
    begin
      @(negedge clk); while (c != 2) @(negedge clk);
      tx_data = 8'h3C; tx_start = 1; @(negedge clk); tx_start = 0;
      repeat (5*N) @(negedge clk);
      rst = 1; @(negedge clk);
      chk(tx === 1'b1 && tx_busy === 1'b0, "reset mid-frame returns to idle");
      @(negedge clk); rst = 0;
      repeat (3*N) @(negedge clk);
      chk(tx === 1'b1 && tx_busy === 1'b0, "stays idle after reset");
    end
  endtask

  integer p;
  reg [7:0] list [0:6];
  initial begin
    list[0]=8'h00; list[1]=8'hFF; list[2]=8'h55; list[3]=8'hAA;
    list[4]=8'h01; list[5]=8'h80; list[6]=8'h7E;
    repeat (3) @(negedge clk);
    chk(tx === 1'b1 && tx_busy === 1'b0, "idle during reset");
    rst = 0;
    repeat (2*N) @(negedge clk);
    chk(tx === 1'b1 && tx_busy === 1'b0, "idle line is high");
    for (p = 0; p < N; p = p + 1) send(8'h35, p, 0);      // every start phase
    for (p = 0; p < 7; p = p + 1) send(list[p], 3, 0);    // corner-case bytes
    send(8'h35, N-1, 1); send(8'hC3, 1, 1);               // tx_start while busy
    reset_test;
    send(8'h5A, 0, 0);                                    // recovers after reset
    if (errors == 0) $display("ALL TESTS PASSED (%0d checks, N=%0d)", checks, N);
    else             $display("%0d of %0d CHECKS FAILED (N=%0d)", errors, checks, N);
    $finish;
  end

  initial begin #(N*200000); $display("TIMEOUT: stuck"); $finish; end   // watchdog
endmodule
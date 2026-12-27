`timescale 1ns/1ps
// All 20 keys with contact bounce, short glitch, long hold, two keys at once.
module tb_keypad;
    reg clk, rst_n; wire [3:0] row_n; reg [4:0] col_n; wire [4:0] code; wire ev;
    reg [19:0] keys;                       // keys[row*5+col] = pressed
    integer r, c, k, events, errors, want;
    keypad_if #(.SCAN_DIV(8), .DEB_FRAMES(3)) dut (.clk(clk), .rst_n(rst_n), .row_n(row_n), .col_n(col_n), .key_code(code), .key_event(ev));
    always @(*) begin
        col_n = 5'h1F;
        for (r = 0; r < 4; r = r + 1) for (c = 0; c < 5; c = c + 1)
            if (keys[r*5+c] && !row_n[r]) col_n[c] = 1'b0;
    end
    initial clk = 0;
    always #10 clk = ~clk;
    always @(negedge clk) if (ev) events = events + 1;
    task bounce(input integer key, input final_v); integer j; begin
        for (j = 0; j < 12; j = j + 1) begin keys[key] = $random; repeat (5) @(negedge clk); end
        keys[key] = final_v;
    end endtask
    task check(input integer n, input integer cd); begin
        if (events != n || (n == 1 && code !== cd)) begin
            errors = errors + 1; $display("FAIL events=%0d (%0d) code=%h (%h)", events, n, code, cd);
        end
        events = 0;
    end endtask
    initial begin
        errors = 0; events = 0; keys = 0; rst_n = 0; #45 rst_n = 1;
        for (k = 0; k < 20; k = k + 1) begin
            want = (k % 5 == 4) ? 16 + k/5 : (k/5)*4 + k%5;
            bounce(k, 1'b1); repeat (1500) @(negedge clk);   // long hold: one event only
            bounce(k, 1'b0); repeat (400) @(negedge clk);
            check(1, want);
        end
        for (k = 0; k < 32; k = k + 1) begin                 // two-scan glitch, every phase
            keys[7] = 1; repeat (60) @(negedge clk); keys[7] = 0; repeat (301) @(negedge clk);
            check(0, 0);
        end
        keys[6] = 1; keys[8] = 1; repeat (600) @(negedge clk); check(0, 0);   // same row
        keys = 0; repeat (400) @(negedge clk);
        keys[1] = 1; keys[13] = 1; repeat (600) @(negedge clk); check(0, 0);  // two rows
        keys = 0; repeat (400) @(negedge clk); check(0, 0);
        $display("tb_keypad: %0d errors : %s", errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

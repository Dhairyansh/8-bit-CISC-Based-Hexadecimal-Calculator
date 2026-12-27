`timescale 1ns/1ps
// Whole calculator: real firmware, keys pressed on the matrix, result read back
// from the LED pins and compared with an integer model of the calculator.
module tb_calc_top;
    parameter RANDOM_TESTS = 300;
    parameter ADD = 16, SUB = 17, MUL = 18, EQ = 19;
    reg clk, rst_btn_n, clr_btn_n; wire [3:0] row_n, dig_n; reg [4:0] col_n;
    wire [6:0] seg; wire dp, waiting, fault;
    reg [19:0] keys; reg [7:0] lit [0:3];       // {dp, seg} seen on each digit
    integer r, c, errors, checks, i, a, b, o, o2, d, res;
    calc_top #(.SCAN_DIV(8), .DEB_FRAMES(3), .CLR_CLKS(50), .MUX_DIV(16)) dut (
        .clk(clk), .rst_btn_n(rst_btn_n), .clr_btn_n(clr_btn_n), .row_n(row_n), .col_n(col_n),
        .seg(seg), .dp(dp), .dig_n(dig_n), .cpu_waiting(waiting), .cpu_fault(fault));

    always @(*) begin
        col_n = 5'h1F;
        for (r = 0; r < 4; r = r + 1) for (c = 0; c < 5; c = c + 1)
            if (keys[r*5+c] && !row_n[r]) col_n[c] = 1'b0;
    end
    initial clk = 0;
    always #10 clk = ~clk;

    // ---- monitors that run all the time ----
    // Time 0 is skipped: clk going x -> 0 counts as a falling edge, and the
    // simulator may run this block before reset has reached the outputs.
    always @(negedge clk) if ($time > 0) begin
        case (dig_n)
            4'b1110: lit[0] = {dp, seg};
            4'b1101: lit[1] = {dp, seg};
            4'b1011: lit[2] = {dp, seg};
            4'b0111: lit[3] = {dp, seg};
            4'b1111: ;
            default: begin errors = errors + 1; $display("FAIL digit enables %b", dig_n); end
        endcase
        if (dut.mem_rd && dut.mem_wr) begin errors = errors + 1; $display("FAIL read and write together"); end
        if (dut.mem_wr && ^dut.data_bus === 1'bx) begin errors = errors + 1; $display("FAIL X written at %h", dut.addr_bus); end
        if (dut.mem_wr && !dut.cs_ram && !dut.cs_io) begin errors = errors + 1; $display("FAIL stray write at %h", dut.addr_bus); end
        if (fault) begin $display("FAIL cpu trapped"); $finish; end
    end

    function [6:0] glyph(input integer h);
        case (h)
            0: glyph = 7'h3F; 1: glyph = 7'h06; 2: glyph = 7'h5B; 3: glyph = 7'h4F;
            4: glyph = 7'h66; 5: glyph = 7'h6D; 6: glyph = 7'h7D; 7: glyph = 7'h07;
            8: glyph = 7'h7F; 9: glyph = 7'h6F; 10: glyph = 7'h77; 11: glyph = 7'h7C;
            12: glyph = 7'h39; 13: glyph = 7'h5E; 14: glyph = 7'h79; 15: glyph = 7'h71;
        endcase
    endfunction

    task settle; begin                           // CPU idle, then two display scans
        repeat (3) @(negedge clk);
        while (!waiting || dut.irq_req) @(negedge clk);
        repeat (140) @(negedge clk);
    end endtask
    task press(input integer code); integer k; begin
        k = (code >= 16) ? (code-16)*5 + 4 : (code/4)*5 + code%4;
        keys[k] = 1; repeat (250) @(negedge clk);
        keys[k] = 0; repeat (250) @(negedge clk);
    end endtask
    task hex2(input integer v); begin press(v / 16); press(v % 16); end endtask
    task clear; begin
        clr_btn_n = 0; repeat (120) @(negedge clk);
        clr_btn_n = 1; repeat (120) @(negedge clk);
    end endtask

    // Expect a signed value on the LEDs
    task show(input integer val, input [8*24:1] name);
        reg [31:0] want; integer m, k; begin
        settle;
        m = (val < 0) ? -val : val; want = 0; k = 0;
        want[7:0] = glyph(m % 16); m = m / 16; k = 1;
        while (m > 0) begin want[8*k +: 8] = glyph(m % 16); m = m / 16; k = k + 1; end
        if (val < 0) begin if (k < 4) want[8*k +: 8] = 8'h40; else want[31] = 1'b1; end
        compare(want, name);
    end endtask
    task compare(input [31:0] want, input [8*24:1] name); begin
        checks = checks + 1;
        if ({lit[3], lit[2], lit[1], lit[0]} !== want) begin
            errors = errors + 1;
            $display("FAIL %0s: LEDs %h %h %h %h, expected %h", name, lit[3], lit[2], lit[1], lit[0], want);
        end
        else if (name != "random") $display("  pass  %0s", name);
    end endtask
    task show_err(input [8*24:1] name); begin settle; compare(32'h00795050, name); end endtask
    task op3(input integer p, input integer f, input integer q); begin
        hex2(p); press(f); hex2(q); press(EQ);
    end endtask
    function integer calc(input integer p, input integer f, input integer q);
        calc = (f == ADD) ? p + q : (f == SUB) ? p - q : p * q;
    endfunction

    initial begin
        errors = 0; checks = 0; keys = 0; clr_btn_n = 1; rst_btn_n = 0;
        #105 rst_btn_n = 1;
        repeat (5) @(negedge clk);
        show(0, "reset shows 0");
        press(1);           show('h1,  "digit entry 1");
        press(10);          show('h1A, "digit entry 1A");
        press(ADD); hex2('h26); show('h26, "second operand");
        press(EQ);          show('h40, "1A + 26 = 40");
        press(EQ);          show('h40, "= again changes nothing");
        op3('hFF, ADD, 'h01); show('h100,  "FF + 01 = 100");
        op3('hFF, ADD, 'hFF); show('h1FE,  "FF + FF = 1FE");
        op3('h55, SUB, 'h20); show('h35,   "55 - 20 = 35");
        op3('h05, SUB, 'h0A); show(-5,     "05 - 0A = -5");
        op3('h00, SUB, 'hFF); show(-255,   "00 - FF = -FF");
        op3('h42, SUB, 'h42); show(0,      "42 - 42 = 0");
        op3('h12, MUL, 'h0A); show('hB4,   "12 x 0A = B4");
        op3('hFF, MUL, 'hFF); show('hFE01, "FF x FF = FE01");
        press(ADD);           show_err(    "FE01 + ... = Err");
        press(EQ);            show_err(    "= ignored after Err");
        op3('h00, MUL, 'hAB); show(0,      "digit recovers, 0 x AB");
        op3('h03, SUB, 'h05); press(MUL); hex2('h04); press(EQ); show(-8, "-2 x 4 = -8");
        press(ADD); hex2('h0A); press(EQ); show(2,   "-8 + A = 2");
        op3('h00, SUB, 'hFF); press(MUL); hex2('hFF); press(EQ);
        show(-65025, "-FF x FF = -FE01 (dp)");
        hex2('h10); press(ADD); hex2('h05); press(SUB); show('h15, "chain 10 + 5 shows 15");
        hex2('h01); press(EQ); show('h14, "... - 1 = 14");
        hex2('h09); press(ADD); press(SUB); hex2('h04); press(EQ); show(5, "operator replaced");
        press(1); press(2); press(3); show('h23, "third digit rolls");
        clear; show(0, "CLR interrupt");
        press(7); press(ADD); clear; press(EQ); show(0, "CLR cancels pending +");
        op3('h0F, ADD, 'h01); show('h10, "works after CLR");

        // CLR arriving while the KEY handler is running must win at the end
        keys[4] = 0; hex2('h08); press(ADD); hex2('h08);
        keys[19] = 1;                                   // '='
        while (waiting) @(negedge clk);
        repeat (40) @(negedge clk);
        force dut.clr_event = 1; @(negedge clk) release dut.clr_event;
        repeat (250) @(negedge clk); keys[19] = 0; repeat (250) @(negedge clk);
        show(0, "CLR during calculation");

        // reset in the middle of an entry
        hex2('h77); rst_btn_n = 0; #33 rst_btn_n = 1; show(0, "reset mid-entry");

        for (i = 0; i < RANDOM_TESTS; i = i + 1) begin  // a o b o2 d =
            a = $random & 255; b = $random & 255; d = $random & 255;
            o = 16 + ($random & 32'h7FFFFFFF) % 3; o2 = 16 + ($random & 32'h7FFFFFFF) % 3;
            op3(a, o, b); res = calc(a, o, b); show(res, "random");
            press(o2); hex2(d); press(EQ);
            if (res > 255 || res < -255) show(d, "random");   // Err, digits start anew
            else show(calc(res, o2, d), "random");
        end
        $display("tb_calc_top: %0d display checks, %0d errors : %s", checks, errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

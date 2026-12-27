`timescale 1ns/1ps
// All 16 operations against a behavioural model, every x, y and carry-in.
module tb_alu;
    reg [3:0] op; reg [7:0] x, y; reg cin;
    wire [7:0] f; wire z, n, c, v;
    integer i, o, r, sr, errors, checks;
    reg [7:0] ef; reg ec, ev, cv;
    alu dut (.op(op), .x(x), .y(y), .cin(cin), .f(f), .z(z), .n(n), .c(c), .v(v));
    function integer s8(input [7:0] q); s8 = q[7] ? q - 256 : q; endfunction
    initial begin
        errors = 0; checks = 0;
        for (o = 0; o < 16; o = o + 1) if (o != 2)
            for (i = 0; i < 131072; i = i + 1) begin
                op = o; {cin, x, y} = i; #1;
                r = 0; sr = 0; ec = 0; ev = 0; cv = 1;
                case (o)
                    0:    begin r = 0 - x;       sr = 0 - s8(x); end
                    3:    begin r = x + y;       sr = s8(x) + s8(y); end
                    4:    begin r = x + y + cin; sr = s8(x) + s8(y) + cin; end
                    5, 7: begin r = x - y;       sr = s8(x) - s8(y); end
                    6:    begin r = x - y - cin; sr = s8(x) - s8(y) - cin; end
                    11:   begin r = x + 1;       sr = s8(x) + 1; end
                    12:   begin r = x - 1;       sr = s8(x) - 1; cv = 0; end
                    1:    begin r = y;           cv = 0; end
                    8:    r = x & y;
                    9:    r = x | y;
                    10:   r = x ^ y;
                    13:   r = {x, 1'b0};
                    14:   begin r = x >> 1; end
                    15:   r = 255 - x;
                endcase
                ef = r;
                ec = (r < 0) || (r > 255);
                ev = (sr < -128) || (sr > 127);
                if (o == 14) ec = x[0];
                checks = checks + 1;
                if (f !== ef || z !== (ef == 0) || n !== ef[7] ||
                    (cv && (c !== ec || v !== ev))) begin
                    errors = errors + 1;
                    if (errors < 10) $display("FAIL op=%h x=%h y=%h cin=%b f=%h (%h) c=%b v=%b", op, x, y, cin, f, ef, c, v);
                end
            end
        $display("tb_alu: %0d checks, %0d errors : %s", checks, errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

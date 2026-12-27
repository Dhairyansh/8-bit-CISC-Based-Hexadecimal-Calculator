`timescale 1ns/1ps
// All 65536 products.
module tb_multiplier;
    reg clk, rst_n, start; reg [7:0] a, b; wire [15:0] p; wire done;
    integer i, t, errors;
    multiplier dut (.clk(clk), .rst_n(rst_n), .start(start), .a(a), .b(b), .p(p), .done(done));
    initial clk = 0;
    always #10 clk = ~clk;
    initial begin
        errors = 0; rst_n = 0; start = 0; a = 0; b = 0;
        #25 rst_n = 1;
        for (i = 0; i < 65536; i = i + 1) begin
            @(negedge clk) {a, b} = i; start = 1;
            @(negedge clk) start = 0;
            t = 0;
            while (!done && t < 20) begin @(negedge clk) t = t + 1; end
            if (p !== a * b || t != 8) begin
                errors = errors + 1;
                if (errors < 10) $display("FAIL %h*%h=%h after %0d", a, b, p, t);
            end
        end
        $display("tb_multiplier: 65536 products, %0d errors : %s", errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

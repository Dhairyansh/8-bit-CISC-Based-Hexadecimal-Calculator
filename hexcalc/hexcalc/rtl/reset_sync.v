// ---------------------------------------------------------------------------
// reset_sync.v : reset asserts at once, releases on a clock edge
// ---------------------------------------------------------------------------
module reset_sync (input clk, rst_btn_n, output rst_n);
    reg [1:0] r;
    always @(posedge clk or negedge rst_btn_n)
        if (!rst_btn_n) r <= 2'b00;
        else            r <= {r[0], 1'b1};
    assign rst_n = r[1];
endmodule

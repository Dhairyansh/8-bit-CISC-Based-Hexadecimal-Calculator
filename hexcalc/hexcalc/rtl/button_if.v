// ---------------------------------------------------------------------------
// button_if.v : synchroniser, debouncer and press detector for the CLR button
// ---------------------------------------------------------------------------
module button_if #(parameter DEB_CLKS = 1000000)(   // 20 ms at 50 MHz
    input      clk, rst_n, btn_n,
    output reg press                                // one-clock pulse
);
    reg        s1, s2, level;
    reg [20:0] count;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            s1 <= 1'b1; s2 <= 1'b1; level <= 1'b1; count <= 21'd0; press <= 1'b0;
        end
        else begin
            s1 <= btn_n;  s2 <= s1;  press <= 1'b0;
            if (s2 == level)
                count <= 21'd0;
            else if (count == DEB_CLKS-1) begin
                level <= s2;  count <= 21'd0;  press <= ~s2;
            end
            else
                count <= count + 21'd1;
        end
endmodule

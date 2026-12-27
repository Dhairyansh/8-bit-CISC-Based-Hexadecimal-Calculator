// ---------------------------------------------------------------------------
// multiplier.v : 8 x 8 -> 16 bit unsigned shift-and-add multiplier
// One adder, one multiplier bit per clock. Pulse 'start' for one clock; 'done'
// is high in the ninth clock after it, and 'p' then holds until the next start.
// ---------------------------------------------------------------------------
module multiplier (
    input             clk, rst_n, start,
    input       [7:0] a, b,
    output reg [15:0] p,        // {accumulator, remaining multiplier bits}
    output            done
);
    reg  [7:0] m;               // multiplicand
    reg  [3:0] count;
    reg        busy;
    wire [8:0] sum = {1'b0, p[15:8]} + (p[0] ? {1'b0, m} : 9'd0);

    assign done = busy && (count == 4'd0);

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            p <= 16'd0;  m <= 8'd0;  count <= 4'd0;  busy <= 1'b0;
        end
        else if (start) begin
            p <= {8'd0, b};  m <= a;  count <= 4'd8;  busy <= 1'b1;
        end
        else if (count != 4'd0) begin
            p     <= {sum, p[7:1]};      // add, then shift right
            count <= count - 4'd1;
        end
        else
            busy <= 1'b0;
endmodule

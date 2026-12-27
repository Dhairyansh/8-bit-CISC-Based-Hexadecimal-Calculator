// ---------------------------------------------------------------------------
// sram.v : 256 x 8 SRAM, registered read (maps to one block RAM in Quartus)
// ---------------------------------------------------------------------------
module sram (
    input            clk, we,
    input      [7:0] addr, din,
    output reg [7:0] dout
);
    reg [7:0] mem [0:255];
    always @(posedge clk) begin
        if (we) mem[addr] <= din;
        dout <= mem[addr];
    end
endmodule

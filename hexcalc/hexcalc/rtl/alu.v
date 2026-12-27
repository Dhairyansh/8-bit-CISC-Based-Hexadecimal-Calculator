// ---------------------------------------------------------------------------
// alu.v : 8-bit combinational ALU
// One 8-bit adder does ADD, ADC, SUB, SBB, CMP, INC, DEC and NEG. Only its
// operands and carry-in are changed (adder/subtractor with XOR-ed operand).
// After a subtraction C means BORROW, so C=1 after CMP means x < y (unsigned).
// ---------------------------------------------------------------------------
module alu (
    input      [3:0] op,
    input      [7:0] x,        // destination register
    input      [7:0] y,        // source operand
    input            cin,      // carry flag
    output reg [7:0] f,
    output           z, n,
    output reg       c, v
);
    // The codes for 1..A are the high nibble of the opcode itself.
    parameter LD  = 4'h1, ADD = 4'h3, ADC = 4'h4, SUB = 4'h5, SBB = 4'h6,
              CMP = 4'h7, AND = 4'h8, OR  = 4'h9, XOR = 4'hA,
              INC = 4'hB, DEC = 4'hC, SHL = 4'hD, SHR = 4'hE, NOT = 4'hF,
              NEG = 4'h0;

    reg  [7:0] p, q;           // adder operands
    reg        k, sub;         // adder carry-in, subtract flag
    wire [8:0] sum = {1'b0, p} + {1'b0, q} + {8'b0, k};

    // Adder operand selection
    always @(*) begin
        p = x;  q = y;  k = 1'b0;  sub = 1'b0;
        case (op)
            ADC:      k = cin;
            SUB, CMP: begin q = ~y;    k = 1'b1;  sub = 1'b1; end
            SBB:      begin q = ~y;    k = ~cin;  sub = 1'b1; end
            INC:      begin q = 8'h00; k = 1'b1;  end
            DEC:      q = 8'hFF;
            NEG:      begin p = 8'h00; q = ~x; k = 1'b1; sub = 1'b1; end
            default:  ;
        endcase
    end

    // Result selection
    always @(*) begin
        f = sum[7:0];
        c = sum[8] ^ sub;                       // carry, or borrow if sub
        v = (p[7] == q[7]) && (sum[7] != p[7]); // two's complement overflow
        case (op)
            LD:  begin f = y;             c = cin;  v = 1'b0; end
            AND: begin f = x & y;         c = 1'b0; v = 1'b0; end
            OR:  begin f = x | y;         c = 1'b0; v = 1'b0; end
            XOR: begin f = x ^ y;         c = 1'b0; v = 1'b0; end
            NOT: begin f = ~x;            c = 1'b0; v = 1'b0; end
            SHL: begin f = {x[6:0],1'b0}; c = x[7]; v = 1'b0; end
            SHR: begin f = {1'b0,x[7:1]}; c = x[0]; v = 1'b0; end
            default: ;
        endcase
    end

    assign z = (f == 8'h00);
    assign n = f[7];
endmodule

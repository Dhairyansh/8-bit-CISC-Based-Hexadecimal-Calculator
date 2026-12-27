// ---------------------------------------------------------------------------
// display_ctrl.v : registers and multiplexing for a common-cathode 4-digit LED
//
// Register 1 = magnitude low, 2 = magnitude high, 3 = {.., err, neg}
//   * leading zeros are blanked
//   * a minus sign goes in the digit just left of the number
//   * a negative number that needs all four digits has no digit free for the
//     sign, so the leftmost decimal point is lit instead
//   * err shows "Err"
// ---------------------------------------------------------------------------
module display_ctrl #(parameter MUX_DIV = 50000)(   // 1 ms per digit at 50 MHz
    input            clk, rst_n,
    input            we,
    input      [1:0] reg_sel,
    input      [7:0] din,
    output reg [6:0] seg,       // active high {g,f,e,d,c,b,a}
    output reg       dp,        // active high
    output reg [3:0] dig_n      // digit cathodes, active low
);
    reg [15:0] mag;
    reg        neg, err;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin mag <= 16'd0; neg <= 1'b0; err <= 1'b0; end
        else if (we)
            case (reg_sel)
                2'd1:    mag[7:0]   <= din;
                2'd2:    mag[15:8]  <= din;
                2'd3:    {err, neg} <= din[1:0];
                default: ;
            endcase

    reg [19:0] div;
    reg [1:0]  d;               // digit being shown, 0 = rightmost
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin div <= 20'd0; d <= 2'd0; end
        else if (div == MUX_DIV-1) begin div <= 20'd0; d <= d + 2'd1; end
        else div <= div + 20'd1;

    // position of the most significant non-zero digit
    wire [1:0] top = (mag[15:12] != 0) ? 2'd3 :
                     (mag[11:8]  != 0) ? 2'd2 :
                     (mag[7:4]   != 0) ? 2'd1 : 2'd0;

    reg  [3:0] nib;
    always @(*)
        case (d)
            2'd0: nib = mag[3:0];
            2'd1: nib = mag[7:4];
            2'd2: nib = mag[11:8];
            2'd3: nib = mag[15:12];
        endcase
    wire [6:0] hexseg;
    hex7seg u_hex (.h(nib), .seg(hexseg));

    reg [6:0] seg_c;
    always @(*)
        if (err)
            case (d)
                2'd2:       seg_c = 7'b1111001;     // E
                2'd1, 2'd0: seg_c = 7'b1010000;     // r
                default:    seg_c = 7'b0000000;
            endcase
        else if (d <= top)
            seg_c = hexseg;
        else if (neg && d == top + 2'd1)
            seg_c = 7'b1000000;                     // minus
        else
            seg_c = 7'b0000000;                     // blank

    // registered outputs: no glitches between digits
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin seg <= 7'd0; dp <= 1'b0; dig_n <= 4'hF; end
        else begin
            seg <= seg_c;
            dp  <= !err && neg && (top == 2'd3) && (d == 2'd3);
            case (d)
                2'd0: dig_n <= 4'b1110;
                2'd1: dig_n <= 4'b1101;
                2'd2: dig_n <= 4'b1011;
                2'd3: dig_n <= 4'b0111;
            endcase
        end
endmodule

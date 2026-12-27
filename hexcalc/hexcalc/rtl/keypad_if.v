// ---------------------------------------------------------------------------
// keypad_if.v : 4-row x 5-column matrix keypad scanner with debounce
//
//            col0 col1 col2 col3 col4       key code = {fn, row, col}
//     row0    0    1    2    3    +          digits 00-0F
//     row1    4    5    6    7    -          + 10,  - 11,  x 12,  = 13
//     row2    8    9    A    B    x
//     row3    C    D    E    F    =
//
// Rows are driven low one at a time. Columns have pull-ups, so a pressed key
// reads 0. A key is accepted once, after DEB_FRAMES identical full scans, and
// must be released for as long before another is accepted. Scans that see two
// or more keys are treated as "no valid key" and never produce an event.
// ---------------------------------------------------------------------------
module keypad_if #(
    parameter SCAN_DIV   = 50000,   // clocks per row  (1 ms at 50 MHz)
    parameter DEB_FRAMES = 5        // full scans      (5 x 4 ms = 20 ms)
)(
    input            clk, rst_n,
    output reg [3:0] row_n,
    input      [4:0] col_n,
    output reg [4:0] key_code,
    output reg       key_event
);
    // two-flip-flop synchroniser
    reg [4:0] s1, s2;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin s1 <= 5'h1F; s2 <= 5'h1F; end
        else        begin s1 <= col_n; s2 <= s1;    end

    reg [19:0] div;
    reg [1:0]  row;
    wire       tick = (div == SCAN_DIV-1);     // end of this row's slot

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin div <= 20'd0; row <= 2'd0; end
        else if (tick) begin div <= 20'd0; row <= row + 2'd1; end
        else div <= div + 20'd1;

    always @(*)
        case (row)
            2'd0: row_n = 4'b1110;
            2'd1: row_n = 4'b1101;
            2'd2: row_n = 4'b1011;
            2'd3: row_n = 4'b0111;
        endcase

    // encode this row
    reg [4:0] code;
    reg       hit, clash;
    always @(*) begin
        code = 5'd0;  hit = 1'b1;  clash = 1'b0;
        case (~s2)
            5'b00000: hit = 1'b0;
            5'b00001: code = {1'b0, row, 2'd0};
            5'b00010: code = {1'b0, row, 2'd1};
            5'b00100: code = {1'b0, row, 2'd2};
            5'b01000: code = {1'b0, row, 2'd3};
            5'b10000: code = {3'b100, row};
            default:  clash = 1'b1;
        endcase
    end

    // accumulate the four rows of one scan
    reg        f_hit, f_clash;
    reg  [4:0] f_code;
    wire       a_hit   = f_hit | hit;
    wire       a_clash = f_clash | clash | (f_hit & hit);
    wire [4:0] a_code  = hit ? code : f_code;
    wire       frame   = tick && (row == 2'd3);

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin f_hit <= 1'b0; f_clash <= 1'b0; f_code <= 5'd0; end
        else if (frame) begin f_hit <= 1'b0; f_clash <= 1'b0; end
        else if (tick) begin
            f_hit <= a_hit;  f_clash <= a_clash;  f_code <= a_code;
        end

    // debounce on whole scans
    reg [5:0] last;                     // {key seen, code} of previous scan
    reg [3:0] same;                     // identical scans so far
    reg       held;                     // key already reported
    wire [5:0] now = a_hit ? {1'b1, a_code} : 6'd0;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            last <= 6'd0; same <= 4'd0; held <= 1'b0;
            key_code <= 5'd0; key_event <= 1'b0;
        end
        else begin
            key_event <= 1'b0;
            if (frame) begin
                last <= now;
                if (a_clash || now != last)
                    same <= 4'd1;
                else if (same < DEB_FRAMES-1)
                    same <= same + 4'd1;
                else if (!now[5])
                    held <= 1'b0;                    // stable release
                else if (!held) begin
                    held <= 1'b1;                    // stable press
                    key_code  <= now[4:0];
                    key_event <= 1'b1;
                end
            end
        end
endmodule

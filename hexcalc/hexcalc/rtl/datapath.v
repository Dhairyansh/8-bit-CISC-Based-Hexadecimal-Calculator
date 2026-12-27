// ---------------------------------------------------------------------------
// datapath.v : registers, internal bus multiplexers, ALU and multiplier
// Internal buses:  X-bus (ALU left)  Y-bus (ALU right)  W-bus (write-back)
// Each is a multiplexer, so two sources can never drive one bus together.
// ---------------------------------------------------------------------------
module datapath (
    input             clk, rst_n,
    // external bus
    input       [7:0] din,
    output reg  [7:0] dout,
    output reg [11:0] addr,          // MAR
    // control
    input             ir_we, th_we, t_we,
    input             pc_inc, pc_we,
    input       [1:0] pc_sel,
    input             mar_we,
    input       [2:0] mar_sel,
    input             sp_inc, sp_dec,
    input             reg_we, wb_din,
    input             y_reg,
    input       [3:0] alu_op,
    input             zn_we, cv_we, flags_pop,
    input             mul_start, mul_we,
    input       [1:0] dout_sel,
    input             vec_clr,
    // status
    output reg  [7:0] ir,
    output            z, n, c, v,
    output            mul_done
);
    // mar_sel codes
    parameter M_PC = 3'd0, M_EA = 3'd1, M_X = 3'd2, M_SP = 3'd3, M_SP1 = 3'd4;
    // pc_sel codes
    parameter P_EA = 2'd0, P_RET = 2'd1, P_VEC = 2'd2;
    // dout_sel codes
    parameter D_REG = 2'd0, D_PCL = 2'd1, D_PCH = 2'd2;
    parameter RAM_PAGE = 4'h4;       // X and SP point into page 0x4xx

    reg  [7:0] a, b, x, sp, t;       // t  : operand / low address byte
    reg  [3:0] th;                   // th : high address nibble
    reg [11:0] pc;
    reg  [3:0] flags;                // {Z, N, C, V}
    assign {z, n, c, v} = flags;

    wire [1:0]  rr  = ir[3:2];       // register field: 0=A 1=B 2=X
    wire [7:0]  sp1 = sp + 8'd1;
    wire [11:0] ea  = {th, t};

    // ---- X-bus and Y-bus ----
    reg  [7:0] xbus;
    always @(*)
        case (rr)
            2'd0:    xbus = a;
            2'd1:    xbus = b;
            default: xbus = x;
        endcase
    wire [7:0] ybus = !y_reg ? t : (rr == 2'd0) ? b : a;

    // ---- ALU, multiplier and W-bus ----
    wire [7:0]  alu_f;
    wire        az, an, ac, av;
    wire [15:0] prod;
    alu        u_alu (.op(alu_op), .x(xbus), .y(ybus), .cin(c),
                      .f(alu_f), .z(az), .n(an), .c(ac), .v(av));
    multiplier u_mul (.clk(clk), .rst_n(rst_n), .start(mul_start),
                      .a(a), .b(ybus), .p(prod), .done(mul_done));
    wire [7:0] wbus = wb_din ? din : alu_f;

    // ---- programmer-visible registers ----
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            a <= 8'd0;  b <= 8'd0;  x <= 8'd0;
        end
        else if (mul_we)
            {b, a} <= prod;
        else if (reg_we)
            case (rr)
                2'd0:    a <= wbus;
                2'd1:    b <= wbus;
                default: x <= wbus;
            endcase

    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            flags <= 4'b0000;
        else if (flags_pop)
            flags <= din[7:4];
        else if (mul_we)
            flags <= {prod == 16'd0, prod[15], {2{prod[15:8] != 8'd0}}};
        else begin
            if (zn_we) flags[3:2] <= {az, an};
            if (cv_we) flags[1:0] <= {ac, av};
        end

    always @(posedge clk or negedge rst_n)
        if (!rst_n)       sp <= 8'hFF;
        else if (sp_inc)  sp <= sp1;
        else if (sp_dec)  sp <= sp - 8'd1;

    // ---- program counter ----
    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            pc <= 12'h000;
        else if (pc_we)
            case (pc_sel)
                P_EA:    pc <= ea;
                P_RET:   pc <= {th, din};
                default: pc <= vec_clr ? 12'h008 : 12'h004;
            endcase
        else if (pc_inc)
            pc <= pc + 12'd1;

    // ---- internal registers ----
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            ir <= 8'd0;  t <= 8'd0;  th <= 4'd0;  addr <= 12'd0;
        end
        else begin
            if (ir_we) ir <= din;
            if (t_we)  t  <= din;
            if (th_we) th <= din[3:0];
            if (mar_we)
                case (mar_sel)
                    M_PC:    addr <= pc;
                    M_EA:    addr <= ea;
                    M_X:     addr <= {RAM_PAGE, x};
                    M_SP:    addr <= {RAM_PAGE, sp};
                    default: addr <= {RAM_PAGE, sp1};
                endcase
        end

    // ---- data out ----
    always @(*)
        case (dout_sel)
            D_PCL:   dout = pc[7:0];
            D_PCH:   dout = {flags, pc[11:8]};
            default: dout = xbus;
        endcase
endmodule

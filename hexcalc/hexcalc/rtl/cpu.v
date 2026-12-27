// ---------------------------------------------------------------------------
// cpu.v : the 8-bit CISC microprocessor = control unit + datapath
// ---------------------------------------------------------------------------
module cpu (
    input         clk, rst_n,
    output [11:0] addr,
    input   [7:0] din,
    output  [7:0] dout,
    output        mem_rd, mem_wr,
    input         irq_req, irq_is_clr,
    output        irq_ack, irq_ack_clr,   // acknowledge, and which source
    output        waiting, fault
);
    wire [7:0] ir;
    wire       z, n, c, v, mul_done;
    wire       ir_we, th_we, t_we, pc_inc, pc_we, mar_we, sp_inc, sp_dec;
    wire       reg_we, wb_din, y_reg, zn_we, cv_we, flags_pop;
    wire       mul_start, mul_we, vec_clr;
    wire [1:0] pc_sel, dout_sel;
    wire [2:0] mar_sel;
    wire [3:0] alu_op;
    assign irq_ack_clr = vec_clr;

    control_unit u_ctrl (
        .clk(clk), .rst_n(rst_n), .ir(ir), .z(z), .n(n), .c(c), .v(v),
        .mul_done(mul_done), .irq_req(irq_req), .irq_is_clr(irq_is_clr),
        .irq_ack(irq_ack), .mem_rd(mem_rd), .mem_wr(mem_wr),
        .ir_we(ir_we), .th_we(th_we), .t_we(t_we), .pc_inc(pc_inc),
        .pc_we(pc_we), .pc_sel(pc_sel), .mar_we(mar_we), .mar_sel(mar_sel),
        .sp_inc(sp_inc), .sp_dec(sp_dec), .reg_we(reg_we), .wb_din(wb_din),
        .y_reg(y_reg), .alu_op(alu_op), .zn_we(zn_we), .cv_we(cv_we),
        .flags_pop(flags_pop), .mul_start(mul_start), .mul_we(mul_we),
        .dout_sel(dout_sel), .vec_clr(vec_clr),
        .waiting(waiting), .fault(fault));

    datapath u_dp (
        .clk(clk), .rst_n(rst_n), .din(din), .dout(dout), .addr(addr),
        .ir_we(ir_we), .th_we(th_we), .t_we(t_we), .pc_inc(pc_inc),
        .pc_we(pc_we), .pc_sel(pc_sel), .mar_we(mar_we), .mar_sel(mar_sel),
        .sp_inc(sp_inc), .sp_dec(sp_dec), .reg_we(reg_we), .wb_din(wb_din),
        .y_reg(y_reg), .alu_op(alu_op), .zn_we(zn_we), .cv_we(cv_we),
        .flags_pop(flags_pop), .mul_start(mul_start), .mul_we(mul_we),
        .dout_sel(dout_sel), .vec_clr(vec_clr),
        .ir(ir), .z(z), .n(n), .c(c), .v(v), .mul_done(mul_done));
endmodule

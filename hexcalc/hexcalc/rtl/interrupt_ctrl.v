// ---------------------------------------------------------------------------
// interrupt_ctrl.v : two latched interrupt requests with fixed priority
// CLR (vector 0x008) beats KEY (vector 0x004). A request stays pending until
// the CPU acknowledges it, so none is lost while another is being served.
// ---------------------------------------------------------------------------
module interrupt_ctrl (
    input  clk, rst_n,
    input  key_event, clr_event,    // one-clock pulses
    input  ack, ack_clr,
    output irq_req, irq_is_clr
);
    reg key_pend, clr_pend;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            key_pend <= 1'b0;  clr_pend <= 1'b0;
        end
        else begin
            key_pend <= key_event | (key_pend & ~(ack & ~ack_clr));
            clr_pend <= clr_event | (clr_pend & ~(ack &  ack_clr));
        end
    assign irq_req    = key_pend | clr_pend;
    assign irq_is_clr = clr_pend;
endmodule

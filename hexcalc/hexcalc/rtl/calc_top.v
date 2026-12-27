// ---------------------------------------------------------------------------
// calc_top.v : hexadecimal calculator system (top-level entity)
// ---------------------------------------------------------------------------
module calc_top #(
    parameter SCAN_DIV   = 50000,
    parameter DEB_FRAMES = 5,
    parameter CLR_CLKS   = 1000000,
    parameter MUX_DIV    = 50000
)(
    input        clk,            // 50 MHz
    input        rst_btn_n,      // reset, active low
    input        clr_btn_n,      // CLR button, active low (interrupt)
    output [3:0] row_n,          // keypad rows
    input  [4:0] col_n,          // keypad columns, pulled up
    output [6:0] seg,
    output       dp,
    output [3:0] dig_n,
    output       cpu_waiting,    // CPU asleep, waiting for a key
    output       cpu_fault       // illegal opcode trap
);
    wire        rst_n;
    wire [11:0] addr_bus;
    wire  [7:0] data_bus;        // shared bidirectional system data bus
    wire  [7:0] cpu_dout, rom_dout, ram_dout;
    wire  [4:0] key_code;
    wire        mem_rd, mem_wr, cs_rom, cs_ram, cs_io, cs_none;
    wire        key_event, clr_event, irq_req, irq_is_clr, irq_ack, irq_ack_clr;

    reset_sync u_rst (.clk(clk), .rst_btn_n(rst_btn_n), .rst_n(rst_n));

    // ---- system data bus: the only tri-state bus, all drivers listed here ----
    // Chip selects are one-hot and mem_rd / mem_wr are never high together, so
    // at most one driver is on. Quartus turns this into a multiplexer.
    assign data_bus = mem_wr             ? cpu_dout         : 8'bz;
    assign data_bus = (mem_rd & cs_rom)  ? rom_dout         : 8'bz;
    assign data_bus = (mem_rd & cs_ram)  ? ram_dout         : 8'bz;
    assign data_bus = (mem_rd & cs_io)   ? {3'b0, key_code} : 8'bz;
    assign data_bus = (mem_rd & cs_none) ? 8'hFF            : 8'bz;

    cpu u_cpu (.clk(clk), .rst_n(rst_n), .addr(addr_bus), .din(data_bus),
               .dout(cpu_dout), .mem_rd(mem_rd), .mem_wr(mem_wr),
               .irq_req(irq_req), .irq_is_clr(irq_is_clr),
               .irq_ack(irq_ack), .irq_ack_clr(irq_ack_clr),
               .waiting(cpu_waiting), .fault(cpu_fault));

    addr_decoder u_dec (.addr(addr_bus), .cs_rom(cs_rom), .cs_ram(cs_ram),
                        .cs_io(cs_io), .cs_none(cs_none));

    flash_rom u_rom (.clk(clk), .addr(addr_bus[9:0]), .dout(rom_dout));
    sram      u_ram (.clk(clk), .we(mem_wr & cs_ram), .addr(addr_bus[7:0]),
                     .din(data_bus), .dout(ram_dout));

    keypad_if #(.SCAN_DIV(SCAN_DIV), .DEB_FRAMES(DEB_FRAMES)) u_key (
               .clk(clk), .rst_n(rst_n), .row_n(row_n), .col_n(col_n),
               .key_code(key_code), .key_event(key_event));
    button_if #(.DEB_CLKS(CLR_CLKS)) u_clr (
               .clk(clk), .rst_n(rst_n), .btn_n(clr_btn_n), .press(clr_event));

    interrupt_ctrl u_irq (.clk(clk), .rst_n(rst_n),
               .key_event(key_event), .clr_event(clr_event),
               .ack(irq_ack), .ack_clr(irq_ack_clr),
               .irq_req(irq_req), .irq_is_clr(irq_is_clr));

    display_ctrl #(.MUX_DIV(MUX_DIV)) u_disp (
               .clk(clk), .rst_n(rst_n), .we(mem_wr & cs_io),
               .reg_sel(addr_bus[1:0]), .din(data_bus),
               .seg(seg), .dp(dp), .dig_n(dig_n));
endmodule

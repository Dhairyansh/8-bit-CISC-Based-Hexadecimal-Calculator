`timescale 1ns/1ps
// Runs asm/isa_test.asm on the CPU with ROM, SRAM and interrupt controller.
module tb_cpu;
    reg clk, rst_n, key_event, clr_event;
    wire [11:0] addr; wire [7:0] dout, rom_q, ram_q; reg [7:0] din;
    wire rd, wr, req, isclr, ack, ackclr, waiting, fault;
    wire cs_rom, cs_ram, cs_io, cs_none;
    integer errors, i, cycles; reg [7:0] exp [0:24];
    cpu dut (.clk(clk), .rst_n(rst_n), .addr(addr), .din(din), .dout(dout), .mem_rd(rd), .mem_wr(wr),
             .irq_req(req), .irq_is_clr(isclr), .irq_ack(ack), .irq_ack_clr(ackclr), .waiting(waiting), .fault(fault));
    interrupt_ctrl ic (.clk(clk), .rst_n(rst_n), .key_event(key_event), .clr_event(clr_event),
             .ack(ack), .ack_clr(ackclr), .irq_req(req), .irq_is_clr(isclr));
    addr_decoder d (.addr(addr), .cs_rom(cs_rom), .cs_ram(cs_ram), .cs_io(cs_io), .cs_none(cs_none));
    isa_test_rom rom (.clk(clk), .addr(addr[9:0]), .dout(rom_q));
    sram ram (.clk(clk), .we(wr & cs_ram), .addr(addr[7:0]), .din(dout), .dout(ram_q));
    always @(*) din = !rd ? 8'hxx : cs_rom ? rom_q : cs_ram ? ram_q : 8'hFF;
    initial clk = 0;
    always #10 clk = ~clk;
    task expect_byte(input [7:0] a, input [7:0] e);
        if (ram.mem[a] !== e) begin
            errors = errors + 1; $display("FAIL [4%h] = %h, expected %h", a, ram.mem[a], e);
        end
    endtask
    initial begin
        errors = 0; key_event = 0; clr_event = 0; rst_n = 0; cycles = 0;
        exp[0]=8'h5A; exp[1]=8'h5A; exp[2]=8'h10; exp[3]=8'h03; exp[4]=8'hFB; exp[5]=8'h0E;
        exp[6]=8'h48; exp[7]=8'hCF; exp[8]=8'h30; exp[9]=8'h02; exp[10]=8'h01; exp[11]=8'h40;
        exp[12]=8'hF0; exp[13]=8'hFF; exp[14]=8'hFF; exp[15]=8'h01; exp[16]=8'hFE; exp[17]=8'hB4;
        exp[18]=8'h0E; exp[19]=8'h02; exp[20]=8'h77; exp[21]=8'h01; exp[22]=8'hFF; exp[23]=8'h11; exp[24]=8'h22;
        #45 rst_n = 1;
        // both requests together, while interrupts are still disabled
        repeat (20) @(negedge clk);
        key_event = 1; clr_event = 1; @(negedge clk) key_event = 0; clr_event = 0;
        while (!waiting && !fault && cycles < 20000) begin @(negedge clk) cycles = cycles + 1; end
        for (i = 0; i < 25; i = i + 1) expect_byte(8'h10 + i, exp[i]);
        expect_byte(8'h30, 8'h21);                     // CLR served first, then KEY
        if (!waiting) begin errors = errors + 1; $display("FAIL never reached WAI"); end
        repeat (50) @(negedge clk);
        if (!waiting) begin errors = errors + 1; $display("FAIL woke without a request"); end
        key_event = 1; @(negedge clk) key_event = 0;
        while (!fault && cycles < 40000) begin @(negedge clk) cycles = cycles + 1; end
        expect_byte(8'h30, 8'h11);
        expect_byte(8'hF0, 8'hA5);
        if (!fault) begin errors = errors + 1; $display("FAIL illegal opcode did not trap"); end
        if (dut.u_dp.sp !== 8'hFF) begin errors = errors + 1; $display("FAIL stack not balanced"); end
        rst_n = 0; #3;                                 // reset must work between clocks
        if (fault || dut.u_dp.pc !== 0 || req) begin errors = errors + 1; $display("FAIL reset"); end
        $display("tb_cpu: %0d errors : %s", errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

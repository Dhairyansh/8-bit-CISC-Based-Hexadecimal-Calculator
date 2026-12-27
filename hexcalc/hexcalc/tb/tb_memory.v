`timescale 1ns/1ps
// Decoder over the whole address space, SRAM write/read of every byte, ROM.
module tb_memory;
    reg clk, we; reg [11:0] addr; reg [7:0] din;
    wire [7:0] ram_q, rom_q; wire cs_rom, cs_ram, cs_io, cs_none;
    integer i, errors;
    addr_decoder d (.addr(addr), .cs_rom(cs_rom), .cs_ram(cs_ram), .cs_io(cs_io), .cs_none(cs_none));
    sram s (.clk(clk), .we(we & cs_ram), .addr(addr[7:0]), .din(din), .dout(ram_q));
    flash_rom r (.clk(clk), .addr(addr[9:0]), .dout(rom_q));
    initial clk = 0;
    always #10 clk = ~clk;
    task check(input ok, input [8*12:1] what);
        if (!ok) begin errors = errors + 1; $display("FAIL %0s at %h", what, addr); end
    endtask
    initial begin
        errors = 0; we = 0; din = 0; addr = 0;
        for (i = 0; i < 4096; i = i + 1) begin
            addr = i; #1;
            check(cs_rom  === (i < 1024), "cs_rom");
            check(cs_ram  === (i >= 1024 && i < 1280), "cs_ram");
            check(cs_io   === (i >= 2048 && i < 2052), "cs_io");
            check(cs_rom + cs_ram + cs_io + cs_none == 1, "one-hot");
        end
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk) addr = 12'h400 + i; din = (i * 7) ^ 8'h5A; we = 1;
        end
        @(negedge clk) addr = 12'h010; din = 8'h00;   // write to ROM space: no effect
        @(negedge clk) we = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(negedge clk) addr = 12'h400 + i;
            @(negedge clk) check(ram_q === (((i * 7) ^ 8'h5A) & 8'hFF), "sram");
        end
        @(negedge clk) addr = 12'h000;
        @(negedge clk) check(rom_q === 8'hE0, "rom reset");  // JMP
        @(negedge clk) addr = 12'h3FF;
        @(negedge clk) check(rom_q === 8'hFF, "rom blank");
        $display("tb_memory: %0d errors : %s", errors, errors ? "FAIL" : "PASS");
        $finish;
    end
endmodule

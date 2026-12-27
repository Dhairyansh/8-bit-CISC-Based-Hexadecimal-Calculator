// ---------------------------------------------------------------------------
// addr_decoder.v : full decode of the 4 KB address space
//   000-3FF Flash ROM (1 KB)    400-4FF SRAM (256 B)
//   800-803 I/O registers       everything else: unmapped (reads as 0xFF)
// ---------------------------------------------------------------------------
module addr_decoder (
    input  [11:0] addr,
    output        cs_rom, cs_ram, cs_io, cs_none
);
    assign cs_rom  = (addr[11:10] == 2'b00);
    assign cs_ram  = (addr[11:8]  == 4'h4);
    assign cs_io   = (addr[11:2]  == 10'b1000_0000_00);
    assign cs_none = ~(cs_rom | cs_ram | cs_io);
endmodule

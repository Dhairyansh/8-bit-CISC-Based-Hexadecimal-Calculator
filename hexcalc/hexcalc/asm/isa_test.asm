; isa_test.asm : exercises every instruction and addressing mode.
; Results go to 0x410 upward; tb_cpu.v holds the expected values.
; X is the output pointer except where noted. PASS marker 0xA5 at 0x4F0.
        ORG 0x000
        JMP MAIN
        ORG 0x004
        JMP KISR
        ORG 0x008
        JMP CISR
MAIN:   LD X, #0x10
        LD A, #0x5A         ; 10 LD imm, ST [X]
        ST A, [X]
        INC X
        LD B, A             ; 11 register moves
        LD A, #0
        LD A, B
        ST B, [X]
        INC X
        LD A, #0xF0         ; 12 ADD imm with carry out
        ADD A, #0x20
        ST A, [X]
        INC X
        LD A, #1            ; 13 ADC uses that carry; LD must keep it
        ADC A, #1
        ST A, [X]
        INC X
        LD A, #0x05         ; 14 SUB with borrow
        SUB A, #0x0A
        ST A, [X]
        INC X
        LD A, #0x10         ; 15 SBB uses that borrow
        SBB A, #0x01
        ST A, [X]
        INC X
        LD A, #0xCC         ; 16 AND direct
        AND A, [0x410]
        ST A, [X]
        INC X
        LD A, #0xC0         ; 17 OR reg
        LD B, #0x0F
        OR A, B
        ST A, [X]
        INC X
        XOR A, #0xFF        ; 18 XOR
        ST A, [X]
        INC X
        LD A, #0x81         ; 19 SHL
        SHL A
        ST A, [X]
        INC X
        LD A, #0            ; 1A bit shifted out went to C
        ADC A, #0
        ST A, [X]
        INC X
        LD A, #0x81         ; 1B SHR
        SHR A
        ST A, [X]
        INC X
        LD A, #0x0F         ; 1C NOT
        NOT A
        ST A, [X]
        INC X
        LD A, #0x01         ; 1D NEG
        NEG A
        ST A, [X]
        INC X
        LD A, #0xFF         ; INC must keep C (now 1 after NEG)
        INC A
        JNC BAD
        LD B, #0            ; 1E DEC wraps
        DEC B
        ST B, [X]
        INC X
        LD A, #0xFF         ; 1F,20 MUL imm: FF*FF = FE01
        MUL A, #0xFF
        ST A, [X]
        INC X
        ST B, [X]
        INC X
        LD A, #0x12         ; 21 MUL reg: 12*0A = B4
        LD B, #0x0A
        MUL A, B
        ST A, [X]
        INC X
        LD A, #3            ; 22 MUL direct: 3*5A = 10E
        MUL A, [0x410]
        ST A, [X]
        INC X
        LD A, #7            ; 23 PUSH / POP order
        LD B, #9
        PUSH A
        PUSH B
        POP A
        POP B
        SUB A, B
        ST A, [X]
        INC X
        CALL SUBR           ; 24 CALL / RET
        ST A, [X]
        INC X
        LD B, #0            ; 25 every conditional jump, taken and not taken
        LD A, #0
        JZ J1
        JMP BAD
J1:     JNZ BAD
        LD A, #0x80
        JN J2
        JMP BAD
J2:     JP BAD
        ADD A, #0x80        ; 00, C=1, V=1
        JC J3
        JMP BAD
J3:     JNC BAD
        LD A, #0x3C         ; LD must keep C and V
        JNC BAD
        JV J4
        JMP BAD
J4:     LD A, #1
        JP J5
        JMP BAD
J5:     JNZ J6
        JMP BAD
J6:     CMP A, #1
        JNZ BAD
        JNC J7
        JMP BAD
J7:     JC BAD
        JV BAD
        JN BAD
        CMP A, #2           ; 1 < 2 unsigned
        JNC BAD
        ST A, [X]           ; CMP must not change A
        INC X
        LD A, [0x900]       ; 26 unmapped address reads FF
        ST A, [X]
        LD A, #0
        ST A, [0x430]       ; interrupt log
        ST A, [0x431]
        LD A, #0x11         ; flags and A must survive the interrupts
        LD B, #0x22
        CMP A, #0x33        ; C=1
        EI                  ; both requests are pending by now
        NOP
        JNC BAD
        ST A, [0x427]
        ST B, [0x428]
        WAI                 ; testbench sends one more KEY request
        DI
        LD A, #0xA5
        ST A, [0x4F0]
        DB 0xF0             ; illegal opcode: must trap
BAD:    LD A, #0xEE
        ST A, [0x4F0]
        DB 0xF0
SUBR:   LD A, #0x77
        RET
; log = log * 16 + id : proves order and count
KISR:   PUSH A
        LD A, [0x430]
        SHL A
        SHL A
        SHL A
        SHL A
        OR A, #1
        ST A, [0x430]
        POP A
        RETI
CISR:   PUSH A
        LD A, [0x430]
        SHL A
        SHL A
        SHL A
        SHL A
        OR A, #2
        ST A, [0x430]
        POP A
        RETI

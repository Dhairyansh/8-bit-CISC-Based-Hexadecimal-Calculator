; ---------------------------------------------------------------------------
; calc.asm : calculator firmware
; The main program only sleeps. Each key press is handled completely inside
; the KEY interrupt. CLR waits for that handler to end, so a clear can never
; land in the middle of a calculation.
; Values are held as sign and magnitude: OPA with SGA, result RESH:RESL, RSG.
; ---------------------------------------------------------------------------
KEY     EQU 0x800       ; read : last key code
DLO     EQU 0x801       ; write: display magnitude, low byte
DHI     EQU 0x802       ; write: display magnitude, high byte
DCTL    EQU 0x803       ; write: bit0 = minus, bit1 = Err

OPA     EQU 0x400       ; first operand, magnitude
SGA     EQU 0x401       ; first operand, sign (1 = negative)
OPB     EQU 0x402       ; second operand
HASB    EQU 0x403       ; 1 once a digit of the second operand is entered
OP      EQU 0x404       ; 10 add, 11 subtract, 12 multiply
STATE   EQU 0x405       ; 0 first operand, 1 second, 2 result, 3 error
RESL    EQU 0x406
RESH    EQU 0x407
RSG     EQU 0x408

        ORG 0x000
        JMP START       ; reset vector
        ORG 0x004
        JMP KEYISR      ; interrupt vector, keypad
        ORG 0x008
        JMP CLRISR      ; interrupt vector, CLR button

START:  CALL CLEAR
        EI
IDLE:   WAI
        JMP IDLE

; ---- CLR interrupt --------------------------------------------------------
CLRISR: PUSH A
        CALL CLEAR
        POP A
        RETI

CLEAR:  LD A, #0
        ST A, [OPA]
        ST A, [SGA]
        ST A, [OPB]
        ST A, [HASB]
        ST A, [STATE]
        ST A, [RESH]
        ST A, [DLO]
        ST A, [DHI]
        ST A, [DCTL]
        RET

; ---- KEY interrupt --------------------------------------------------------
KEYISR: PUSH A
        PUSH B
        PUSH X
        LD A, [KEY]
        CMP A, #0x10
        JNC FUNC        ; code >= 10: function key

        LD B, A         ; ---- hex digit ----
        LD A, [STATE]
        CMP A, #2
        JC DIG1
        CALL CLEAR      ; digit after a result or Err: new calculation
DIG1:   LD X, #OPA      ; X -> operand being entered
        LD A, [STATE]
        JZ DIG2
        LD X, #OPB
        ST A, [HASB]    ; A is 1 here
DIG2:   LD A, [X]       ; operand = operand * 16 + digit
        SHL A
        SHL A
        SHL A
        SHL A
        OR A, B
        ST A, [X]
        ST A, [DLO]
        LD A, #0
        ST A, [DHI]
        ST A, [DCTL]
KEYX:   POP X
        POP B
        POP A
        RETI

FUNC:   LD B, A
        LD A, [STATE]
        CMP A, #3
        JZ KEYX         ; after Err only a digit or CLR is accepted
        CMP B, #0x13
        JZ EQUALS

        CMP A, #1       ; ---- operator key ----
        JNZ CHKRES
        LD A, [HASB]
        JZ SETOP        ; no second operand yet: just change the operator
        PUSH B
        CALL COMPUTE    ; chained: 1 + 2 + ...
        POP B
CHKRES: LD A, [RESH]    ; result can continue only if it fits in 8 bits
        JNZ ERROR
SETOP:  ST B, [OP]
        LD A, #0
        ST A, [OPB]
        ST A, [HASB]
        LD A, #1
        ST A, [STATE]
        JMP KEYX

EQUALS: LD A, [HASB]    ; ---- equals key ----
        JZ KEYX
        CALL COMPUTE
        LD A, #0
        ST A, [HASB]
        LD A, #2
        ST A, [STATE]
        JMP KEYX

ERROR:  LD A, #3
        ST A, [STATE]
        LD A, #2
        ST A, [DCTL]
        JMP KEYX

; ---- COMPUTE: result = OPA op OPB, shown and copied back to OPA -----------
COMPUTE:
        LD A, [OP]
        CMP A, #0x12
        JZ DOMUL
        AND A, #1       ; 0 add, 1 subtract
        XOR A, [SGA]    ; effective operation on the magnitudes
        JNZ DIFF

        LD A, [OPA]     ; ---- add magnitudes, keep sign of A ----
        ADD A, [OPB]
        ST A, [RESL]
        LD A, #0
        ADC A, #0
        ST A, [RESH]
        LD A, [SGA]
        JMP FINISH

DIFF:   LD B, [SGA]     ; ---- subtract magnitudes ----
        LD A, [OPA]
        SUB A, [OPB]
        JNC DIFF1
        NEG A           ; borrow: take magnitude, flip sign
        XOR B, #1
DIFF1:  ST A, [RESL]
        LD A, #0
        ST A, [RESH]
        LD A, B
        JMP FINISH

DOMUL:  LD A, [OPA]     ; ---- multiply magnitudes: B:A = A * OPB ----
        MUL A, [OPB]
        ST A, [RESL]
        ST B, [RESH]
        LD A, [SGA]

FINISH: ST A, [RSG]     ; A = sign of the result
        LD A, [RESL]
        OR A, [RESH]
        JNZ SHOW
        ST A, [RSG]     ; zero is never negative
SHOW:   LD A, [RESL]
        ST A, [OPA]
        ST A, [DLO]
        LD A, [RESH]
        ST A, [DHI]
        LD A, [RSG]
        ST A, [SGA]
        ST A, [DCTL]
        RET

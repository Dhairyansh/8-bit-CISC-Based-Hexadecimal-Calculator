// ---------------------------------------------------------------------------
// control_unit.v : multi-cycle control FSM (fetch, decode, execute, interrupt)
// Every memory read takes two states, *1 and *2, because the ROM and SRAM have
// registered outputs. Data is captured at the end of the *2 state.
// ---------------------------------------------------------------------------
module control_unit (
    input            clk, rst_n,
    input      [7:0] ir,
    input            z, n, c, v,
    input            mul_done,
    input            irq_req, irq_is_clr,
    output reg       irq_ack,
    output reg       mem_rd, mem_wr,
    output reg       ir_we, th_we, t_we, pc_inc, pc_we,
    output reg [1:0] pc_sel,
    output reg       mar_we,
    output reg [2:0] mar_sel,
    output reg       sp_inc, sp_dec, reg_we, wb_din,
    output           y_reg,
    output reg [3:0] alu_op,
    output reg       zn_we, cv_we, flags_pop, mul_start, mul_we,
    output reg [1:0] dout_sel,
    output reg       vec_clr,        // interrupt being entered: 1=CLR, 0=KEY
    output           waiting, fault
);
    parameter FETCH0 = 5'd0,  FETCH1 = 5'd1,  FETCH2 = 5'd2,  DECODE = 5'd3,
              IMM1   = 5'd4,  IMM2   = 5'd5,
              ADH1   = 5'd6,  ADH2   = 5'd7,  ADL0   = 5'd8,  ADL1   = 5'd9,
              ADL2   = 5'd10, ABS    = 5'd11,
              MRD1   = 5'd12, MRD2   = 5'd13, MWR    = 5'd14, EXEC   = 5'd15,
              MUL1   = 5'd16, MUL2   = 5'd17,
              PUSH0  = 5'd18, POP0   = 5'd19, POP1   = 5'd20, POP2   = 5'd21,
              CALL0  = 5'd22, CALL1  = 5'd23, CALL2  = 5'd24,
              RET0   = 5'd25, RET1   = 5'd26, RET2   = 5'd27, RET3   = 5'd28,
              RET4   = 5'd29, SLEEP  = 5'd30, TRAP   = 5'd31;

    reg [4:0] state, next;
    reg       ie, ie_set, ie_clr;    // interrupt enable flag
    reg       in_int, int_take;      // 1 while CALL0..2 serve an interrupt

    // ---- instruction decode ----
    wire [3:0] grp  = ir[7:4];
    wire [1:0] rr   = ir[3:2];
    wire [1:0] mode = ir[1:0];
    wire is_ld   = (grp == 4'h1);
    wire is_st   = (grp == 4'h2);
    wire is_cmp  = (grp == 4'h7);
    wire is_mul  = (grp == 4'hB);
    wire is_src  = (grp >= 4'h1) && (grp <= 4'hB);     // has a source operand
    wire is_un   = (grp == 4'hC) || (grp == 4'hD);     // single-register op
    wire is_jmp  = (grp == 4'hE) && (ir[3:0] <= 4'h7);
    wire is_call = (ir == 8'hE8);
    wire is_reti = (ir == 8'h0E);
    wire bad_src = (rr == 2'd3) || (is_st && !mode[1]) || (is_mul && rr != 2'd0);
    wire bad_un  = (rr == 2'd3) || (grp == 4'hD && mode[1]);

    assign y_reg   = (mode == 2'b01);                  // register mode
    assign waiting = (state == SLEEP);
    assign fault   = (state == TRAP);

    reg take;                                          // jump condition
    always @(*)
        case (ir[2:0])
            3'd0: take = 1'b1;     // JMP
            3'd1: take = z;        // JZ
            3'd2: take = ~z;       // JNZ
            3'd3: take = c;        // JC
            3'd4: take = ~c;       // JNC
            3'd5: take = n;        // JN
            3'd6: take = ~n;       // JP
            3'd7: take = v;        // JV
        endcase

    always @(*) begin                                  // ALU function
        alu_op = grp;
        if (grp == 4'hC)
            case (mode)
                2'd0: alu_op = 4'hB;   // INC
                2'd1: alu_op = 4'hC;   // DEC
                2'd2: alu_op = 4'hD;   // SHL
                2'd3: alu_op = 4'hE;   // SHR
            endcase
        else if (grp == 4'hD)
            alu_op = mode[0] ? 4'h0 : 4'hF;            // NEG : NOT
    end

    // ---- state and interrupt registers ----
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            state <= FETCH0;  ie <= 1'b0;  in_int <= 1'b0;  vec_clr <= 1'b0;
        end
        else begin
            state <= next;
            if (ie_set)      ie <= 1'b1;
            else if (ie_clr) ie <= 1'b0;
            if (state == FETCH0) begin
                in_int  <= int_take;
                vec_clr <= irq_is_clr;
            end
        end

    // ---- next state and control outputs ----
    always @(*) begin
        next = state;
        mem_rd = 0; mem_wr = 0; irq_ack = 0;
        ir_we = 0; th_we = 0; t_we = 0; pc_inc = 0; pc_we = 0; pc_sel = 2'd0;
        mar_we = 0; mar_sel = 3'd0; sp_inc = 0; sp_dec = 0;
        reg_we = 0; wb_din = 0; zn_we = 0; cv_we = 0; flags_pop = 0;
        mul_start = 0; mul_we = 0; dout_sel = 2'd0;
        ie_set = 0; ie_clr = 0; int_take = 0;

        case (state)
            // Interrupts are accepted only here, between instructions.
            FETCH0: if (irq_req && ie) begin int_take = 1; next = CALL0; end
                    else begin mar_we = 1; next = FETCH1; end       // MAR <- PC
            FETCH1: begin mem_rd = 1; next = FETCH2; end
            FETCH2: begin mem_rd = 1; ir_we = 1; pc_inc = 1; next = DECODE; end

            DECODE: begin
                mar_we = 1;                                         // MAR <- PC
                if (is_src) begin
                    if (bad_src) next = TRAP;
                    else case (mode)
                        2'b00: next = IMM1;
                        2'b01: next = is_mul ? MUL1 : EXEC;
                        2'b10: next = ADH1;
                        2'b11: begin mar_sel = 3'd2;                // MAR <- X
                                     next = is_st ? MWR : MRD1; end
                    endcase
                end
                else if (is_un)
                    next = bad_un ? TRAP : EXEC;
                else if (is_jmp || is_call)
                    next = ADH1;
                else case (ir)
                    8'h00: next = FETCH0;                           // NOP
                    8'h04: next = SLEEP;                            // WAI
                    8'h08: begin ie_set = 1; next = FETCH0; end     // EI
                    8'h0C: begin ie_clr = 1; next = FETCH0; end     // DI
                    8'h01, 8'h05, 8'h09: next = PUSH0;
                    8'h02, 8'h06, 8'h0A: next = POP0;
                    8'h0D, 8'h0E:        next = RET0;               // RET, RETI
                    default:             next = TRAP;
                endcase
            end

            // immediate operand
            IMM1: begin mem_rd = 1; next = IMM2; end
            IMM2: begin mem_rd = 1; t_we = 1; pc_inc = 1;
                        next = is_mul ? MUL1 : EXEC; end

            // 12-bit address, high byte first
            ADH1: begin mem_rd = 1; next = ADH2; end
            ADH2: begin mem_rd = 1; th_we = 1; pc_inc = 1; next = ADL0; end
            ADL0: begin mar_we = 1; next = ADL1; end
            ADL1: begin mem_rd = 1; next = ADL2; end
            ADL2: begin mem_rd = 1; t_we = 1; pc_inc = 1; next = ABS; end
            ABS:  if (is_call)     next = CALL0;
                  else if (is_jmp) begin pc_we = take; next = FETCH0; end
                  else begin mar_we = 1; mar_sel = 3'd1;            // MAR <- EA
                             next = is_st ? MWR : MRD1; end

            // data memory
            MRD1: begin mem_rd = 1; next = MRD2; end
            MRD2: begin mem_rd = 1; t_we = 1; next = is_mul ? MUL1 : EXEC; end
            MWR:  begin mem_wr = 1; next = FETCH0; end

            EXEC: begin
                reg_we = !is_cmp;
                zn_we  = 1;
                // LD, INC and DEC keep C and V
                cv_we  = !(is_ld || (grp == 4'hC && !mode[1]));
                next   = FETCH0;
            end
            MUL1: begin mul_start = 1; next = MUL2; end
            MUL2: if (mul_done) begin mul_we = 1; next = FETCH0; end

            // stack
            PUSH0: begin mar_we = 1; mar_sel = 3'd3; sp_dec = 1; next = MWR; end
            POP0:  begin mar_we = 1; mar_sel = 3'd4; sp_inc = 1; next = POP1; end
            POP1:  begin mem_rd = 1; next = POP2; end
            POP2:  begin mem_rd = 1; reg_we = 1; wb_din = 1; next = FETCH0; end

            // CALL and interrupt entry: push PCL, then {ZNCV, PCH}
            CALL0: begin mar_we = 1; mar_sel = 3'd3; sp_dec = 1; next = CALL1; end
            CALL1: begin mem_wr = 1; dout_sel = 2'd1;
                         mar_we = 1; mar_sel = 3'd3; sp_dec = 1; next = CALL2; end
            CALL2: begin
                mem_wr = 1; dout_sel = 2'd2; pc_we = 1; next = FETCH0;
                if (in_int) begin pc_sel = 2'd2; ie_clr = 1; irq_ack = 1; end
            end

            // RET, RETI
            RET0: begin mar_we = 1; mar_sel = 3'd4; sp_inc = 1; next = RET1; end
            RET1: begin mem_rd = 1; next = RET2; end
            RET2: begin mem_rd = 1; th_we = 1; flags_pop = is_reti;
                        mar_we = 1; mar_sel = 3'd4; sp_inc = 1; next = RET3; end
            RET3: begin mem_rd = 1; next = RET4; end
            RET4: begin mem_rd = 1; pc_we = 1; pc_sel = 2'd1;
                        ie_set = is_reti; next = FETCH0; end

            SLEEP: if (irq_req) next = FETCH0;
            TRAP:  next = TRAP;            // illegal opcode: stop until reset
        endcase
    end
endmodule

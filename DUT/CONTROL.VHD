---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
-- control module (implements MIPS control unit)
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_ARITH.ALL;
USE IEEE.STD_LOGIC_SIGNED.ALL;
USE work.const_package.all;


ENTITY control IS
   PORT( 	
		-- Clock and Reset for the FSM
        clk_i               : IN  STD_LOGIC;
        rst_i               : IN  STD_LOGIC;
		-- Standard Control Outputs
		opcode_i 			: IN 	STD_LOGIC_VECTOR(5 DOWNTO 0);
		RegDst_ctrl_o 		: OUT 	STD_LOGIC;
		ALUSrc_ctrl_o 		: OUT 	STD_LOGIC;
		MemtoReg_ctrl_o 	: OUT 	STD_LOGIC;
		RegWrite_ctrl_o 	: OUT 	STD_LOGIC;
		MemRead_ctrl_o 		: OUT 	STD_LOGIC;
		MemWrite_ctrl_o	 	: OUT 	STD_LOGIC;
		Branch_ctrl_o 		: OUT 	STD_LOGIC;
		Jump_ctrl_o         : OUT   STD_LOGIC;
		if_Rtype     	 	: OUT 	STD_LOGIC;
		ALU_op  		    : OUT 	STD_LOGIC_VECTOR(5 DOWNTO 0);
		-- System Information Inputs

        funct_i             : IN  STD_LOGIC_VECTOR(5 DOWNTO 0); -- Required to identify JR
        rs_i                : IN  STD_LOGIC_VECTOR(4 DOWNTO 0); -- Required to identify $k1
        intr_i              : IN  STD_LOGIC; -- Interrupt request
        gie_i               : IN  STD_LOGIC; -- Current GIE state
		-- Control Outputs for Interrupt Handling
        inta_o              : OUT STD_LOGIC;
        gie_o               : OUT STD_LOGIC;
        
		GET_interapt_INDEX_state_o   : OUT STD_LOGIC;
		GET_interapt_ADDRESS_state_o : OUT STD_LOGIC;
		JAL_interrupt_emulation_o    : OUT STD_LOGIC
		
	);
END control;

ARCHITECTURE behavior OF control IS

	SIGNAL  rtype_w, lw_w, sw_w, beq_w,bne_w,jump_w , itype_imm_w, mul_w, jump_and_link_w : STD_LOGIC;
	SIGNAL  RegDst_ctrl_w, ALUSrc_ctrl_w, MemtoReg_ctrl_w, RegWrite_ctrl_w,MemRead_ctrl_w : STD_LOGIC;
	SIGNAL  MemWrite_ctrl_w, Branch_ctrl_w, Jump_ctrl_w: STD_LOGIC;
	SIGNAL  ALU_op_w     : STD_LOGIC_VECTOR(5 DOWNTO 0);
	
	-- 4-State FSM Definition
	TYPE fsm_state_t IS (DECODE, GET_interapt_INDEX, GET_interapt_ADDRESS, JAL_interapt);
    SIGNAL current_state_s, next_state_s : fsm_state_t;
	
	-- Constants for identifying reti (jr $k1)
    CONSTANT JR_FUNCT : STD_LOGIC_VECTOR(5 DOWNTO 0) := "001000";
    CONSTANT K1_REG   : STD_LOGIC_VECTOR(4 DOWNTO 0) := "11011"; -- Register $27 ($k1)
	

BEGIN           
				-- Code to generate control signals using opcode bits
	rtype_w 			<=  '1'	WHEN	opcode_i = R_TYPE_OPC    ELSE '0';
	lw_w          		<=  '1'	WHEN  	opcode_i = LW_OPC  			ELSE '0';
 	sw_w          		<=  '1'	WHEN  	opcode_i = SW_OPC  			ELSE '0';
   	beq_w         		<=  '1'	WHEN  	opcode_i = BEQ_OPC  		ELSE '0';
	bne_w         		<=  '1'	WHEN  	opcode_i = branch_on_not_equal  		ELSE '0';
	jump_w         		<=  '1'	WHEN  	opcode_i = jump  		ELSE '0';
	jump_and_link_w     <=  '1'	WHEN  	opcode_i = jump_and_link  		ELSE '0';
	itype_imm_w			<=	'1'	WHEN	((opcode_i = ADDI_OPC) or 
										( opcode_i = ORI_OPC)  or 
										( opcode_i = xor_imm)  or
										( opcode_i = load_upper_imm)  or
										( opcode_i = set_on_less_than_imm) or
										( opcode_i = ANDI_OPC)	or	
										( opcode_i = ADDIU_OPC)) ELSE '0'; 
										
	mul_w               <=  '1'	WHEN		opcode_i = mul_OPC  ELSE '0';						
								


	-- RegDst: 1 for R-type and MUL, 0 otherwise
	RegDst_ctrl_w <= '1' WHEN (rtype_w OR mul_w) ELSE '0';

	-- ALUSrc: 1 for load/store and immediate instructions
	ALUSrc_ctrl_w <= '1' WHEN (lw_w OR sw_w OR itype_imm_w ) ELSE '0';

	-- MemtoReg: 1 only for load
	MemtoReg_ctrl_w <= '1' WHEN (lw_w) ELSE '0';

	-- RegWrite: 1 for R-type, load, immediate instructions and MUL
	RegWrite_ctrl_w <= '1' WHEN (rtype_w OR lw_w OR itype_imm_w  OR mul_w ) ELSE '0';
	

	-- MemRead: 1 only for load
	MemRead_ctrl_w <= '1' WHEN (lw_w ) ELSE '0';

	-- MemWrite: 1 only for store
	MemWrite_ctrl_w <= '1' WHEN (sw_w ) ELSE '0';

	-- Branch: 1 for branch and jump instructions
	Branch_ctrl_w <= '1' WHEN (beq_w OR bne_w) ELSE '0';
	Jump_ctrl_w   <= '1' WHEN (jump_w OR jump_and_link_w) ELSE '0';

	
	

	
	if_Rtype 	<= '1' WHEN (rtype_w ) ELSE '0'; 
	
	
	
	ALU_op_w    <=      "100110"  WHEN	  opcode_i = xor_imm
				  ELSE  "010000"  WHEN    opcode_i = load_upper_imm
				  ELSE  "100010"  WHEN    bne_w or beq_w
				  ELSE  "001010"  WHEN	opcode_i = set_on_less_than_imm
				  ELSE  "100000"  WHEN  (opcode_i = ADDI_OPC)or (lw_w= '1') or (sw_w= '1') 
				  ELSE  "100001"  WHEN  opcode_i = ADDIU_OPC
				  ELSE  "100101"  WHEN  opcode_i = ORI_OPC
				  ELSE  "100100"  WHEN  opcode_i = ANDI_OPC
				  ELSE  "010100"  WHEN  mul_w
				  ELSE  "111111";
	
	

    --FSM State Register 
    FSM_State_Register : PROCESS(clk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            current_state_s <= DECODE;
        ELSIF rising_edge(clk_i) THEN
            current_state_s <= next_state_s;
        END IF;
    END PROCESS FSM_State_Register;
	
	-- FSM Next-State Logic
	FSM_Next_State_Logic : PROCESS(current_state_s, intr_i, gie_i)
    BEGIN
        CASE current_state_s IS
            WHEN DECODE =>
                IF (intr_i = '1' AND gie_i = '1') THEN
                    next_state_s <= GET_interapt_INDEX;
                ELSE
                    next_state_s <= DECODE;
                END IF;
            WHEN GET_interapt_INDEX =>
                next_state_s <= GET_interapt_ADDRESS;
            WHEN GET_interapt_ADDRESS =>
                next_state_s <= JAL_interapt;
            WHEN JAL_interapt =>
                next_state_s <= DECODE;
        END CASE;
    END PROCESS FSM_Next_State_Logic;
	

    -- FSM Output Logic (Dataflow Implementation) 

    -- Standard control signals: active only in DECODE state
    RegDst_ctrl_o   <= RegDst_ctrl_w   WHEN current_state_s = DECODE ELSE '0';
    ALUSrc_ctrl_o   <= ALUSrc_ctrl_w   WHEN current_state_s = DECODE ELSE '0';
    
    MemWrite_ctrl_o <= MemWrite_ctrl_w WHEN current_state_s = DECODE ELSE '0';
    Branch_ctrl_o   <= Branch_ctrl_w   ;
    Jump_ctrl_o     <= Jump_ctrl_w     ;
	
	
    RegWrite_ctrl_o <= RegWrite_ctrl_w WHEN current_state_s = DECODE ELSE
                       '0';
					   
	------ State GET_interapt_INDEX
	 
	inta_o <= '0' WHEN current_state_s = GET_interapt_INDEX ELSE 
              '1';
			  
	GET_interapt_INDEX_state_o <= '1' WHEN current_state_s = GET_interapt_INDEX ELSE 
										'0';
	
	MemtoReg_ctrl_o <=  '1' WHEN  current_state_s = GET_interapt_ADDRESS or current_state_s = GET_interapt_INDEX ELSE
						MemtoReg_ctrl_w WHEN current_state_s = DECODE ELSE 
						'0';
	
	------ State GET_interapt_ADDRESS
	
	GET_interapt_ADDRESS_state_o <= '1' WHEN current_state_s = GET_interapt_ADDRESS ELSE 
									'0';
	
	ALU_op <= ALU_op_w WHEN current_state_s = DECODE ELSE
              "001000" WHEN current_state_s = GET_interapt_ADDRESS or current_state_s = JAL_interapt ELSE -- חיבור עבור כתובת ה-load
              "000000";
	
	MemRead_ctrl_o  <= MemRead_ctrl_w  WHEN current_state_s = DECODE ELSE
                       '1'             WHEN current_state_s = GET_interapt_ADDRESS or current_state_s = GET_interapt_INDEX ELSE -- לקריאת כתובת ה-ISR
                       '0';
	
	
	------ State JAL_interapt
	
	JAL_interrupt_emulation_o <= '1' WHEN current_state_s = JAL_interapt ELSE 
								 '0';
								 
								 
	gie_o <= '1' WHEN (current_state_s = DECODE) AND (opcode_i = R_TYPE_OPC AND funct_i = JR_FUNCT AND rs_i = K1_REG) ELSE -- turn on gie in interrapt reti
             gie_i WHEN current_state_s = DECODE ELSE -- remember gie state in decode
             '0'; -- turn off gie in interrapts mode (GET_interapt_INDEX, GET_interapt_ADDRESS, JAL_interapt)


   END behavior;



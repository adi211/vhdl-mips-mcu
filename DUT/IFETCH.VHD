---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
-- Ifetch module (provides the PC and instruction 
--memory for the MIPS computer)
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_ARITH.ALL;
USE IEEE.STD_LOGIC_UNSIGNED.ALL;
LIBRARY altera_mf;
USE altera_mf.altera_mf_components.all;
USE work.const_package.all;


ENTITY Ifetch IS
	generic(
		WORD_GRANULARITY : boolean 	:= False;
		DATA_BUS_WIDTH : integer 	:= 32;
		PC_WIDTH : integer 			:= 10;
		NEXT_PC_WIDTH : integer 	:= 8; -- NEXT_PC_WIDTH = PC_WIDTH-2
		ITCM_ADDR_WIDTH : integer 	:= 8;
		WORDS_NUM : integer 		:= 256;
		INST_CNT_WIDTH : integer 	:= 16
	);
	PORT(	
		clk_i, rst_i 	: IN 	STD_LOGIC;
		add_result_i 	: IN 	STD_LOGIC_VECTOR(7 DOWNTO 0);
        Branch_ctrl_i 	: IN 	STD_LOGIC;
		Jump_ctrl_i     : IN STD_LOGIC;
        zero_i 			: IN 	STD_LOGIC;
		pc_in_from_reg_execute 	: IN STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
		
		
		i_addr_o        : OUT   STD_LOGIC_VECTOR(ITCM_ADDR_WIDTH-1 DOWNTO 0);
        i_data_i        : IN    STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
		
		
		pc_o 			: OUT	STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
		pc_plus4_o      : OUT	STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
		
		next_pc_for_interrupt_o : OUT	STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
		instruction_o 	: OUT	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
		inst_cnt_o 		: OUT	STD_LOGIC_VECTOR(INST_CNT_WIDTH-1 DOWNTO 0);

		-- for interrupts
        JAL_interrupt_emulation_i    : IN  STD_LOGIC; 
        GET_interapt_INDEX_state_i   : IN  STD_LOGIC; 
        GET_interapt_ADDRESS_state_i : IN  STD_LOGIC		
	);
END Ifetch;


ARCHITECTURE behavior OF Ifetch IS
	SIGNAL pc_q				  	: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL pc_plus4_r 			: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL itcm_addr_w 			: STD_LOGIC_VECTOR(ITCM_ADDR_WIDTH-1 DOWNTO 0);
	SIGNAL next_pc_w  			: STD_LOGIC_VECTOR(NEXT_PC_WIDTH-1 DOWNTO 0);
	SIGNAL rst_flag_q			: STD_LOGIC;
	SIGNAL inst_cnt_q 			: STD_LOGIC_VECTOR(INST_CNT_WIDTH-1 DOWNTO 0);
	SIGNAL pc_prev_q			: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL instruction_w        : STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL jump_addr			: STD_LOGIC_VECTOR(NEXT_PC_WIDTH-1 DOWNTO 0);
	SIGNAL next_pc_sync_w       : STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
BEGIN
	
	-- to connect ITCM
	i_addr_o <= next_pc_w;
	instruction_w <= i_data_i;
	
	
	-- Instructions always start on word address - not byte
	pc_q(1 DOWNTO 0) 	<= "00";
	

		
	-- Adder to increment PC by 4
	pc_plus4_r( 1 DOWNTO 0 )  		 <= "00";
    pc_plus4_r(PC_WIDTH-1 DOWNTO 2)  <= pc_q(PC_WIDTH-1 DOWNTO 2) + 1;
	
	-- Extract jump address from instruction (26 bits -> 8 bits for next_pc)
	jump_addr <= instruction_w(7 DOWNTO 0);  
											
											
											
	-- Mux to select Branch Address or PC + 4        
------------------------------------------------------------------------------------				
	next_pc_w  <= 		(others => '0') WHEN rst_flag_q = '1' ELSE
						next_pc_sync_w(PC_WIDTH-1 DOWNTO 2) WHEN GET_interapt_ADDRESS_state_i = '1' or GET_interapt_INDEX_state_i = '1' ELSE
						pc_in_from_reg_execute(PC_WIDTH-1 DOWNTO 2) WHEN (((instruction_w(31 downto 26) = R_TYPE_OPC) AND (instruction_w(5 downto 0) = "001000"))
																							or JAL_interrupt_emulation_i = '1') ELSE
						jump_addr WHEN Jump_ctrl_i = '1'  ELSE
						add_result_i  WHEN ((Branch_ctrl_i = '1') AND (zero_i = '1') AND (instruction_w(31 downto 26) = BEQ_OPC)) or	
										   ((Branch_ctrl_i = '1') AND (zero_i = '0') AND (instruction_w(31 downto 26) = branch_on_not_equal))
									  ELSE pc_plus4_r(PC_WIDTH-1 DOWNTO 2);		
	-------------------------------------------------------------------------------------
	process (clk_i)
	BEGIN
		IF(clk_i'EVENT  AND clk_i='1') THEN
			rst_flag_q <= rst_i;
		end if;
	end process;
	-------------------------------------------------------------------------------------
	PROCESS (clk_i, rst_i)
	BEGIN
		IF rst_i = '1' THEN
			pc_q(PC_WIDTH-1 DOWNTO 2) <= (OTHERS => '0') ; 
		ELSIF(clk_i'EVENT  AND clk_i='1') THEN
			if (GET_interapt_INDEX_state_i='0' and GET_interapt_ADDRESS_state_i='0') THEN
				pc_q(PC_WIDTH-1 DOWNTO 2) <= next_pc_w;
			END IF;
		END IF;
	END PROCESS;
	
	
	PROCESS (clk_i, rst_i)
	BEGIN
		IF rst_i = '1' THEN
			next_pc_sync_w <= (OTHERS => '0') ; 
		ELSIF(clk_i'EVENT  AND clk_i='1') THEN
				next_pc_sync_w(PC_WIDTH-1 DOWNTO 2) <= next_pc_w;
			
		END IF;
	END PROCESS;
---------------------------------------------------------------------------------------
--						IPC - instruction counter register
---------------------------------------------------------------------------------------
process (clk_i , rst_i)
begin
	if rst_i = '1' then
		pc_prev_q	<=	(others	=> '0');
	elsif falling_edge(clk_i) then
		pc_prev_q	<=	pc_q;
	end if;
end process;
---------------------------------------------------------------------------------------
process (clk_i , rst_i)
begin
	if rst_i = '1' then
		inst_cnt_q	<=	(others	=> '0');
	elsif rising_edge(clk_i) then
		if pc_prev_q /= pc_q then  
			inst_cnt_q	<=	inst_cnt_q + '1';
		end if;
	end if;
end process;
---------------------------------------------------------------------------------------
	instruction_o       <= instruction_w;
	-- copy output signals - allows read inside module
	pc_o 				<= 	pc_q;
	next_pc_for_interrupt_o 	<=  next_pc_sync_w;
	pc_plus4_o			<=  pc_plus4_r;
	inst_cnt_o			<=	inst_cnt_q;
	
END behavior;
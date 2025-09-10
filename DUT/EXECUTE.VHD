---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
--  Execute module (implements the data ALU and Branch Address Adder  
--  for the MIPS computer)
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE work.const_package.all;
use ieee.numeric_std.all;


ENTITY  Execute IS
	generic(
		DATA_BUS_WIDTH : integer := 32;
		FUNCT_WIDTH : integer := 6;
		PC_WIDTH : integer := 10
	);
	PORT(	read_data1_i 	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			read_data2_i 	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			sign_extend_i 	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			funct_i 		: IN 	STD_LOGIC_VECTOR(FUNCT_WIDTH-1 DOWNTO 0);
			shamt           : IN 	STD_LOGIC_VECTOR(4 DOWNTO 0);
			ALU_op  		: IN 	STD_LOGIC_VECTOR(5 DOWNTO 0);
			if_Rtype    	: IN 	STD_LOGIC;
			ALUSrc_ctrl_i 	: IN 	STD_LOGIC;
			pc_plus4_i 		: IN 	STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
			zero_o 			: OUT	STD_LOGIC;
			alu_res_o 		: OUT	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			pc_out_from_reg	: OUT	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			addr_res_o 		: OUT	STD_LOGIC_VECTOR( 7 DOWNTO 0 )
	);
END Execute;


ARCHITECTURE behavior OF Execute IS
SIGNAL a_input_w, b_input_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
SIGNAL alu_out_mux_w			: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
SIGNAL branch_addr_r 			: STD_LOGIC_VECTOR(7 DOWNTO 0);
SIGNAL ALU_control_out          : STD_LOGIC_VECTOR(FUNCT_WIDTH-1 DOWNTO 0);
SIGNAL set_on_less_than_imm_temp : STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
SIGNAL mult_result : STD_LOGIC_VECTOR(63 DOWNTO 0);

BEGIN
	a_input_w <= 	read_data1_i;
	-- ALU input mux
	b_input_w <= 	read_data2_i WHEN (ALUSrc_ctrl_i = '0') ELSE
					sign_extend_i(DATA_BUS_WIDTH-1 DOWNTO 0);

--------------------------------------------------------------------------------------------------------
	-- func implement
	ALU_control_out <= 	funct_i WHEN if_Rtype = '1' ELSE ALU_op ;
					 
	-- Generate Zero Flag
	zero_o <= 	'1' WHEN (alu_out_mux_w(DATA_BUS_WIDTH-1 DOWNTO 0) = X"00000000") ELSE
				'0';   
				
	
	-- Select ALU output - פשוט מעביר את התוצאה ללא שינוי
	alu_res_o <= X"0000000" & B"000"  & alu_out_mux_w(31) WHEN  ALU_control_out = "101010" ELSE
				alu_out_mux_w(DATA_BUS_WIDTH-1 DOWNTO 0);
					
	-- Adder to compute Branch Address
	branch_addr_r	<= std_logic_vector(signed(pc_plus4_i(PC_WIDTH-1 DOWNTO 2)) + signed(sign_extend_i(7 DOWNTO 0)));
	addr_res_o 		<= branch_addr_r(7 DOWNTO 0);
	
	set_on_less_than_imm_temp <= X"00000001" when (a_input_w < b_input_w) else X"00000000";
	pc_out_from_reg <= alu_out_mux_w;
	
	--mult_result <= a_input_w * b_input_w;


PROCESS (ALU_control_out, a_input_w, b_input_w, shamt)
	BEGIN		
 	CASE ALU_control_out IS	-- Select ALU operation
						-- ALU performs ALUresult = A_input AND B_input
		WHEN "100100" 	=>	alu_out_mux_w 	<= a_input_w AND b_input_w; 
						-- ALU performs ALUresult = A_input OR B_input
     	WHEN "100101" 	=>	alu_out_mux_w 	<= a_input_w OR b_input_w;
						-- ALU performs ALUresult = A_input + B_input
	 	WHEN "100000" 	=>	alu_out_mux_w 	<= std_logic_vector( signed(a_input_w) + signed(b_input_w));
						-- ALU performs ALUresult = A_input + B_input  UNSIGNED
	 	WHEN "100001" 	=>	alu_out_mux_w 	<= std_logic_vector( unsigned(a_input_w) + unsigned(b_input_w));
						-- ALU performs XOR
 	 	WHEN "100110" 	=>	alu_out_mux_w <= a_input_w xor b_input_w;
						-- ALU performs SLL (Shift Left Logical)
 	 	WHEN "000000" 	=>	alu_out_mux_w <= std_logic_vector(shift_left(unsigned(b_input_w), to_integer(unsigned(shamt))));
						-- ALU performs SRL (Shift Right Logical)
 	 	WHEN "000010" 	=>	alu_out_mux_w <= std_logic_vector(shift_right(unsigned(b_input_w), to_integer(unsigned(shamt))));
						-- ALU performs LUI (Load Upper Immediate)
		WHEN "010000" 	=>	alu_out_mux_w <= b_input_w(15 DOWNTO 0) & X"0000";
						-- ALU performs SLTI (Set on Less Than Immediate)
		WHEN "001010" 	=>	alu_out_mux_w <= set_on_less_than_imm_temp;
						-- ALU performs pass through for JR (Jump Register)
		WHEN "001000" 	=>	alu_out_mux_w <= a_input_w;
						-- ALU performs SUB
 	 	WHEN "100010" 	=>	alu_out_mux_w 	<= std_logic_vector( signed(a_input_w) - signed(b_input_w));
						-- ALU performs SLT (Set on Less Than)
  	 	WHEN "101010" 	=>	alu_out_mux_w 	<=  std_logic_vector( signed(a_input_w) - signed(b_input_w)); 
			
		WHEN "010100" => alu_out_mux_w <= std_logic_vector(
							unsigned(a_input_w(DATA_BUS_WIDTH/2 - 1 DOWNTO 0)) *
							unsigned(b_input_w(DATA_BUS_WIDTH/2 - 1 DOWNTO 0))
						 );

			
			
			
 	 	WHEN OTHERS	=>	alu_out_mux_w 	<= X"00000000" ;
  	END CASE;
  END PROCESS;
  
END behavior;
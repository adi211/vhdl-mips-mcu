
---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
-- Top Level Structural Model for MIPS Processor Core
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.STD_LOGIC_ARITH.ALL;
use ieee.std_logic_unsigned.all;
USE work.cond_comilation_package.all;
USE work.aux_package.all;


ENTITY MIPS IS
	generic( 
			WORD_GRANULARITY : boolean 	:= G_WORD_GRANULARITY;
	        MODELSIM : integer 			:= G_MODELSIM;
			DATA_BUS_WIDTH : integer 	:= 32;
			ITCM_ADDR_WIDTH : integer 	:= G_ADDRWIDTH;
			DTCM_ADDR_WIDTH : integer 	:= G_ADDRWIDTH;
			PC_WIDTH : integer 			:= 10;
			FUNCT_WIDTH : integer 		:= 6;
			DATA_WORDS_NUM : integer 	:= G_DATA_WORDS_NUM;
			CLK_CNT_WIDTH : integer 	:= 16;
			INST_CNT_WIDTH : integer 	:= 16
	);
	PORT(	       
        rst_i		 	: IN	STD_LOGIC;
        clk_i			: IN	STD_LOGIC; 
        
        -- Instruction Bus Interface
        Itcm_Addr_o		: OUT	STD_LOGIC_VECTOR(ITCM_ADDR_WIDTH-1 DOWNTO 0);
        Itcm_Data_i		: IN	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
        
        -- Data Bus Interface
        d_addr_o        : OUT   STD_LOGIC_VECTOR(11 DOWNTO 0); -- Full 12-bit address space
        d_wdata_o       : OUT   STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
        d_rdata_i       : IN    STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
        d_we_o          : OUT   STD_LOGIC; -- Write Enable
        d_re_o          : OUT   STD_LOGIC ; -- Read Enable
		
		intr_i      : IN	STD_LOGIC;  
        inta_o      : OUT	STD_LOGIC; 
        gie_o       : OUT	STD_LOGIC
	);		
END MIPS;
-------------------------------------------------------------------------------------
ARCHITECTURE structure OF MIPS IS
	-- declare signals used to connect VHDL components
	SIGNAL pc_plus4_w		: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL next_pc_w 		: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL read_data1_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL read_data2_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL sign_extend_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL addr_res_w 		: STD_LOGIC_VECTOR(7 DOWNTO 0 );
	SIGNAL alu_result_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL dtcm_data_rd_w 	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL alu_src_w 		: STD_LOGIC;
	SIGNAL branch_w 		: STD_LOGIC;
	SIGNAL jump_w 			: STD_LOGIC;
	SIGNAL reg_dst_w 		: STD_LOGIC;
	SIGNAL reg_write_w 		: STD_LOGIC;
	SIGNAL zero_w 			: STD_LOGIC;
	SIGNAL pc_w 			: STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
	SIGNAL mem_write_w 		: STD_LOGIC;
	SIGNAL MemtoReg_w 		: STD_LOGIC;
	SIGNAL mem_read_w 		: STD_LOGIC;
	SIGNAL if_Rtype_mips	: STD_LOGIC;
	SIGNAL alu_op_w 		: STD_LOGIC_VECTOR(5 DOWNTO 0);
	SIGNAL instruction_w	: STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	
	SIGNAL pc_from_reg_jumpINSTRUCTION : STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
	SIGNAL inst_cnt_w                  : STD_LOGIC_VECTOR(INST_CNT_WIDTH-1 DOWNTO 0);

	-- for interrupts
    -- Signals for the GIE feedback loop
    SIGNAL gie_from_rf_w  : STD_LOGIC; -- GIE value read from register file ($k0[0])
    SIGNAL gie_to_rf_w    : STD_LOGIC; -- New GIE value to be written to register file

    -- Control signals from FSM (in CONTROL unit)
    SIGNAL get_index_state_w   : STD_LOGIC;
    SIGNAL get_address_state_w : STD_LOGIC;
    SIGNAL jal_interrupt_w     : STD_LOGIC;

BEGIN	
   
	   
	   -- Data Bus outputs
	d_addr_o <= x"842" when get_index_state_w = '1' else
				alu_result_w(11 DOWNTO 0); -- Connect ALU result to the data address output
	d_wdata_o <= read_data2_w; -- Connect data from register file to the write-data output
	d_we_o    <= mem_write_w;  -- Connect MemWrite control signal to write-enable output
	d_re_o    <= mem_read_w;   -- Connect MemRead control signal to read-enable output

	-- Data Bus input
	-- Data read from the external bus now feeds the internal `dtcm_data_rd_w` signal
	dtcm_data_rd_w <= d_rdata_i;
	
	-- gie output 
	gie_o <= gie_from_rf_w;

	
	-- connect the 5 MIPS components   
	IFE : Ifetch
	generic map(
		WORD_GRANULARITY	=> 	WORD_GRANULARITY,
		DATA_BUS_WIDTH		=> 	DATA_BUS_WIDTH, 
		PC_WIDTH			=>	PC_WIDTH,
		ITCM_ADDR_WIDTH		=>	ITCM_ADDR_WIDTH,
		WORDS_NUM			=>	DATA_WORDS_NUM,
		INST_CNT_WIDTH		=>	INST_CNT_WIDTH
	)
	PORT MAP (	
		clk_i 			=> clk_i,  
		rst_i 			=> rst_i, 
		add_result_i 	=> addr_res_w,
		Branch_ctrl_i 	=> branch_w,
		Jump_ctrl_i     => jump_w,
		zero_i 			=> zero_w,
		pc_in_from_reg_execute => pc_from_reg_jumpINSTRUCTION,
		
		i_addr_o       => Itcm_Addr_o,
        i_data_i       => Itcm_Data_i,
		
		
		pc_o 			=> pc_w,
		instruction_o 	=> instruction_w,
		
		pc_plus4_o    =>  pc_plus4_w,
    	next_pc_for_interrupt_o	=> next_pc_w,
		inst_cnt_o		=> inst_cnt_w,
		
		JAL_interrupt_emulation_i    => jal_interrupt_w,
        GET_interapt_INDEX_state_i   => get_index_state_w,
        GET_interapt_ADDRESS_state_i => get_address_state_w
	);

	ID : Idecode
   	generic map(
		DATA_BUS_WIDTH		=>  DATA_BUS_WIDTH,
		PC_WIDTH 			=>	PC_WIDTH
	)
	PORT MAP (	
			clk_i 				=> clk_i,  
			rst_i 				=> rst_i,
        	instruction_i 		=> instruction_w,
        	dtcm_data_rd_i 		=> dtcm_data_rd_w,
			alu_result_i 		=> alu_result_w,
			RegWrite_ctrl_i 	=> reg_write_w,
			MemtoReg_ctrl_i 	=> MemtoReg_w,
			RegDst_ctrl_i 		=> reg_dst_w,
			pc_plus4_JAL_i    =>  pc_plus4_w,
			next_pc_JAL_interrupt_i     => next_pc_w,
			read_data1_o 		=> read_data1_w,
        	read_data2_o 		=> read_data2_w,
			sign_extend_o 		=> sign_extend_w,

			GET_interapt_INDEX_state_i    => get_index_state_w,
			GET_interapt_ADDRESS_state_i  => get_address_state_w,
			JAL_interrupt_emulation_i     => jal_interrupt_w,
			gie_i                         => gie_to_rf_w,     
			gie_o                         => gie_from_rf_w    
		);

	CTL:   control
	PORT MAP ( 	
			clk_i               => clk_i,
			rst_i               => rst_i,
			opcode_i 			=> instruction_w(DATA_BUS_WIDTH-1 DOWNTO 26),
			RegDst_ctrl_o 		=> reg_dst_w,
			ALUSrc_ctrl_o 		=> alu_src_w,
			MemtoReg_ctrl_o 	=> MemtoReg_w,
			RegWrite_ctrl_o 	=> reg_write_w,
			MemRead_ctrl_o 		=> mem_read_w,
			MemWrite_ctrl_o 	=> mem_write_w,
			Branch_ctrl_o 		=> branch_w,
			Jump_ctrl_o         => jump_w,
			ALU_op 		        => alu_op_w,
			if_Rtype		    => if_Rtype_mips,

			-- for Interrupt
			funct_i             => instruction_w(5 DOWNTO 0),
			rs_i                => instruction_w(25 DOWNTO 21),

			intr_i              => intr_i,          -- from MIPS top-level input
			gie_i               => gie_from_rf_w,   -- GIE state feedback from Idecode
			
			inta_o                       => inta_o,            -- To MIPS top-level output
			gie_o                        => gie_to_rf_w,       -- New GIE value for Idecode
			GET_interapt_INDEX_state_o   => get_index_state_w,
			GET_interapt_ADDRESS_state_o => get_address_state_w,
			JAL_interrupt_emulation_o    => jal_interrupt_w
		);

	EXE:  Execute
   	generic map(
		DATA_BUS_WIDTH 		=> 	DATA_BUS_WIDTH,
		FUNCT_WIDTH 		=>	FUNCT_WIDTH,
		PC_WIDTH 			=>	PC_WIDTH
	)
	PORT MAP (	
		pc_plus4_i		=> pc_plus4_w,
		read_data1_i 	=> read_data1_w,
        read_data2_i 	=> read_data2_w,
		sign_extend_i 	=> sign_extend_w,
        funct_i			=> instruction_w(5 DOWNTO 0),
		shamt           => instruction_w(10 DOWNTO 6),
		ALU_op          => alu_op_w,
		if_Rtype        => if_Rtype_mips,
		pc_out_from_reg => pc_from_reg_jumpINSTRUCTION,
		ALUSrc_ctrl_i 	=> alu_src_w,
		zero_o 			=> zero_w,
        alu_res_o		=> alu_result_w,
		addr_res_o 		=> addr_res_w			
	);


---------------------------------------------------------------------------------------
END structure;
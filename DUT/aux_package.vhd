---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;
USE work.cond_comilation_package.all;
USE work.const_package.all;

package aux_package is

	component MCU_Top IS
	GENERIC(
        WORD_GRANULARITY : boolean  := G_WORD_GRANULARITY; -- Add this
		MODELSIM         : integer 	:= G_MODELSIM;
        DATA_BUS_WIDTH   : integer := 32;                -- Add this
        ITCM_ADDR_WIDTH  : integer := G_ADDRWIDTH;
        WORDS_NUM        : integer := G_DATA_WORDS_NUM;
		ADDR_DATABUS_WIDTH : INTEGER := 12
    );
    PORT(
        clk_i   : IN    STD_LOGIC;
        rst_i   : IN    STD_LOGIC;
		
		key1   : IN    STD_LOGIC;
		key2   : IN    STD_LOGIC;
		key3   : IN    STD_LOGIC;
		
		-- Physical FPGA Pins
        ledr_ext_o  : OUT   STD_LOGIC_VECTOR(7 DOWNTO 0);
        hex0_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex1_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex2_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex3_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex4_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex5_ext_o  : OUT   STD_LOGIC_VECTOR(6 DOWNTO 0);
        sw_ext_i    : IN    STD_LOGIC_VECTOR(7 DOWNTO 0);
		uart_rxd_ext_i : IN  STD_LOGIC; -- To be connected to the RX pin of the FPGA
        uart_txd_ext_o : OUT STD_LOGIC; -- To be connected to the TX pin of the FPGA
		
		pwm_o      : OUT STD_LOGIC
        
    );
	END component;

	component MIPS IS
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
END component;

	component ITCM IS
		GENERIC (
			WORD_GRANULARITY : boolean  := G_WORD_GRANULARITY; 
			DATA_BUS_WIDTH   : integer := 32;
			ITCM_ADDR_WIDTH  : integer := G_ADDRWIDTH;
			WORDS_NUM        : integer := G_DATA_WORDS_NUM
		);
		PORT(	
			clk_i       : IN 	STD_LOGIC;
			addr_i 	    : IN 	STD_LOGIC_VECTOR(ITCM_ADDR_WIDTH-1 DOWNTO 0);
			data_o 	    : OUT	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0)
		);
	END component;


---------------------------------------------------------  
component control IS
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
END component;
---------------------------------------------------------	
	component dmemory IS
	generic(
        DATA_BUS_WIDTH  : integer := 32;
        DTCM_ADDR_WIDTH : integer := G_ADDRWIDTH;      -- Use global generic
        WORDS_NUM       : integer := G_DATA_WORDS_NUM  -- Use global generic
    );
	PORT(	clk_i,rst_i			: IN 	STD_LOGIC;
			dtcm_addr_i 		: IN 	STD_LOGIC_VECTOR(DTCM_ADDR_WIDTH-1 DOWNTO 0);
			dtcm_data_wr_i 		: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			MemRead_ctrl_i  	: IN 	STD_LOGIC;
			MemWrite_ctrl_i 	: IN 	STD_LOGIC;
			dtcm_data_rd_o 		: OUT 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0)
	);
END component;
---------------------------------------------------------		
	component  Execute IS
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
END component;
---------------------------------------------------------		
COMPONENT Idecode IS
	generic(
		DATA_BUS_WIDTH : integer := 32;
		PC_WIDTH : integer := 10
	);
	PORT(	clk_i,rst_i		: IN 	STD_LOGIC;
			instruction_i 	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			dtcm_data_rd_i 	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			alu_result_i	: IN 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			RegWrite_ctrl_i : IN 	STD_LOGIC;
			MemtoReg_ctrl_i : IN 	STD_LOGIC;
			RegDst_ctrl_i 	: IN 	STD_LOGIC;
			pc_plus4_JAL_i   : IN    STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
			next_pc_JAL_interrupt_i   : IN    STD_LOGIC_VECTOR(PC_WIDTH-1 DOWNTO 0);
			read_data1_o	: OUT 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			read_data2_o	: OUT 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			sign_extend_o 	: OUT 	STD_LOGIC_VECTOR(DATA_BUS_WIDTH-1 DOWNTO 0);
			-- for interrupts
			
			-- Control Inputs from FSM (יחידת הבקרה)
			GET_interapt_INDEX_state_i    : IN  STD_LOGIC;
			GET_interapt_ADDRESS_state_i  : IN  STD_LOGIC;
			JAL_interrupt_emulation_i     : IN 	STD_LOGIC;

			-- GIE Feedback Loop
			gie_i                         : IN  STD_LOGIC; 
			gie_o                         : OUT STD_LOGIC  
	);
END COMPONENT;
---------------------------------------------------------		
component Ifetch IS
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
END component;
---------------------------------------------------------
	COMPONENT PLL port(
	    areset		: IN STD_LOGIC  := '0';
		inclk0		: IN STD_LOGIC  := '0';
		c0     		: OUT STD_LOGIC ;
		locked		: OUT STD_LOGIC );
    END COMPONENT;
---------------------------------------------------------	
COMPONENT LCD_Decoder IS
  PORT (data		: in STD_LOGIC_VECTOR (3 DOWNTO 0);
		HEX_i   		: out STD_LOGIC_VECTOR (6 downto 0));
END COMPONENT;




COMPONENT GPIO_Unit IS
    GENERIC (
        ADDR_WIDTH : INTEGER := 12 
    );
    PORT (
        -- System Signals
        clk_i   : IN  STD_LOGIC;
        rst_i   : IN  STD_LOGIC;

        -- ## CORRECTED: The component now declares the new ports ##
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        we_i    : IN  STD_LOGIC;
        re_i    : IN  STD_LOGIC; -- Added re_i
        rdata_o : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Physical pins
        ledr_o : OUT STD_LOGIC_VECTOR(7 DOWNTO 0);
        hex0_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex1_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex2_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex3_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex4_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        hex5_o : OUT STD_LOGIC_VECTOR(6 DOWNTO 0);
        sw_i   : IN  STD_LOGIC_VECTOR(7 DOWNTO 0)
    );
END COMPONENT;

COMPONENT Basic_Timer IS
    GENERIC (
        DATA_WIDTH : INTEGER := 32;
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        -- System Signals
        clk_i : IN STD_LOGIC;
        rst_i : IN STD_LOGIC;

        -- Bus Interface
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
        we_i    : IN  STD_LOGIC;
        re_i    : IN  STD_LOGIC;
        rdata_o : OUT STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);

        -- Physical Outputs
        pwm_o : OUT STD_LOGIC;
        irq_o : OUT STD_LOGIC
    );
END COMPONENT;

COMPONENT clk_synchronizer IS
  PORT (
    -- Source Clock Domain
    firclk_i : IN  STD_LOGIC; 
    data_i   : IN  STD_LOGIC; 
    
    -- Destination Clock Domain
    mclk_i   : IN  STD_LOGIC; 
    data_sync_o  : OUT STD_LOGIC; 

    -- General
    rst_i        : IN  STD_LOGIC
  );
END COMPONENT;

COMPONENT FIR_Accelerator IS
    GENERIC (
        DATA_WIDTH : INTEGER := 32;
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        -- Bus Interface 
        mclk_i  : IN STD_LOGIC; 
        rst_i   : IN STD_LOGIC;
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
        we_i    : IN  STD_LOGIC; -- Write Enable
        re_i    : IN  STD_LOGIC; -- Read Enable
        rdata_o : OUT STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);

        -- FIR Core Clock 
        firclk_i : IN STD_LOGIC;
        
        -- Interrupt to CPU
        irq_o   : OUT STD_LOGIC;
		firout_status_o : OUT STD_LOGIC;
		fifoempty_status_o: OUT STD_LOGIC
    );
END COMPONENT;

COMPONENT interrupt_controller IS
    GENERIC (
        ADDR_WIDTH  : INTEGER := 12; 
        IRQ_COUNT   : INTEGER := 7   
    );
    PORT (
        -- System Inputs
        clk_i           : IN  STD_LOGIC;
        rst_i           : IN  STD_LOGIC;

        -- Bus Interface 
        addr_i          : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        we_i            : IN  STD_LOGIC; -- Write Enable
        re_i            : IN  STD_LOGIC; -- Read Enable
        wdata_i         : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        rdata_o         : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- CPU Control Interface
        gie_i           : IN  STD_LOGIC; -- Global Interrupt Enable (למשל מ-$k0[0])
        inta_i          : IN  STD_LOGIC; -- Interrupt Acknowledge מהמעבד

        -- Interrupt Inputs 
        Rx_irq_i    : IN  STD_LOGIC;
		Tx_irq_i    : IN  STD_LOGIC;
		Bt_irq_i    : IN  STD_LOGIC;
		Key1_irq_i    : IN  STD_LOGIC;
		Key2_irq_i    : IN  STD_LOGIC;
		Key3_irq_i    : IN  STD_LOGIC;
		Fir_irq_i    : IN  STD_LOGIC;



		firout_status_i : IN STD_LOGIC;
		fifoempty_status_i: IN STD_LOGIC;
        -- Output to CPU
        intr_o          : OUT STD_LOGIC
		
    );
END COMPONENT;



COMPONENT UART_RX is
  port (
	SWRST			: in  std_logic := '0';	
	g_CLKS_PER_BIT 	: in integer := 434;
    i_Clk       	: in  std_logic;
    i_RX_Serial 	: in  std_logic := '1';
	PENA			: in  std_logic := '0';
	PEV				: in  std_logic := '0';
    o_RX_DV     	: out std_logic;
    o_RX_Byte   	: out std_logic_vector(7 downto 0);
	FE     			: out std_logic := '0';
	PE     			: out std_logic := '0';
	OE     			: out std_logic := '0';
	RX_Busy     	: out std_logic := '0'
    );
end COMPONENT;

COMPONENT UART_TX is
  port (
	SWRST         : in  std_logic := '0';
	g_CLKS_PER_BIT : in integer := 115; 
    i_Clk       : in  std_logic;
    i_TX_DV     : in  std_logic;
    i_TX_Byte   : in  std_logic_vector(7 downto 0);
	PENA			: in  std_logic := '0';
	PEV				: in  std_logic := '0';
    o_TX_Active : out std_logic;
    o_TX_Serial : out std_logic;
    o_TX_Done   : out std_logic
    );
end COMPONENT;



COMPONENT UART IS
    GENERIC ( ADDR_WIDTH : INTEGER := 12 );
    PORT (
        clk_i      : IN  STD_LOGIC;
        rst_i      : IN  STD_LOGIC;
        addr_i     : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i    : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        we_i       : IN  STD_LOGIC;
        re_i       : IN  STD_LOGIC;
        rdata_o    : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        uart_rxd_i : IN  STD_LOGIC;
        uart_txd_o : OUT STD_LOGIC;
        rx_irq_o   : OUT STD_LOGIC;
        tx_irq_o   : OUT STD_LOGIC
    );
END COMPONENT;



end aux_package;


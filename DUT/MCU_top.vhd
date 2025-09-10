LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE work.cond_comilation_package.all;
USE work.aux_package.all;
USE work.const_package.all;


USE IEEE.STD_LOGIC_ARITH.ALL;
USE IEEE.STD_LOGIC_UNSIGNED.ALL;
LIBRARY altera_mf;
USE altera_mf.altera_mf_components.all;
USE work.cond_comilation_package.all;

ENTITY MCU_Top IS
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
END MCU_Top;

ARCHITECTURE structure OF MCU_Top IS

    --------------------------------------------------------------------
    -- ## 1. System Bus Signal Declarations ##
    --------------------------------------------------------------------
    -- Instruction Bus (Connects MIPS Core to ITCM)
    SIGNAL inst_bus_addr_s   : STD_LOGIC_VECTOR(G_ADDRWIDTH-1 DOWNTO 0);
    SIGNAL inst_bus_data_s   : STD_LOGIC_VECTOR(31 DOWNTO 0);

    -- Data Bus (Connects MIPS Core to DTCM & Peripherals)
    SIGNAL data_bus_addr_s      : STD_LOGIC_VECTOR(11 DOWNTO 0);
    SIGNAL data_bus_data_s        : STD_LOGIC_VECTOR(31 DOWNTO 0); -- The physical bidirectional data bus
    SIGNAL data_bus_we_s        : STD_LOGIC;
    SIGNAL data_bus_re_s        : STD_LOGIC;
	

	--temporary signals
    SIGNAL mips_itcm_addr_out_s : STD_LOGIC_VECTOR(G_ADDRWIDTH-1 DOWNTO 0);
    SIGNAL mips_d_addr_out_s    : STD_LOGIC_VECTOR(11 DOWNTO 0);
    SIGNAL mips_d_wdata_out_s   : STD_LOGIC_VECTOR(31 DOWNTO 0);
	SIGNAL mips_d_we_out_s      : STD_LOGIC;
    SIGNAL mips_d_re_out_s      : STD_LOGIC;
    SIGNAL itcm_data_out_s      : STD_LOGIC_VECTOR(31 DOWNTO 0);
    
	
	
	-- temporary signals for CS logic
	SIGNAL data_Peripherals_we_s        : STD_LOGIC;
    SIGNAL data_Peripherals_re_s        : STD_LOGIC;
	SIGNAL data_dtcm_we_s        : STD_LOGIC;
    SIGNAL data_dtcm_re_s        : STD_LOGIC;
	
	
	--DTCM or Peripherals CS
	SIGNAL dtcm_cs_s  : STD_LOGIC; -- Chip Select for Data Memory
	SIGNAL Peripherals_cs_s  : STD_LOGIC; -- Chip Select for the entire GPIO unit
	
	
	-- to support timer
	SIGNAL irq_timer_w  : STD_LOGIC;
	-- to support fir
	SIGNAL firclk_s      : STD_LOGIC; -- Dedicated clock for FIR core
    SIGNAL irq_fir_w     : STD_LOGIC; -- Interrupt from FIR
	--- temporary divider for fir clk 
	SIGNAL fir_clk_counter_s : UNSIGNED(6 DOWNTO 0) := (OTHERS => '0');
	
	SIGNAL	firout_status_s : STD_LOGIC;
	SIGNAL	fifoempty_status_s : STD_LOGIC;
	
	
	-- for interrupts
    SIGNAL intr_s : STD_LOGIC; 
    SIGNAL inta_s : STD_LOGIC; 
    SIGNAL gie_s  : STD_LOGIC; 

    SIGNAL irq_rx_s     : STD_LOGIC;
    SIGNAL irq_tx_s     : STD_LOGIC;
    SIGNAL irq_key1_s   : STD_LOGIC;
    SIGNAL irq_key2_s   : STD_LOGIC;
    SIGNAL irq_key3_s   : STD_LOGIC;
	
	--UART
	
	SIGNAL uart_rx_irq_s  : STD_LOGIC; 
	SIGNAL uart_tx_irq_s  : STD_LOGIC; 
	
	-- oppose signal rst to support button in DE10 STANDARD
	SIGNAL rst_b  : STD_LOGIC;
	--clk after PLL
	SIGNAL MCLK_w: STD_LOGIC;
	
	

	-- Peripherals signals to write data bus
	SIGNAL gpio_rdata_s   : STD_LOGIC_VECTOR(31 DOWNTO 0); 
	SIGNAL timer_rdata_s  : STD_LOGIC_VECTOR(31 DOWNTO 0); -- מידע מהטיימר
	SIGNAL fir_rdata_s    : STD_LOGIC_VECTOR(31 DOWNTO 0); -- מידע ממאיץ החומרה
	SIGNAL intc_rdata_s   : STD_LOGIC_VECTOR(31 DOWNTO 0); -- מידע מבקר הפסיקות
	SIGNAL dtcm_rdata_s   : STD_LOGIC_VECTOR(31 DOWNTO 0); -- מידע מזיכרון הנתונים (DTCM)
	SIGNAL uart_rdata_s   : STD_LOGIC_VECTOR(31 DOWNTO 0); -- מידע מה-UART
	

BEGIN

		-- connect the PLL component
	G0:
	if (MODELSIM = 0) generate
	  MCLK: PLL
		PORT MAP (
			inclk0 	=> clk_i,
			c0 		=> MCLK_w
		);
	else generate
		MCLK_w <= clk_i;
	end generate;
	
	
	
	
	
	Fir_Clk_Divider_Proc : PROCESS(MCLK_w, rst_b)
		BEGIN
			IF rst_b = '1' THEN
				fir_clk_counter_s <= (OTHERS => '0');
				firclk_s <= '0';
			ELSIF rising_edge(MCLK_w) THEN
				
				IF fir_clk_counter_s = 127 THEN -- fir_clk =mclkq/256
					fir_clk_counter_s <= (OTHERS => '0');
					firclk_s <= NOT firclk_s; 
				ELSE
					fir_clk_counter_s <= fir_clk_counter_s + 1;
				END IF;
			END IF;
		END PROCESS Fir_Clk_Divider_Proc;
	
	
	
	

    -------------------------------------------------------
    --    Component Instantiations 
    -------------------------------------------------------
    MIPS_Core_Inst : MIPS
		GENERIC MAP (
			WORD_GRANULARITY => G_WORD_GRANULARITY,
			MODELSIM         => G_MODELSIM,
			DATA_BUS_WIDTH   => 32,
			ITCM_ADDR_WIDTH  => G_ADDRWIDTH,
			DTCM_ADDR_WIDTH  => G_ADDRWIDTH,
			PC_WIDTH         => 10,
			FUNCT_WIDTH      => 6,
			DATA_WORDS_NUM   => G_DATA_WORDS_NUM
		)
        PORT MAP (
            clk_i       => MCLK_w,   rst_i       => rst_b,
            -- Outputs are connected to helper signals
            Itcm_Addr_o => mips_itcm_addr_out_s,
            d_addr_o    => mips_d_addr_out_s,
            d_wdata_o   => mips_d_wdata_out_s,
            d_we_o      => mips_d_we_out_s,
            d_re_o      => mips_d_re_out_s,
            -- Inputs are connected to the main buses
            Itcm_Data_i => inst_bus_data_s,
            d_rdata_i   => data_bus_data_s,
			-- for interrapt support
			intr_i      => intr_s,  
            inta_o      => inta_s,  
            gie_o       => gie_s    
        );

    ITCM_Inst : ITCM
        PORT MAP (
            clk_i   => MCLK_w,
            addr_i  => inst_bus_addr_s,
            data_o  => itcm_data_out_s 
        );

    DTCM_Inst : dmemory
        GENERIC MAP ( DTCM_ADDR_WIDTH => G_ADDRWIDTH )
        PORT MAP (
            clk_i             => MCLK_w,    rst_i   => rst_b,
            dtcm_addr_i       => data_bus_addr_s(G_ADDRWIDTH+1 DOWNTO 2),
            MemRead_ctrl_i    => data_dtcm_re_s,
            MemWrite_ctrl_i   => data_dtcm_we_s,
            dtcm_data_wr_i    => mips_d_wdata_out_s,
            dtcm_data_rd_o    => dtcm_rdata_s 
        );
		
		
	GPIO_Unit_Inst : GPIO_Unit
	GENERIC MAP ( ADDR_WIDTH => ADDR_DATABUS_WIDTH )
    PORT MAP (
        -- System signals
        clk_i           => MCLK_w,
        rst_i           => rst_b,
        -- Bus and control signals
		addr_i          => data_bus_addr_s,
        wdata_i         => mips_d_wdata_out_s,
        we_i            => data_Peripherals_we_s,
		re_i            => data_Peripherals_re_s,
        rdata_o         => gpio_rdata_s,
        -- Physical pin connections
        ledr_o          => ledr_ext_o,
        hex0_o          => hex0_ext_o,
        hex1_o          => hex1_ext_o,
        hex2_o          => hex2_ext_o,
        hex3_o          => hex3_ext_o,
        hex4_o          => hex4_ext_o,
        hex5_o          => hex5_ext_o,
        sw_i            => sw_ext_i
    );
	
	

    Timer_Inst : Basic_Timer
		GENERIC MAP(
			DATA_WIDTH =>DATA_BUS_WIDTH,
			ADDR_WIDTH =>ADDR_DATABUS_WIDTH
		)
        PORT MAP (
            clk_i   => MCLK_w,
            rst_i   => rst_b,
            addr_i  => data_bus_addr_s,
            wdata_i => mips_d_wdata_out_s,
            we_i    => data_Peripherals_we_s,
            re_i    => data_Peripherals_re_s,
            rdata_o => timer_rdata_s,
            pwm_o   => pwm_o,
            irq_o   => irq_timer_w
        );
		
		

	 
	 
	
	FIR_Accelerator_Inst : FIR_Accelerator
	GENERIC MAP (
		DATA_WIDTH => DATA_BUS_WIDTH,
		ADDR_WIDTH => ADDR_DATABUS_WIDTH
	)
	PORT MAP (
		mclk_i  => MCLK_w,       
		rst_i   => rst_b,
		addr_i  => data_bus_addr_s,
		wdata_i => mips_d_wdata_out_s,
		we_i    => data_Peripherals_we_s,
		re_i    => data_Peripherals_re_s,
		rdata_o => fir_rdata_s,  
		firclk_i => firclk_s,   
		irq_o   => irq_fir_w,
		firout_status_o => firout_status_s,
		fifoempty_status_o=> fifoempty_status_s
	);
	
	Interrupt_Controller_Inst : interrupt_controller
    GENERIC MAP (
        ADDR_WIDTH => ADDR_DATABUS_WIDTH,
        IRQ_COUNT  => 7
    )
    PORT MAP (
        -- System
        clk_i        => MCLK_w,
        rst_i        => rst_b,
        -- Bus Interface
        addr_i       => data_bus_addr_s,
        we_i         => data_Peripherals_we_s, 
        re_i         => data_Peripherals_re_s, 
        wdata_i      => mips_d_wdata_out_s,    
        rdata_o      => intc_rdata_s,      
        -- CPU Control
        gie_i        => gie_s,
        inta_i       => inta_s,
        -- IRQ Inputs from Peripherals
        Rx_irq_i     => uart_rx_irq_s, 
        Tx_irq_i     => uart_tx_irq_s, 
        Bt_irq_i     => irq_timer_w,
        Key1_irq_i   => irq_key1_s, 
        Key2_irq_i   => irq_key2_s, 
        Key3_irq_i   => irq_key3_s, 
        Fir_irq_i    => irq_fir_w,
		
		firout_status_i => firout_status_s,
		fifoempty_status_i=> fifoempty_status_s,
        -- Output to CPU
        intr_o       => intr_s
		
    );
	
	
	
	UART_Inst : UART
    GENERIC MAP (
        ADDR_WIDTH => ADDR_DATABUS_WIDTH
    )
    PORT MAP (
        -- System
        clk_i      => MCLK_w,
        rst_i      => rst_b,
        -- Bus Interface
        addr_i     => data_bus_addr_s,
        wdata_i    => mips_d_wdata_out_s,
        we_i       => data_Peripherals_we_s,
        re_i       => data_Peripherals_re_s,
        rdata_o    => uart_rdata_s,
        -- Physical Pins
        uart_rxd_i => uart_rxd_ext_i,
        uart_txd_o => uart_txd_ext_o,
        -- Interrupts
        rx_irq_o   => uart_rx_irq_s,
        tx_irq_o   => uart_tx_irq_s
    );
	
	
	
	irq_key1_s   <= not(key1);
    irq_key2_s   <= not(key2);
    irq_key3_s   <= not(key3);
	
	
	
	

    -------------------------------------------------------
    --  Bus Logic  
    -------------------------------------------------------

    -- Instruction Bus Logic
    inst_bus_addr_s <= mips_itcm_addr_out_s;  -- MIPS drives the instruction address
    inst_bus_data_s <= itcm_data_out_s;       -- ITCM drives the instruction data

    -- Data Bus Logic
    data_bus_addr_s <= mips_d_addr_out_s;     -- MIPS drives the data address
	data_bus_we_s <= mips_d_we_out_s WHEN rst_b = '0' ELSE '0';
	data_bus_re_s <= mips_d_re_out_s WHEN rst_b = '0' ELSE '0';


					 
					 
					 
	-- Main Address Decoder
	dtcm_cs_s <= '1' WHEN data_bus_addr_s(11) = '0' ELSE '0'; -- Addresses below 0x800
	Peripherals_cs_s <= '1' WHEN data_bus_addr_s(11) = '1' ELSE '0'; -- Addresses 0x800 and above
	
	--re/we with CS
	data_Peripherals_we_s <=  data_bus_we_s AND  Peripherals_cs_s;
    data_Peripherals_re_s <=  data_bus_re_s AND  Peripherals_cs_s;
	data_dtcm_we_s <=  data_bus_we_s AND  dtcm_cs_s;     
    data_dtcm_re_s <=  data_bus_re_s AND  dtcm_cs_s;  



	rst_b <= not(rst_i);
	
	
	
	Central_Read_Mux : PROCESS(ALL) 
BEGIN
	-- for optimaizer
    data_bus_data_s <= (OTHERS => 'X');
    

    IF data_bus_re_s = '1' THEN

        IF dtcm_cs_s = '1' THEN
            data_bus_data_s <= dtcm_rdata_s;
        ELSIF Peripherals_cs_s = '1' THEN

            CASE data_bus_addr_s IS
                WHEN ADDR_SW                     => data_bus_data_s <= gpio_rdata_s;
                WHEN ADDR_LEDR | ADDR_HEX0 | ADDR_HEX1 | ADDR_HEX2 | ADDR_HEX3 | ADDR_HEX4 | ADDR_HEX5 => data_bus_data_s <= gpio_rdata_s;

                WHEN ADDR_BTCTL | ADDR_BTCNT | ADDR_BTCCR0 | ADDR_BTCCR1 => data_bus_data_s <= timer_rdata_s;

                WHEN ADDR_FIRCTL | ADDR_FIRIN | ADDR_FIROUT | ADDR_COEF0_3 | ADDR_COEF4_7 => data_bus_data_s <= fir_rdata_s;
                
                WHEN ADDR_IE | ADDR_IFG | ADDR_TYPE => data_bus_data_s <= intc_rdata_s;
				
				WHEN ADDR_UTCL | ADDR_RXBF | ADDR_TXBF => data_bus_data_s <= uart_rdata_s;


                WHEN OTHERS => data_bus_data_s <= (OTHERS => '0');
            END CASE;
        ELSE

            data_bus_data_s <= (OTHERS => '0');
        END IF;
    END IF;

    -- iterapt priority
    IF inta_s = '0' THEN
        data_bus_data_s <= intc_rdata_s; 
    END IF;
    
END PROCESS Central_Read_Mux;

END structure;
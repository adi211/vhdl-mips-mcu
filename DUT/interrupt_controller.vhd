LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

-- =======================================================================
-- ENTITY: Interrupt Controller for MIPS MCU
-- =======================================================================
ENTITY interrupt_controller IS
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
        gie_i           : IN  STD_LOGIC; -- Global Interrupt Enable 
        inta_i          : IN  STD_LOGIC; -- Interrupt Acknowledge 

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
END ENTITY interrupt_controller;

-- =======================================================================
-- ARCHITECTURE
-- =======================================================================
ARCHITECTURE behavior OF interrupt_controller IS

    -- Register Address Map (based on project definition page 12)
    CONSTANT ADDR_IE   : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"840";
    CONSTANT ADDR_IFG  : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"841";
    CONSTANT ADDR_TYPE : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"842";

    -- Interrupt source bit positions in irq_vector_i and registers
    CONSTANT RXIFG_BIT   : INTEGER := 0; -- UART RX
    CONSTANT TXIFG_BIT   : INTEGER := 1; -- UART TX
    CONSTANT BTIFG_BIT   : INTEGER := 2; -- Basic Timer
    CONSTANT KEY1IFG_BIT : INTEGER := 3;
    CONSTANT KEY2IFG_BIT : INTEGER := 4;
    CONSTANT KEY3IFG_BIT : INTEGER := 5;
    CONSTANT FIRIFG_BIT  : INTEGER := 6; 

    -- Interrupt TYPE values (Interrupt Vector Table offsets)
    CONSTANT UART_RX_TYPE : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"08";
    CONSTANT UART_TX_TYPE : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"0C";
    CONSTANT BT_TYPE      : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"10";
    CONSTANT KEY1_TYPE    : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"14";
    CONSTANT KEY2_TYPE    : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"18";
    CONSTANT KEY3_TYPE    : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"1C";
	CONSTANT FIFOEMPTY_TYPE : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"20";
    CONSTANT FIROUT_TYPE     : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"24";
    CONSTANT NO_IRQ_TYPE  : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"00";

    -- Internal signals for registers
    SIGNAL ie_reg_s   : STD_LOGIC_VECTOR(IRQ_COUNT-1 DOWNTO 0) := (OTHERS => '0'); -- Interrupt Enable
    SIGNAL ifg_reg_s  : STD_LOGIC_VECTOR(IRQ_COUNT-1 DOWNTO 0) := (OTHERS => '0'); -- Interrupt Flag
    SIGNAL type_reg_s : STD_LOGIC_VECTOR(7 DOWNTO 0)           := (OTHERS => '0'); -- Interrupt Type
	
	-- helper signal to capture the interupt
	SIGNAL ifg_raw_s     : STD_LOGIC_VECTOR(IRQ_COUNT-1 DOWNTO 0) := (OTHERS => '0');

    -- Internal logic signals
    SIGNAL gated_irq_s   : STD_LOGIC_VECTOR(IRQ_COUNT-1 DOWNTO 0);
    SIGNAL rdata_mux_s   : STD_LOGIC_VECTOR(31 DOWNTO 0);

BEGIN

    -- =======================================================================
    -- 1. Bus Interface Logic
    -- =======================================================================

    -- Process for handling WRITE operations from the CPU (following your standard)
    Bus_Write_Proc : PROCESS(clk_i)
    BEGIN
		IF rst_i = '1' THEN
			ie_reg_s  <= (OTHERS => '0');
			ifg_raw_s <= (OTHERS => '0');
		ELSIF falling_edge(clk_i) THEN
			IF we_i = '1' THEN
				IF addr_i = ADDR_IE THEN
					ie_reg_s <= wdata_i(IRQ_COUNT-1 DOWNTO 0);
				END IF;
			END IF;
			
			ifg_raw_s(0) <= Rx_irq_i;
			ifg_raw_s(1) <= Tx_irq_i;
			ifg_raw_s(2) <= Bt_irq_i;
			ifg_raw_s(3) <= Key1_irq_i;
			ifg_raw_s(4) <= Key2_irq_i;
			ifg_raw_s(5) <= Key3_irq_i;
			ifg_raw_s(6) <= Fir_irq_i;
		END IF;
    END PROCESS Bus_Write_Proc;
	
	-- Combinatorial logic for handling READ operations from the CPU (Timer style)
	Bus_Read_Proc : PROCESS(addr_i, ie_reg_s, ifg_raw_s, type_reg_s)
	BEGIN
		-- Default assignment to handle the OTHERS case and prevent latches
		rdata_mux_s <= (OTHERS => '0');

		-- Decode the address to select the correct register for reading
		IF addr_i = ADDR_IE THEN
			rdata_mux_s <= std_logic_vector(resize(unsigned(ie_reg_s), 32));
		
		ELSIF addr_i = ADDR_IFG THEN
			
			rdata_mux_s <= std_logic_vector(resize(unsigned(ifg_reg_s), 32));
			
		ELSIF addr_i = ADDR_TYPE THEN
			rdata_mux_s <= std_logic_vector(resize(unsigned(type_reg_s), 32));
			
		END IF;
		
	END PROCESS Bus_Read_Proc;

    -- Drive output bus only when Read Enable is active
    rdata_o <= std_logic_vector(resize(unsigned(type_reg_s), 32)) WHEN inta_i = '0' ELSE 
				rdata_mux_s WHEN re_i = '1' ELSE 
				(OTHERS => '0'); 

    -- =======================================================================
    -- 2. Core Interrupt Logic
    -- =======================================================================

    -- Process to manage the Interrupt Flag (IFG) register state
    IFG_Logic_Proc : PROCESS(clk_i)
	VARIABLE ifg_next_v : STD_LOGIC_VECTOR(IRQ_COUNT-1 DOWNTO 0);

		BEGIN				
			IF rst_i = '1' THEN
					ifg_reg_s <= (OTHERS => '0');
				
			ELSIF rising_edge(clk_i) THEN
				ifg_next_v := ifg_reg_s OR ifg_raw_s;
				
				IF inta_i = '0' THEN
					CASE type_reg_s IS
						WHEN UART_RX_TYPE => ifg_next_v(RXIFG_BIT) := '0';
						WHEN UART_TX_TYPE => ifg_next_v(TXIFG_BIT) := '0';
						WHEN BT_TYPE      => ifg_next_v(BTIFG_BIT) := '0';
						
                        WHEN FIFOEMPTY_TYPE =>
							IF firout_status_i = '0' THEN
								ifg_next_v(FIRIFG_BIT) := '0';
							END IF;
							
                                
                        WHEN FIROUT_TYPE =>
                            ifg_next_v(FIRIFG_BIT) := '0';
                            
                        WHEN OTHERS => NULL;
                    END CASE;
                END IF;
						
				
				IF we_i = '1' and addr_i = ADDR_IFG THEN
					ifg_next_v := wdata_i(IRQ_COUNT-1 DOWNTO 0) OR ifg_raw_s;
				END IF;
				
				-- 3. Update the register
				ifg_reg_s <= ifg_next_v;
			END IF;
		
	END PROCESS IFG_Logic_Proc;

    -- Combinatorial: Generate gated IRQ vector (active AND enabled)
    gated_irq_s <= ifg_reg_s AND ie_reg_s;
	
	
	Type_reg_Proc : PROCESS(clk_i, rst_i) 
	BEGIN
		IF rst_i = '1' THEN
			type_reg_s <= (OTHERS => '0');
		ELSIF rising_edge(clk_i) THEN
			IF gated_irq_s(RXIFG_BIT) = '1' THEN
				type_reg_s <= UART_RX_TYPE;
			ELSIF gated_irq_s(TXIFG_BIT) = '1' THEN
				type_reg_s <= UART_TX_TYPE;
			ELSIF gated_irq_s(BTIFG_BIT) = '1' THEN
				type_reg_s <= BT_TYPE;
			ELSIF gated_irq_s(KEY1IFG_BIT) = '1' THEN
				type_reg_s <= KEY1_TYPE;
			ELSIF gated_irq_s(KEY2IFG_BIT) = '1' THEN
				type_reg_s <= KEY2_TYPE;
			ELSIF gated_irq_s(KEY3IFG_BIT) = '1' THEN
				type_reg_s <= KEY3_TYPE;
			ELSIF gated_irq_s(FIRIFG_BIT) = '1' THEN
				IF fifoempty_status_i = '1' THEN
					type_reg_s <= FIFOEMPTY_TYPE; --fifo empty is higher priority
				ELSIF firout_status_i = '1' THEN
					type_reg_s <= FIROUT_TYPE;
				END IF;
			ELSE
				type_reg_s <= NO_IRQ_TYPE;
			END IF;
		END IF;
	END PROCESS Type_reg_Proc; 


    -- Combinatorial: Generate the final INTR signal to the CPU
    -- The signal is active if there is at least one gated interrupt AND GIE is active.
    intr_o <= '1' WHEN (gated_irq_s /= (gated_irq_s'RANGE => '0')) AND (gie_i = '1')AND (inta_i = '1') ELSE '0';

END ARCHITECTURE behavior;
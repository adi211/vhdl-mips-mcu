LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
USE work.const_package.all; 
USE IEEE.NUMERIC_STD.ALL;

ENTITY UART IS
    GENERIC (
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        -- System Interface
        clk_i   : IN  STD_LOGIC;
        rst_i   : IN  STD_LOGIC;

        -- Bus Interface
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        we_i    : IN  STD_LOGIC;
        re_i    : IN  STD_LOGIC;
        rdata_o : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);

        -- Physical UART Pins
        uart_rxd_i : IN  STD_LOGIC;
        uart_txd_o : OUT STD_LOGIC;

        -- Interrupt Outputs
        rx_irq_o : OUT STD_LOGIC;
        tx_irq_o : OUT STD_LOGIC
    );
END ENTITY UART;

ARCHITECTURE rtl OF UART IS
    -- Internal Registers
    SIGNAL uctl_reg_s  : STD_LOGIC_VECTOR(7 DOWNTO 0) := x"09"; -- SWRST=1, Baud=115200
    SIGNAL rxbuf_reg_s : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL txbuf_reg_s : STD_LOGIC_VECTOR(7 DOWNTO 0);

    -- Signals to/from UART_RX
    SIGNAL rx_dv_s     : STD_LOGIC;
    SIGNAL rx_byte_s   : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL rx_busy_s   : STD_LOGIC;
    SIGNAL fe_s, pe_s, oe_s : STD_LOGIC;

    -- Signals to/from UART_TX
    SIGNAL tx_dv_s     : STD_LOGIC := '0';
    SIGNAL tx_busy_s   : STD_LOGIC;
    SIGNAL tx_done_s   : STD_LOGIC;

    -- Internal Logic
    SIGNAL clks_per_bit_s : INTEGER;
    SIGNAL busy_flag_s    : STD_LOGIC;
	
	SIGNAL rx_irq_flag_s : STD_LOGIC;
    SIGNAL tx_irq_flag_s : STD_LOGIC;
	
	SIGNAL rx_irq_flag_prev_s : STD_LOGIC := '0';
	SIGNAL tx_irq_flag_prev_s : STD_LOGIC := '0';
	
	
	SIGNAL rx_irq_gated_s      : STD_LOGIC;
    SIGNAL tx_irq_gated_s      : STD_LOGIC;
    SIGNAL rx_irq_gated_prev_s : STD_LOGIC := '0';
    SIGNAL tx_irq_gated_prev_s : STD_LOGIC := '0';

BEGIN

    -- Baud Rate Calculation
    clks_per_bit_s <= 260 WHEN uctl_reg_s(3) = '1' ELSE 3125; -- Example for 50MHz clock

    -- Busy Flag Logic
    busy_flag_s <= rx_busy_s OR tx_busy_s;

    -- ===================================
    -- Component Instantiations
    -- ===================================
    UART_RX_Inst : ENTITY work.UART_RX
        PORT MAP (
            SWRST          => uctl_reg_s(0),
            g_CLKS_PER_BIT => clks_per_bit_s,
            i_Clk          => clk_i,
            i_RX_Serial    => uart_rxd_i,
            PENA           => uctl_reg_s(1),
            PEV            => uctl_reg_s(2),
            o_RX_DV        => rx_dv_s,
            o_RX_Byte      => rx_byte_s,
            FE             => fe_s,
            PE             => pe_s,
            OE             => oe_s,
            RX_Busy        => rx_busy_s
        );

    UART_TX_Inst : ENTITY work.UART_TX
        PORT MAP (
            SWRST          => uctl_reg_s(0),
            g_CLKS_PER_BIT => clks_per_bit_s,
            i_Clk          => clk_i,
            i_TX_DV        => tx_dv_s,
            i_TX_Byte      => txbuf_reg_s,
            PENA           => uctl_reg_s(1),
            PEV            => uctl_reg_s(2),
            o_TX_Active    => tx_busy_s,
            o_TX_Serial    => uart_txd_o,
            o_TX_Done      => tx_done_s
        );

    -- ===================================
    -- Register and Interrupt Logic
    -- ===================================
	Register_Access_Proc : PROCESS(clk_i, rst_i)
	BEGIN
		IF rst_i = '1' THEN
			uctl_reg_s  <= x"09";
			rxbuf_reg_s <= (OTHERS => '0');
			txbuf_reg_s <= (OTHERS => '0');
			tx_dv_s     <= '0';
			rx_irq_flag_s     <= '0'; -- RX buffer is empty, no interrupt
			tx_irq_flag_s     <= '1'; -- TX is ready for data
		ELSIF rising_edge(clk_i) THEN 
			
			-- Default pulse de-assertion
			tx_dv_s <= '0';

			-------------------------------------------
			-- Level-Triggered Interrupt Logic
			-------------------------------------------
			-- RX Interrupt Flag (Set/Reset)
			IF rx_dv_s = '1' THEN
				rx_irq_flag_s  <= '1'; -- SET: New data has arrived
			ELSIF (re_i = '1' AND addr_i = ADDR_RXBF) THEN
				rx_irq_flag_s  <= '0'; -- RESET: CPU has read the data
			END IF;

			-- TX Interrupt Flag (Set/Reset)
			IF tx_done_s = '1' THEN
				tx_irq_flag_s  <= '1'; -- SET: Transmission is done, TX is ready
			ELSIF (we_i = '1' AND addr_i = ADDR_TXBF) THEN
				tx_irq_flag_s  <= '0'; -- RESET: CPU is writing new data, TX is now busy
			END IF;

			-------------------------------------------
			-- Register Write Logic
			-------------------------------------------
			IF we_i = '1' THEN
				IF addr_i = ADDR_UTCL THEN
					uctl_reg_s <= wdata_i(7 DOWNTO 0);
				ELSIF addr_i = ADDR_TXBF THEN
					txbuf_reg_s <= wdata_i(7 DOWNTO 0);
					tx_dv_s     <= '1'; -- Trigger the transmission
				END IF;
			END IF;

			-- Update RX Buffer
			IF rx_dv_s = '1' THEN
				rxbuf_reg_s <= rx_byte_s;
			END IF;
			
			-- Update UCTL status bits
			uctl_reg_s(4) <= fe_s;
			uctl_reg_s(5) <= pe_s;
			uctl_reg_s(6) <= oe_s;
			uctl_reg_s(7) <= busy_flag_s;
			
		END IF;
	END PROCESS Register_Access_Proc;

    -- Combinatorial Read MUX
    rdata_o <= std_logic_vector(resize(unsigned(rxbuf_reg_s), 32)) WHEN addr_i = ADDR_RXBF ELSE
           std_logic_vector(resize(unsigned(txbuf_reg_s), 32)) WHEN addr_i = ADDR_TXBF ELSE
           std_logic_vector(resize(unsigned(uctl_reg_s), 32))  WHEN addr_i = ADDR_UTCL ELSE
           (OTHERS => '0');
		   
		   
		   
		   
	-- logic for pulse irq
	
    Sync_Gated_Flags_Proc : PROCESS(clk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            rx_irq_gated_prev_s <= '0';
            tx_irq_gated_prev_s <= '0';
        ELSIF rising_edge(clk_i) THEN
            rx_irq_gated_prev_s <= rx_irq_gated_s;
            tx_irq_gated_prev_s <= tx_irq_gated_s;
        END IF;
    END PROCESS Sync_Gated_Flags_Proc;


    rx_irq_gated_s <= rx_irq_flag_s AND (NOT uctl_reg_s(0));
    tx_irq_gated_s <= tx_irq_flag_s AND (NOT uctl_reg_s(0));


    rx_irq_o <= rx_irq_gated_s AND (NOT rx_irq_gated_prev_s);
    tx_irq_o <= tx_irq_gated_s AND (NOT tx_irq_gated_prev_s);

END ARCHITECTURE rtl;
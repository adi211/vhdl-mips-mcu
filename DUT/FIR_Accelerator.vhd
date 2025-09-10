
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
USE work.aux_package.all;

ENTITY FIR_Accelerator IS
    GENERIC (
        DATA_WIDTH : INTEGER := 32;
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        -- Bus Interface (runs on MCLK)
        mclk_i  : IN STD_LOGIC; 
        rst_i   : IN STD_LOGIC;
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
        we_i    : IN  STD_LOGIC; -- Write Enable
        re_i    : IN  STD_LOGIC; -- Read Enable
        rdata_o : OUT STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);

        -- FIR Core Clock (potentially slower)
        firclk_i : IN STD_LOGIC;
        
        -- Interrupt to CPU
        irq_o   : OUT STD_LOGIC;
		firout_status_o : OUT STD_LOGIC;
		fifoempty_status_o: OUT STD_LOGIC
    );
END ENTITY FIR_Accelerator;

ARCHITECTURE rtl OF FIR_Accelerator IS

    -- Register Address Map (based on project definition page 12)
	constant ADDR_FIRCTL_I  : natural := 16#82C#;
	constant ADDR_FIRIN_I   : natural := 16#830#;
	constant ADDR_FIROUT_I  : natural := 16#834#;
	constant ADDR_COEF0_3_I : natural := 16#838#;
	constant ADDR_COEF4_7_I : natural := 16#83C#;
	--fifo constants
	CONSTANT FIFO_DEPTH      : INTEGER := 8;
    CONSTANT FIFO_ADDR_WIDTH : INTEGER := 3;

    -- Registers
    SIGNAL firctl_reg_s   : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL coef0_3_reg_s  : STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL coef4_7_reg_s  : STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
	SIGNAL firin_reg_s  : STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
	
	--bus mux out
	signal rdata_mux_s : std_logic_vector(DATA_WIDTH-1 downto 0);
	
    
    -- Abstract Signals
    SIGNAL fir_ena_s : STD_LOGIC;
	SIGNAL fir_rst_s : STD_LOGIC;
	SIGNAL fifo_empty_s : STD_LOGIC;
	SIGNAL fifo_full_s  : STD_LOGIC;
	SIGNAL fifo_rst_s    : STD_LOGIC;
    SIGNAL fifo_wen_s    : STD_LOGIC;
    
	--- ren from fir to fifo
	SIGNAL fifo_ren_s    : STD_LOGIC;
	SIGNAL fifo_ren_synced_s : STD_LOGIC;
	
	-- FIFO internal memory
    TYPE fifo_t IS ARRAY (0 TO FIFO_DEPTH-1) OF STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL fifo_array_data : fifo_t;

    -- FIFO Pointers and counter
    SIGNAL wr_ptr_s  : UNSIGNED(FIFO_ADDR_WIDTH-1 DOWNTO 0) := (OTHERS => '0');
    SIGNAL rd_ptr_s  : UNSIGNED(FIFO_ADDR_WIDTH-1 DOWNTO 0) := (OTHERS => '0');
    SIGNAL count_s   : INTEGER RANGE 0 TO FIFO_DEPTH := 0;
    
    -- Data from FIFO to FIR core
    SIGNAL data_from_fifo_to_fir : STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0); -- Data from FIFO to FIR core
	

    -- FIR Core Internal Signals TYPES
    SUBTYPE fir_sample_t   IS UNSIGNED(31 DOWNTO 0);
    SUBTYPE fir_coeff_t    IS UNSIGNED(7 DOWNTO 0);
    SUBTYPE fir_product_t  IS UNSIGNED(39 DOWNTO 0);
	
	SUBTYPE sum_stage1_t   IS UNSIGNED(40 DOWNTO 0); -- 33 bits
	SUBTYPE sum_stage2_t   IS UNSIGNED(41 DOWNTO 0); -- 34 bits
	SUBTYPE final_sum_t    IS UNSIGNED(42 DOWNTO 0); -- 35 bits
	
	
	
	

    -- Shift register for sample history
    TYPE history_t IS ARRAY (0 TO 7) OF fir_sample_t;
    SIGNAL history_s : history_t := (OTHERS => (OTHERS => '0'));
    
    -- Unpacked coefficients
    TYPE coeffs_t IS ARRAY (0 TO 7) OF fir_coeff_t;
    SIGNAL coeffs_s : coeffs_t;

    -- Intermediate products from multipliers
    TYPE products_t IS ARRAY (0 TO 7) OF fir_product_t;
    SIGNAL products_s : products_t;
    
    TYPE sum_array_4_t IS ARRAY (0 TO 3) OF sum_stage1_t; -- השתמש בטיפוס החדש
	SIGNAL sum_stage1_s : sum_array_4_t;
	 
	TYPE sum_array_2_t IS ARRAY (0 TO 1) OF sum_stage2_t; -- השתמש בטיפוס החדש
	SIGNAL sum_stage2_s : sum_array_2_t;
	 
	SIGNAL final_sum_s : final_sum_t; -- השתמש בטיפוס החדש -- This is also a 32-bit unsigned
	
    
    -- Signals from FIR Core Logic
    SIGNAL fir_core_output_s : STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL firifg_s          : STD_LOGIC; -- Internal Interrupt Flag
	
	-- for fifo empty IFG only one cycle pulse
	SIGNAL fifo_empty_prev_s  : STD_LOGIC;
	SIGNAL fifo_empty_pulse_s : STD_LOGIC;
	
	SIGNAL fir_res_ready_s  : STD_LOGIC;
	SIGNAL fir_res_ready_synced_s : STD_LOGIC;
	SIGNAL fir_data_ready_s : STD_LOGIC;
	
	SIGNAL fifo_empty_last_s: STD_LOGIC;
	SIGNAL fir_res_ready_status: STD_LOGIC;
	

BEGIN
    
	
	-- Instantiation of the clock synchronizer component
    U_CLK_SYNC : clk_synchronizer
	PORT MAP (
        -- Source Domain Connections
        firclk_i => firclk_i,   
        data_i   => fifo_ren_s,   
        
        -- Destination Domain Connections
        mclk_i      => mclk_i,       
        data_sync_o => fifo_ren_synced_s, 
        
        -- General Connection
        rst_i => rst_i
    );

		-- Instantiation of the clock synchronizer component
    U_CLK_SYNC1 : clk_synchronizer
	PORT MAP (
        -- Source Domain Connections
        firclk_i => firclk_i,   
        data_i   => fir_res_ready_s,   
        
        -- Destination Domain Connections
        mclk_i      => mclk_i,       
        data_sync_o => fir_res_ready_synced_s, 
        
        -- General Connection
        rst_i => rst_i
    );


    ----------------------------------------------------------------
    -- Process 1: Bus Write Logic (on MCLK)
    -- Handles writes from the CPU to the FIR's registers.
    ----------------------------------------------------------------
    Bus_Write_Proc : PROCESS(mclk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            firctl_reg_s  <= (OTHERS => '0');
            coef0_3_reg_s <= (OTHERS => '0');
            coef4_7_reg_s <= (OTHERS => '0');
			firin_reg_s   <= (OTHERS => '0');
        ELSIF falling_edge(mclk_i) THEN
            -- Default assignment to de-assert pulse signals
            
			
			firctl_reg_s(4)<= '0';
			firctl_reg_s(5)<= '0';
            IF we_i = '1' THEN
				case to_integer(unsigned(addr_i)) is
					when ADDR_FIRCTL_I =>
						 firctl_reg_s(7 downto 4) <= wdata_i(7 downto 4);
						 firctl_reg_s(1 downto 0) <= wdata_i(1 downto 0);
					when ADDR_FIRIN_I   => firin_reg_s   <= wdata_i;
					when ADDR_COEF0_3_I => coef0_3_reg_s <= wdata_i;
					when ADDR_COEF4_7_I => coef4_7_reg_s <= wdata_i;
					when others => null;
				end case;    
            END IF;
        END IF;
    END PROCESS Bus_Write_Proc;
	
	
	with to_integer(unsigned(addr_i)) select
		rdata_mux_s <= (DATA_WIDTH-1 downto 8 => '0') &firctl_reg_s(7 downto 4) & fifo_full_s & fifo_empty_s & firctl_reg_s(1 downto 0)  when ADDR_FIRCTL_I,
						fir_core_output_s                                   when ADDR_FIROUT_I,
						coef0_3_reg_s                                       when ADDR_COEF0_3_I,
						coef4_7_reg_s                                       when ADDR_COEF4_7_I,
						firin_reg_s                                         when ADDR_FIRIN_I,
						(others => '0')                                     when others;
						
		rdata_o <= rdata_mux_s when re_i = '1' else (others => '0');

	-- Abstract Signals
    fir_ena_s     <= firctl_reg_s(0);
	fir_rst_s     <= firctl_reg_s(1);
	fifo_rst_s    <= firctl_reg_s(4);
    fifo_wen_s    <= firctl_reg_s(5);


	 ----------------------------------------------------------------
    --  FIFO Logic (on MCLK)
    ----------------------------------------------------------------
    fifo_proc : PROCESS(mclk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            wr_ptr_s <= (OTHERS => '0');
            rd_ptr_s <= (OTHERS => '0');
            count_s  <= 0;
			fifo_empty_prev_s <= '1';
			
        ELSIF rising_edge(mclk_i) THEN
            IF fifo_rst_s = '1' THEN -- Check for FIFO reset bit from control register
                wr_ptr_s <= (OTHERS => '0');
                rd_ptr_s <= (OTHERS => '0');
                count_s  <= 0;
				
            ELSE 
				fifo_empty_prev_s <= fifo_empty_s;
				
                -- Write operation
                IF (fifo_wen_s = '1' AND fifo_full_s = '0') THEN
                    fifo_array_data(to_integer(wr_ptr_s)) <= firin_reg_s;
                    wr_ptr_s <= wr_ptr_s + 1;
					
					
                END IF;

                -- Read operation
                IF (fifo_ren_synced_s = '1' AND fifo_empty_s = '0') THEN
                    rd_ptr_s <= rd_ptr_s + 1;
					
                END IF;
            
                -- Counter logic
                IF (fifo_wen_s = '1' AND fifo_full_s = '0' AND (fifo_ren_synced_s = '0' OR fifo_empty_s = '1')) THEN
                    count_s <= count_s + 1;
                ELSIF (fifo_ren_synced_s = '1' AND fifo_empty_s = '0' AND (fifo_wen_s = '0' OR fifo_full_s = '1')) THEN
                    count_s <= count_s - 1;
                END IF;
            END IF;
        END IF;
    END PROCESS fifo_proc;

    -- Combinational logic for FIFO outputs
    
    fifo_empty_s <= '1' WHEN count_s = 0 ELSE '0';
    fifo_full_s  <= '1' WHEN count_s = FIFO_DEPTH ELSE '0';
	data_from_fifo_to_fir <= fifo_array_data(to_integer(rd_ptr_s)) ;

    ----------------------------------------------------------------
    -- FIR Core Synchronous Logic (on FIRCLK)
    ----------------------------------------------------------------
FIR_Core_Proc : PROCESS(firclk_i, rst_i)
    variable products_v   : products_t    := (others => (others => '0'));
    variable sum_stage1_v : sum_array_4_t := (others => (others => '0'));
    variable sum_stage2_v : sum_array_2_t := (others => (others => '0'));
    variable final_sum_v  : final_sum_t  := (others => '0');
begin
    if rst_i = '1' then
        history_s <= (others => (others => '0'));
		coeffs_s <= (others => (others => '0'));
		fifo_ren_s <= '0';
		fir_res_ready_s <= '0';
		fir_data_ready_s<= '0';
		fir_res_ready_status<= '0';

    elsif rising_edge(firclk_i) then
        
		fifo_empty_last_s <= fifo_empty_s;
		fir_res_ready_status<= '0';
		if (fir_rst_s = '1') then
			history_s <= (others => (others => '0'));
		
        ELSE 
			IF (fir_ena_s = '1' and fifo_empty_s = '0') then
				fifo_ren_s <= not(fifo_ren_s);
				fir_data_ready_s <= '1';
				
				coeffs_s(0) <= unsigned(coef0_3_reg_s(7  downto 0));
				coeffs_s(1) <= unsigned(coef0_3_reg_s(15 downto 8));
				coeffs_s(2) <= unsigned(coef0_3_reg_s(23 downto 16));
				coeffs_s(3) <= unsigned(coef0_3_reg_s(31 downto 24));
				coeffs_s(4) <= unsigned(coef4_7_reg_s(7  downto 0));
				coeffs_s(5) <= unsigned(coef4_7_reg_s(15 downto 8));
				coeffs_s(6) <= unsigned(coef4_7_reg_s(23 downto 16));
				coeffs_s(7) <= unsigned(coef4_7_reg_s(31 downto 24));

				history_s(0) <= unsigned(data_from_fifo_to_fir);
				history_s(1 to 7) <= history_s(0 to 6);
			end if;
				
			if (fir_data_ready_s = '1'and fir_ena_s = '1' and fifo_empty_last_s= '0') then
					
				for i in 0 to 7 loop
					products_v(i) := history_s(i) * coeffs_s(i);
				end loop;
				fir_res_ready_status<= '1';
				sum_stage1_v(0) := resize(products_v(0), 41) + resize(products_v(1), 41);
				sum_stage1_v(1) := resize(products_v(2), 41) + resize(products_v(3), 41);
				sum_stage1_v(2) := resize(products_v(4), 41) + resize(products_v(5), 41);
				sum_stage1_v(3) := resize(products_v(6), 41) + resize(products_v(7), 41);
				
				sum_stage2_v(0) := resize(sum_stage1_v(0), 42) + resize(sum_stage1_v(1), 42);
				sum_stage2_v(1) := resize(sum_stage1_v(2), 42) + resize(sum_stage1_v(3), 42);
				
				final_sum_v := resize(sum_stage2_v(0), 43) + resize(sum_stage2_v(1), 43);

				fir_core_output_s <= std_logic_vector(final_sum_v(39 downto 8));
				
				fir_res_ready_s <= not(fir_res_ready_s);
			end if;
        end if;
    end if;
end process;


	


	
	fifo_empty_pulse_s <= '1' WHEN (fifo_empty_s = '1' AND fifo_empty_prev_s = '0') ELSE '0';
	
	irq_o <= fir_res_ready_synced_s or fifo_empty_pulse_s;
	
	
    firout_status_o<= fir_data_ready_s ;
	fifoempty_status_o<= fifo_empty_s ;

END ARCHITECTURE rtl;
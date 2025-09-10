LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY MCU_Top_tb IS
END ENTITY MCU_Top_tb;

ARCHITECTURE tb OF MCU_Top_tb IS
    -- Clock period
    CONSTANT CLK_PERIOD : time := 20 ns; -- 50 MHz

    -- System Signals
    SIGNAL clk_tb_s : STD_LOGIC := '0';
    SIGNAL rst_tb_s : STD_LOGIC;

    -- DUT I/O Signals
    SIGNAL ledr_tb_s : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL hex0_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL hex1_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL hex2_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL hex3_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL hex4_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL hex5_tb_s : STD_LOGIC_VECTOR(6 DOWNTO 0);
    SIGNAL sw_tb_s   : STD_LOGIC_VECTOR(7 DOWNTO 0) := (others => '0');
    SIGNAL key1_tb_s : STD_LOGIC := '1';
    SIGNAL key2_tb_s : STD_LOGIC := '1';
    SIGNAL key3_tb_s : STD_LOGIC := '1';
    SIGNAL pwm_tb_s  : STD_LOGIC;

    -- UART Signals
    SIGNAL uart_rxd_tb_s : STD_LOGIC := '1'; -- UART RX pin, idle is '1'
    SIGNAL uart_txd_tb_s : STD_LOGIC;       -- UART TX pin

BEGIN
    -- Clock and Reset Generators
    clk_tb_s <= not clk_tb_s after CLK_PERIOD/2;
    rst_tb_s <= '0', '1' after 3*CLK_PERIOD; -- ✨ Active-High Reset

    -- UART Loopback: Connects TX output to RX input
    uart_rxd_tb_s <= uart_txd_tb_s;

    -- DUT (Device Under Test) Instantiation
    DUT : entity work.MCU_Top
        port map (
            clk_i          => clk_tb_s,
            rst_i          => rst_tb_s,
            key1           => key1_tb_s,
            key2           => key2_tb_s,
            key3           => key3_tb_s,
            ledr_ext_o     => ledr_tb_s,
            hex0_ext_o     => hex0_tb_s,
            hex1_ext_o     => hex1_tb_s,
            hex2_ext_o     => hex2_tb_s,
            hex3_ext_o     => hex3_tb_s,
            hex4_ext_o     => hex4_tb_s,
            hex5_ext_o     => hex5_tb_s,
            sw_ext_i       => sw_tb_s,
            uart_rxd_ext_i => uart_rxd_tb_s,
            uart_txd_ext_o => uart_txd_tb_s,
            pwm_o          => pwm_tb_s
        );

    -- Stimulus Process for Switches (Dynamic)
    sw_stim_proc : process
        variable sw_val : unsigned(7 downto 0) := x"00";
    begin
        -- Wait for reset to finish
        wait until rst_tb_s = '0'; 
        
        -- Loop forever, changing the switch value every 200 microseconds
        loop
            sw_tb_s <= std_logic_vector(sw_val);
            wait for 200 us; -- Wait for 200 microseconds
            sw_val := sw_val + 1;
        end loop;
    end process sw_stim_proc;

    -- Stimulus Process for Keys (Optional)
    key_stim_proc : process
    begin
        -- Wait for reset to finish
        wait until rst_tb_s = '0';
        wait for 1000 us; -- Wait a while

        -- --- Simulate KEY1 Press ---
        report "Simulating KEY1 press...";
        key1_tb_s <= '0'; -- Press button (active-low)
        wait for 5 * CLK_PERIOD; 
        key1_tb_s <= '1'; -- Release button
        
        wait; -- End of this stimulus
    end process key_stim_proc;

END tb;
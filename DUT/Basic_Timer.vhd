--------------------------------------------------------------------------------
-- File: Basic_Timer.vhd (v2.5 - Deadlock Fix)
-- Description: This version fixes a critical deadlock in the counter reset
--              logic by removing the '(btcl0_latch_s /= 0)' condition,
--              allowing the initial compare value to be latched correctly.
--------------------------------------------------------------------------------

LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY Basic_Timer IS
    GENERIC (
        DATA_WIDTH : INTEGER := 32;
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        clk_i : IN STD_LOGIC;
        rst_i : IN STD_LOGIC;
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
        we_i    : IN  STD_LOGIC;
        re_i    : IN  STD_LOGIC;
        rdata_o : OUT STD_LOGIC_VECTOR(DATA_WIDTH-1 DOWNTO 0);
        pwm_o : OUT STD_LOGIC;
        irq_o : OUT STD_LOGIC
		
    );
END ENTITY Basic_Timer;

ARCHITECTURE rtl OF Basic_Timer IS

    -- Register Address Map
    CONSTANT ADDR_BTCTL  : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"81C";
    CONSTANT ADDR_BTCNT  : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"820";
    CONSTANT ADDR_BTCCR0 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"824";
    CONSTANT ADDR_BTCCR1 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"828";

    -- Internal Signals
    SIGNAL btctl_reg_s : STD_LOGIC_VECTOR(7 DOWNTO 0);
    SIGNAL btcnt_s : UNSIGNED(DATA_WIDTH-1 DOWNTO 0) := (OTHERS => '0');
    SIGNAL btccr0_reg_s : UNSIGNED(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL btccr1_reg_s : UNSIGNED(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL btcl0_latch_s : UNSIGNED(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL btcl1_latch_s : UNSIGNED(DATA_WIDTH-1 DOWNTO 0);
    SIGNAL pwm_out_internal_s : STD_LOGIC;
    SIGNAL clk_divider_cnt_s : UNSIGNED(2 DOWNTO 0);
    SIGNAL btifg_s : STD_LOGIC;

    -- Interrupt Constants
    CONSTANT IRQ_VAL_24 : UNSIGNED(DATA_WIDTH-1 DOWNTO 0) := to_unsigned(2**24 - 1, DATA_WIDTH);
    CONSTANT IRQ_VAL_28 : UNSIGNED(DATA_WIDTH-1 DOWNTO 0) := to_unsigned(2**28 - 1, DATA_WIDTH);
    CONSTANT IRQ_VAL_32 : UNSIGNED(DATA_WIDTH-1 DOWNTO 0) := (OTHERS => '1');
	
	
	SIGNAL btcnt_23_prev_s  : STD_LOGIC;
    SIGNAL btcnt_27_prev_s  : STD_LOGIC;
    SIGNAL btcnt_31_prev_s  : STD_LOGIC;

BEGIN

    -- Process 1: Bus Interface (Falling Edge)
    Bus_Write_Proc : PROCESS(clk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            btctl_reg_s   <= x"20";
            btccr0_reg_s <= (OTHERS => '0');
            btccr1_reg_s <= (OTHERS => '0');
        ELSIF falling_edge(clk_i) THEN
            IF we_i = '1' THEN
                IF addr_i = ADDR_BTCTL THEN
                    btctl_reg_s <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_BTCCR0 THEN
                    btccr0_reg_s <= unsigned(wdata_i);
                ELSIF addr_i = ADDR_BTCCR1 THEN
                    btccr1_reg_s <= unsigned(wdata_i);
		--		ELSIF addr_i = ADDR_BTCNT THEN
        --            btcnt_s <= unsigned(wdata_i);	
                END IF;
            END IF;
        END IF;
    END PROCESS Bus_Write_Proc;

  Timer_Engine_Proc : PROCESS(clk_i, rst_i)
        VARIABLE v_tick_enable : BOOLEAN;
    BEGIN
        IF rst_i = '1' THEN
            btcnt_s           <= (OTHERS => '0');
            btcl0_latch_s     <= (OTHERS => '0');
            btcl1_latch_s     <= (OTHERS => '0');
            clk_divider_cnt_s <= (OTHERS => '0');
            pwm_out_internal_s    <= '0';
        --    btifg_s           <= '0';
        ELSIF rising_edge(clk_i) THEN
            
            IF btctl_reg_s(2) = '1' THEN -- BTCLR bit
                btcnt_s       <= (OTHERS => '0');
                btcl0_latch_s <= btccr0_reg_s; -- עדכון מאולץ של ה-LATCH
                btcl1_latch_s <= btccr1_reg_s; -- עדכון מאולץ של ה-LATCH
            --    btifg_s       <= '0';
                pwm_out_internal_s <= '0';
            ELSE
                
                IF btctl_reg_s(5) = '0' THEN -- BTHOLD bit is '0' (timer is running)
                    clk_divider_cnt_s <= clk_divider_cnt_s + 1;
                END IF;
               
                v_tick_enable := false;
				-- Clock Division Logic
                CASE btctl_reg_s(4 DOWNTO 3) IS -- BTSSELx bits
                    WHEN "00" => v_tick_enable := true;
                    WHEN "01" => IF clk_divider_cnt_s(0) = '1' THEN v_tick_enable := true; END IF;
                    WHEN "10" => IF clk_divider_cnt_s(1 DOWNTO 0) = "11" THEN v_tick_enable := true; END IF;
                    WHEN "11" => IF clk_divider_cnt_s = "111" THEN v_tick_enable := true; END IF;
                    WHEN OTHERS => v_tick_enable := false;
                END CASE;
                
                IF v_tick_enable AND btctl_reg_s(5) = '0' THEN -- Process only if tick is enabled and not in HOLD
                    
                    -- Counter Logic & Latch Update on Overflow
                    IF btcnt_s = btcl0_latch_s THEN
                        btcnt_s       <= (OTHERS => '0');
                        btcl0_latch_s <= btccr0_reg_s;
                        btcl1_latch_s <= btccr1_reg_s;
                --        btifg_s       <= '1'; -- Set interrupt flag on overflow
                    ELSE
                        btcnt_s <= btcnt_s + 1;
                    END IF;
                    
                    -- PWM Output Logic
                    CASE btctl_reg_s(7) IS -- BTOUTMD bit
                        WHEN '0' => -- Mode 0: Set/Reset
                            IF btcnt_s = btcl1_latch_s THEN pwm_out_internal_s <= '1'; END IF;
                            IF btcnt_s = btcl0_latch_s THEN pwm_out_internal_s <= '0'; END IF;
                        WHEN '1' => -- Mode 1: Reset/Set
                            IF btcnt_s = btcl0_latch_s THEN pwm_out_internal_s <= '1'; END IF;
                            IF btcnt_s = btcl1_latch_s THEN pwm_out_internal_s <= '0'; END IF;
                        WHEN OTHERS => NULL;
                    END CASE;
                END IF;

            END IF; -- End of main IF for BTCLR
        END IF; -- End of rising_edge
    END PROCESS Timer_Engine_Proc;

    -- Combinatorial Logic for Read Bus
  
	rdata_o <= std_logic_vector(to_unsigned(0, DATA_WIDTH - 8)) & btctl_reg_s WHEN addr_i = ADDR_BTCTL ELSE
           std_logic_vector(btcnt_s)                                     WHEN addr_i = ADDR_BTCNT ELSE
           std_logic_vector(btcl0_latch_s)                                WHEN addr_i = ADDR_BTCCR0 ELSE
           std_logic_vector(btcl1_latch_s)                                WHEN addr_i = ADDR_BTCCR1 ELSE
           (OTHERS => '0'); -- Default value for any other address

    pwm_o <= pwm_out_internal_s WHEN btctl_reg_s(6) = '1' ELSE '0';
	
	
	
	PROCESS (clk_i, rst_i)
	BEGIN
		IF rst_i = '1' THEN
			btcnt_23_prev_s <= '0';
			btcnt_27_prev_s <= '0';
			btcnt_31_prev_s <= '0';
		ELSIF rising_edge(clk_i) THEN
			btcnt_23_prev_s <= btcnt_s(23);
			btcnt_27_prev_s <= btcnt_s(27);
			btcnt_31_prev_s <= btcnt_s(31);
		END IF;
	END PROCESS;
	
    irq_o <= '1' WHEN (btctl_reg_s(5) = '0') AND ( -- Assuming bit 5 is a general interrupt enable
						-- Mode "00": Interrupt on counter equals period (BTCL0). (Original logic remains)
						(btctl_reg_s(1 DOWNTO 0) = "00" AND btcnt_s = btcl0_latch_s AND btcl0_latch_s /= x"00000000") OR
						-- Mode "01": Interrupt on falling edge of counter bit 23
						(btctl_reg_s(1 DOWNTO 0) = "01" AND btcnt_23_prev_s = '1' AND btcnt_s(23) = '0') OR
						-- Mode "10": Interrupt on falling edge of counter bit 27
						(btctl_reg_s(1 DOWNTO 0) = "10" AND btcnt_27_prev_s = '1' AND btcnt_s(27) = '0') OR
						-- Mode "11": Interrupt on falling edge of counter bit 31 (overflow)
						(btctl_reg_s(1 DOWNTO 0) = "11" AND btcnt_31_prev_s = '1' AND btcnt_s(31) = '0')) 
						ELSE '0';

END ARCHITECTURE rtl;

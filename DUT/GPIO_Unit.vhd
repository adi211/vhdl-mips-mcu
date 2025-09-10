--------------------------------------------------------------------------------
-- File: GPIO_Unit.vhd (v2.1 - Final)
-- Description: A general-purpose I/O unit with full address decoding.
--              Uses IF/ELSIF for robust address decoding.
--------------------------------------------------------------------------------
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
USE work.aux_package.all; 

ENTITY GPIO_Unit IS
    GENERIC (
        ADDR_WIDTH : INTEGER := 12
    );
    PORT (
        -- System Signals
        clk_i   : IN  STD_LOGIC;
        rst_i   : IN  STD_LOGIC;

        -- Full bus interface
        addr_i  : IN  STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0);
        wdata_i : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        we_i    : IN  STD_LOGIC; -- Write Enable
        re_i    : IN  STD_LOGIC; -- Read Enable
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
END ENTITY GPIO_Unit;

ARCHITECTURE rtl OF GPIO_Unit IS

    -- Address Map Constants
    CONSTANT ADDR_LEDR : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"800";
    CONSTANT ADDR_HEX0 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"804";
    CONSTANT ADDR_HEX1 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"805";
    CONSTANT ADDR_HEX2 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"808";
    CONSTANT ADDR_HEX3 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"809";
    CONSTANT ADDR_HEX4 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"80C";
    CONSTANT ADDR_HEX5 : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"80D";
    CONSTANT ADDR_SW   : STD_LOGIC_VECTOR(ADDR_WIDTH-1 DOWNTO 0) := x"810";

    -- Internal data signals
    SIGNAL ledr_data_s : STD_LOGIC_VECTOR(7 DOWNTO 0);

    TYPE t_hex_data_array IS ARRAY(0 TO 5) OF STD_LOGIC_VECTOR(7 DOWNTO 0);
    TYPE t_hex_decoded_array IS ARRAY(0 TO 5) OF STD_LOGIC_VECTOR(6 DOWNTO 0);

    SIGNAL hex_data_s    : t_hex_data_array;
    SIGNAL hex_decoded_s : t_hex_decoded_array;
	

BEGIN


    GPIO_Write_Proc : PROCESS(clk_i, rst_i)
    BEGIN
        IF rst_i = '1' THEN
            ledr_data_s  <= (OTHERS => '0');
            hex_data_s   <= (OTHERS => (OTHERS => '0'));
        ELSIF falling_edge(clk_i) THEN
            IF we_i = '1' THEN
                IF addr_i = ADDR_LEDR THEN
                    ledr_data_s <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX0 THEN
                    hex_data_s(0) <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX1 THEN
                    hex_data_s(1) <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX2 THEN
                    hex_data_s(2) <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX3 THEN
                    hex_data_s(3) <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX4 THEN
                    hex_data_s(4) <= wdata_i(7 DOWNTO 0);
                ELSIF addr_i = ADDR_HEX5 THEN
                    hex_data_s(5) <= wdata_i(7 DOWNTO 0);
                END IF;
            END IF;
        END IF;
    END PROCESS GPIO_Write_Proc;

    ---------------------------------------------------------------------------
    -- Combinatorial Read Process
    ---------------------------------------------------------------------------
	rdata_o <= (31 downto 8 => '0') & sw_i when (re_i = '1' and addr_i = ADDR_SW) else (others => '0');

    ---------------------------------------------------------------------------
    -- HEX Display Decoder Instantiation
    ---------------------------------------------------------------------------
    Decoder_Gen : FOR i IN 0 TO 5 GENERATE
        Decoder_Inst : entity work.LCD_Decoder
            PORT MAP(
                data  => hex_data_s(i)(3 DOWNTO 0),
                HEX_i => hex_decoded_s(i)
            );
    END GENERATE Decoder_Gen;

    -- Output Assignments
    ledr_o <= ledr_data_s;
    hex0_o <= hex_decoded_s(0);
    hex1_o <= hex_decoded_s(1);
    hex2_o <= hex_decoded_s(2);
    hex3_o <= hex_decoded_s(3);
    hex4_o <= hex_decoded_s(4);
    hex5_o <= hex_decoded_s(5);
	

END ARCHITECTURE rtl;

---------------------------------------------------------------------
-- Instruction Tightly-Coupled Memory (ITCM)
-- This module implements a Read-Only Memory (ROM) for instructions
-- using Altera's altsyncram megafunction.
---------------------------------------------------------------------
LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;
LIBRARY altera_mf;
USE altera_mf.altera_mf_components.all;
USE work.const_package.all;
USE work.cond_comilation_package.all;

ENTITY ITCM IS
    GENERIC(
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
END ITCM;

ARCHITECTURE rtl OF ITCM IS

	SIGNAL itcm_addr_w 		: STD_LOGIC_VECTOR(ITCM_ADDR_WIDTH-1 DOWNTO 0);

BEGIN

	G1: 
	if (WORD_GRANULARITY = True) generate 		-- i.e. each WORD has unique address
		itcm_addr_w <= addr_i;
	elsif (WORD_GRANULARITY = False) generate 	-- i.e. each BYTE has unique address
		itcm_addr_w <= addr_i & "00";
	end generate;
	-- Instantiate the Altera Synchronous RAM as a ROM
	inst_memory: altsyncram
	GENERIC MAP (
		operation_mode => "ROM",
		width_a => DATA_BUS_WIDTH,
		widthad_a => ITCM_ADDR_WIDTH,
		numwords_a => WORDS_NUM,
		lpm_hint => "ENABLE_RUNTIME_MOD = YES,INSTANCE_NAME = ITCM",
		lpm_type => "altsyncram",
		outdata_reg_a => "UNREGISTERED",
		init_file => "C:\Users\adi\Desktop\test3\bin\M9K\ITCM.hex",
		intended_device_family => "Cyclone"
	)
	PORT MAP (
		clock0     => clk_i,
		address_a  => itcm_addr_w, 
		q_a 	   => data_o 
	);
	
END rtl;








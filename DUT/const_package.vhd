---------------------------------------------------------------------------------------------
-- Copyright 2025 Hananya Ribo 
-- Advanced CPU architecture and Hardware Accelerators Lab 361-1-4693 BGU
---------------------------------------------------------------------------------------------
library IEEE;
use ieee.std_logic_1164.all;


package const_package is
---------------------------------------------------------
--	IDECODE constants
---------------------------------------------------------
	constant R_TYPE_OPC : 	STD_LOGIC_VECTOR(5 DOWNTO 0) := "000000";
	constant LW_OPC : 		STD_LOGIC_VECTOR(5 DOWNTO 0) := "100011";
	constant SW_OPC : 		STD_LOGIC_VECTOR(5 DOWNTO 0) := "101011";
	constant BEQ_OPC : 		STD_LOGIC_VECTOR(5 DOWNTO 0) := "000100";
	constant ANDI_OPC : 	STD_LOGIC_VECTOR(5 DOWNTO 0) := "001100";
	constant ORI_OPC : 		STD_LOGIC_VECTOR(5 DOWNTO 0) := "001101";
	constant ADDI_OPC : 	STD_LOGIC_VECTOR(5 DOWNTO 0) := "001000";
	
	
	constant ADDIU_OPC : 	STD_LOGIC_VECTOR(5 DOWNTO 0) := "001001";
	
	
	-- Arithmetic addition
	constant mul_OPC : 	    STD_LOGIC_VECTOR(5 DOWNTO 0) := "011100";
	
	-- Logical addition
	constant xor_imm :   	STD_LOGIC_VECTOR(5 DOWNTO 0) := "001110";
	
	-- Data transfer instruction addition
	constant load_upper_imm : 	   STD_LOGIC_VECTOR(5 DOWNTO 0) := "001111";
	
	-- Conditional Branch Instructions addition
	constant branch_on_not_equal : STD_LOGIC_VECTOR(5 DOWNTO 0) := "000101";
	
	-- Comparison Instructions addition
	constant set_on_less_than_imm :STD_LOGIC_VECTOR(5 DOWNTO 0) := "001010";
	
	-- Unconditional Jump Instructions addition
	constant jump          :   STD_LOGIC_VECTOR(5 DOWNTO 0) := "000010";
	constant jump_and_link :   STD_LOGIC_VECTOR(5 DOWNTO 0) := "000011";
	
	
	
	
	
	-- =======================================================================
	-- MIPS MCU Peripheral Address Map Constants
	-- =======================================================================
	-- Base address for all peripherals is 0x800
	-- =======================================================================

	-- GPIO Unit Addresses
	CONSTANT ADDR_LEDR : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"800";
	CONSTANT ADDR_HEX0 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"804";
	CONSTANT ADDR_HEX1 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"805";
	CONSTANT ADDR_HEX2 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"808";
	CONSTANT ADDR_HEX3 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"809";
	CONSTANT ADDR_HEX4 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"80C";
	CONSTANT ADDR_HEX5 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"80D";
	CONSTANT ADDR_SW   : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"810";

	-- Push-button Keys Address (part of GPIO or separate)
	CONSTANT ADDR_KEY  : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"814";

	-- Basic Timer Addresses
	CONSTANT ADDR_BTCTL  : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"81C";
	CONSTANT ADDR_BTCNT  : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"820";
	CONSTANT ADDR_BTCCR0 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"824";
	CONSTANT ADDR_BTCCR1 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"828";

	-- FIR Accelerator Addresses
	CONSTANT ADDR_FIRCTL    : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"82C";
	CONSTANT ADDR_FIRIN     : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"830";
	CONSTANT ADDR_FIROUT    : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"834";
	CONSTANT ADDR_COEF0_3 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"838";
	CONSTANT ADDR_COEF4_7 : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"83C";

	-- Interrupt Controller Addresses
	CONSTANT ADDR_IE   : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"840";
	CONSTANT ADDR_IFG  : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"841";
	CONSTANT ADDR_TYPE : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"842";
	
	
	
	CONSTANT ADDR_UTCL : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"818"; -- USART Control Register
	CONSTANT ADDR_RXBF : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"819"; -- USART Receive Buffer
	CONSTANT ADDR_TXBF : STD_LOGIC_VECTOR(11 DOWNTO 0) := x"81A"; -- USART Transmit Buffer
	
	
--------------------------------------------------------	
	
	
	

end const_package;


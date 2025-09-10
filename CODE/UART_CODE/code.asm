#==============================================================
#  MIPS MCU — UART + Timer demo (word-addressed DTCM, MMIO via lw/sw)
#==============================================================

# ---- Memory Mapped I/O map (from your image) ----
    .eqv PORT_LEDR,  0x800   # Byte (LSB used)
    .eqv PORT_HEX0,  0x804   # Byte
    .eqv PORT_HEX1,  0x805   # Byte
    .eqv PORT_HEX2,  0x808   # Byte
    .eqv PORT_HEX3,  0x809   # Byte
    .eqv PORT_HEX4,  0x80C   # Byte
    .eqv PORT_HEX5,  0x80D   # Byte
    .eqv PORT_SW,    0x810   # Byte
    .eqv PORT_KEY,   0x814   # nibble (KEY3..KEY1)

    .eqv UTCL,       0x818   # Byte (write via sw; LSB used)
    .eqv RXBF,       0x819   # Byte (read via lw; LSB used)
    .eqv TXBF,       0x81A   # Byte (write via sw; LSB used)

    .eqv BTCTL,      0x81C   # Byte
    .eqv BTCNT,      0x820   # Word
    .eqv BTCCR0,     0x824   # Word
    .eqv BTCCR1,     0x828   # Word

    .eqv IE,         0x840   # Byte
    .eqv IFG,        0x841   # Byte
    .eqv TYPE,       0x842   # Byte

# ---- IE masks (אם TXIE/‏RXIE בביטים אחרים—עדכן כאן) ----
    .eqv IE_BASE,    0x003B  # RX/TX/KEY enabled, BTIE off (כמו אצלך)
    .eqv IE_BT_ON,   0x003F  # אותו דבר + BTIE=1

#==============================================================
# Data
#==============================================================
.data
# Interrupt vectors (CPU: jal Mem[TYPE])
IV:
    .word main
    .word UartRX_ISR
    .word UartRX_ISR
    .word UartTX_ISR
    .word BT_ISR
    .word KEY1_ISR
    .word KEY2_ISR
    .word KEY3_ISR

# Message as WORD-PER-CHAR (LSB=char), to fit word-addressed DTCM
msg:
    .word 0x49, 0x20, 0x6C, 0x6F, 0x76, 0x65, 0x20, 0x6D,
          0x79, 0x20, 0x4E, 0x65, 0x67, 0x65, 0x76, 0x0A

#==============================================================
# Code
#==============================================================
.text
.globl main

# s0: 1 = “send message” mode
# s1: 0 = count up, 1 = count down
# t2: LED counter
# t3: TX index (0..15)
# t4: pointer to msg (word aligned)

main:
    addi $sp,$0,0x800
    addi $s0,$0,0
    addi $s1,$0,0
    addi $t2,$0,0
    addi $t3,$0,0
    la   $t4,msg

    # ---- Basic Timer ----
    addi $t0,$0,0x26
    sw   $t0,BTCTL      # hold + cfg
    sw   $0, BTCNT
    addi $t0,$0,IE_BASE
    sw   $t0,IE         # RX/TX/KEY enabled, BTIE off
    sw   $0, IFG
    addi $t0,$0,0x0E
    sw   $t0,BTCTL      # release hold, tick config

    # ---- UART (write words; LSB used) ----
    addi $t0,$0,0x09
    sw   $t0,UTCL       # SWRST=1
    addi $t0,$0,0x08
    sw   $t0,UTCL       # SWRST=0

    # ---- Global interrupts on (אם אתה כבר מרים בחומרה—עדיין בטוח) ----
    ori  $k0,$k0,0x01

Forever:
    j    Forever

#==============================================================
# ISRs
#==============================================================

KEY1_ISR:
    addi $t5,$t5,1
    sw   $t5,PORT_HEX0

    lw   $t0,IFG
    andi $t0,$t0,0xFFF7   # CLR KEY1IFG
    sw   $t0,IFG

    beq  $s0,$0,LeaveISR
    addi $t3,$0,0         # index=0
    la   $t4,msg
    lw   $t0,0($t4)       # first char in LSB
    sw   $t0,TXBF         # kick TX
    j    LeaveISR

KEY2_ISR:
    addi $t6,$t6,1
    sw   $t6,PORT_HEX1
    lw   $t0,IFG
    andi $t0,$t0,0xFFEF   # CLR KEY2IFG
    sw   $t0,IFG
    j    LeaveISR

KEY3_ISR:
    addi $t7,$t7,1
    sw   $t7,PORT_HEX2
    lw   $t0,IFG
    andi $t0,$t0,0xFFDF   # CLR KEY3IFG
    sw   $t0,IFG
    j    LeaveISR

BT_ISR:
    bne  $s1,$0,BT_down
    addi $t2,$t2,1
    j    ShowLEDs
BT_down:
    addi $t2,$t2,-1
ShowLEDs:
    sw   $t2,PORT_LEDR
    j    LeaveISR

UartRX_ISR:
    addi $s0,$0,0        # default: not sending canned msg
    lw   $t0,RXBF        # read received ASCII (LSB)

    addi $t1,$0,0x31     # '1' -> Clear LEDs  (matches your PC app)
    beq  $t0,$t1,ClearLEDs

    addi $t1,$0,0x32     # '2' -> Count Up
    beq  $t0,$t1,CountUp

    addi $t1,$0,0x33     # '3' -> Count Down
    beq  $t0,$t1,CountDown

    addi $t1,$0,0x34     # '4' -> Send Message
    beq  $t0,$t1,SendMsg

    j    LeaveISR

ClearLEDs:
    addi $t0,$0,IE_BASE  # BTIE off
    sw   $t0,IE
    sw   $0, PORT_LEDR
    j    LeaveISR

CountUp:
    addi $t2,$0,0
    addi $s1,$0,0
    addi $t0,$0,IE_BT_ON # enable BTIE
    sw   $t0,IE
    j    LeaveISR

CountDown:
    addi $t2,$0,0xFF
    addi $s1,$0,1
    addi $t0,$0,IE_BT_ON # enable BTIE
    sw   $t0,IE
    j    LeaveISR

SendMsg:
    addi $t0,$0,IE_BASE  # disable BTIE while sending
    sw   $t0,IE
    addi $s0,$0,1        # enter "send message" mode

    addi $t3,$0,0
    la   $t4,msg
    lw   $t0,0($t4)      # first char
    sw   $t0,TXBF
    j    LeaveISR

UartTX_ISR:
    addi $t3,$t3,1
    slti $t0,$t3,16      # total 16 chars
    beq  $t0,$0,EndTX

    addi $t4,$t4,4       # next word (next char)
    lw   $t1,0($t4)
    sw   $t1,TXBF
    j    LeaveISR

EndTX:
    addi $s0,$0,0        # leave "send" mode
    # אם תרצה לכבות TXIE ספציפי — עדכן לפי הביטים שלך ב-IE
    j    LeaveISR

LeaveISR:
    # אם החומרה כבר מעלה GIE אוטומטית—זה לא מזיק:
    ori  $k0,$k0,0x01
    jr   $k1

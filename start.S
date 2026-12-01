
.global _start

#.equ UART_BASE_ADDRESS, 0x10000000 # Base address of the UART peripheral in QEMUvirt
/*
    QEMUvirt specific memory addresses for CLI (Core Local Interruptor) /
     ACLINT (Advanced Core Local Interruptor) timer hardware
*/
#.equ ACLINT_BASE,    0x02000000
#.equ MTIMECMP,       0x02004000 # address where we store start time used to compare with the current time to generate interrupt
#.equ MTIME,          0x0200BFF8 # address of hardware timer where it stores the current time 
.equ MTIMECMP_OFFSET,    0x4000 # offset according to SiFive CLINT register layout where per-hart timer compare registers starting
.equ MTIME_OFFSET,       0xBFF8 # offset of shared 64-bit timer counter

# trap_interrupt: 
# 1  = Supervisor software interrupt
# 3  = Machine software interrupt
# 5  = Supervisor timer interrupt
# 7  = Machine timer interrupt
# 9  = Supervisor external interrupt
# 11 = Machine external interrupt
.equ TRAP_INT_SOFTWARE,         3
.equ TRAP_INT_MACHINE_TIMER,    7
.equ TRAP_INT_MACHINE_EXTERNAL, 11

# List of invalid exceptions
.equ TRAP_EXCEPTION_ILLEGAL_INSTRUCTION, 2
.equ TRAP_EXCEPTION_BREAKPOINT,          3
.equ TRAP_EXCEPTION_S_ECALL,             9
.equ TRAP_EXCEPTION_M_ECALL,            11
# List of invalid Device Tree Blob
.equ DTB_OK,                0
.equ DTB_ERR_MAGIC,         1
.equ DTB_ERR_TOTALSIZE,     2
.equ DTB_ERR_VERSION,       3
.equ DTB_ERR_STRUCT,        4
.equ DTB_ERR_STRINGS,       5
.equ DTB_ERR_RSVMAP,        6
# List of FDT Tokens
.equ FDT_BEGIN_NODE,        1
.equ FDT_END_NODE,          2
.equ FDT_PROP,              3
.equ FDT_NOP,               4
.equ FDT_END,               9
# List of Node type
.equ NODE_UNKNOWN,          0
.equ NODE_MEMORY,           1
.equ NODE_CPUS,             2
.equ NODE_CPU,              3
.equ NODE_SOC,              4
.equ NODE_UART,             5
.equ NODE_TIMER,             6
# Property flags
.equ NODE_PROP_DEVICE_TYPE,     (1 << 0)
.equ NODE_PROP_REG,             (1 << 1)
.equ NODE_PROP_COMPATIBLE,      (1 << 2)
.equ NODE_PROP_TIMEBASE_FREQ,   (1 << 3)
.equ NODE_PROP_ADDRESS_CELLS,   (1 << 4)
.equ NODE_PROP_SIZE_CELLS,      (1 << 5)
.equ NODE_PROP_CPU,             (1 << 6)
# FDT stack for ndested nodes (depth <= 16)
# save for each begin node
# s4 = node type (e.g. memory. cpu, soc)
# s9 = node property (e.g. device type, reg)
# s8 = register name (e.g. reg) 
# s1 = register value lenght (e.g. 7 bytes)   
# s5 = address cells
# s6 = size cells
/* example
Offset   Value   Meaning
+0       0       node type
+8       0x30    ADDRESS_CELLS | SIZE_CELLS
+16      0       reg pointer
+24      0       reg length
+32      2       #address-cells
+40      2       #size-cells
 */
.equ FDT_MAX_DEPTH,         16
.equ FDT_NODE_STACK_SIZE,   48          # 6 values x 8 bytes => 48
.equ PLATFORM_MAX_HARTS,    256         # Assume a max 256 hart hardware 
.equ HART_STACK_SIZE,       4096        # Set a fixed ammount of stack for each hart 
.equ TRAP_FRAME_SIZE,       256         # save entire context w/o ra and sp

# IPC Mailbox - Inter-Processor Command Mailbox 
# Send data between tasks in a shared memory  
# https://docs.riscv.org/reference/sbi/v3.0/ext-hsm.html - Hart State Management
# SBI Supervisor Binary Interface - Hart State Management states
.equ HART_STATE_STARTED,          0
.equ HART_STATE_STOPPED,          1
.equ HART_STATE_START_PENDING,    2
.equ HART_STATE_STOP_PENDING,     3
.equ HART_STATE_SUSPENDED,        4
.equ HART_STATE_SUSPEND_PENDING,  5
.equ HART_STATE_RESUME_PENDING,   6

# ----------------------------------------------------------------
# SBI Base Extension - EID
.equ SBI_BASE_EXTENSION_EID,       0x10
# SBI Function ID - FID
.equ SBI_BASE_GET_SPEC_VERSION,  0
.equ SBI_BASE_GET_IMPL_ID,       1
.equ SBI_BASE_GET_IMPL_VERSION,  2
.equ SBI_BASE_PROBE_EXTENSION,   3
.equ SBI_BASE_GET_MVENDORID,     4
.equ SBI_BASE_GET_MARCHID,       5
.equ SBI_BASE_GET_MIMPID,        6

# standard SBI Errors
# https://docs.riscv.org/reference/sbi/v3.0/binary-encoding.html
.equ SBI_SUCCESS,                0
.equ SBI_ERR_FAILED,            -1
.equ SBI_ERR_NOT_SUPPORTED,     -2
.equ SBI_ERR_INVALID_PARAM,     -3
.equ SBI_ERR_DENIED,            -4
.equ SBI_ERR_INVALID_ADDRESS,   -5
.equ SBI_ERR_ALREADY_AVAILABLE, -6
.equ SBI_ERR_ALREADY_STARTED,   -7
.equ SBI_ERR_ALREADY_STOPPED,   -8
.equ SBI_ERR_NO_SHMEM,          -9
.equ SBI_ERR_INVALID_STATE,    -10
.equ SBI_ERR_BAD_RANGE,        -11
.equ SBI_ERR_TIMEOUT,          -12
.equ SBI_ERR_IO,               -13
.equ SBI_ERR_DENIED_LOCKED,    -14
# ----------------------------------------------------------------
.equ SBI_SPEC_VERSION_MAJOR, 2
.equ SBI_SPEC_VERSION_MINOR, 0
# encoded_version = (major << 24) | minor
.equ SBI_SPEC_VERSION, ((SBI_SPEC_VERSION_MAJOR << 24) | SBI_SPEC_VERSION_MINOR)
# 
.equ IRONHART_SBI_SPEC_ID, 0xFF # temp
.equ IRONHART_SBI_IMPL_VERSION, 0x01 # temp
# MACRO segment
    .macro PUSH reg
        addi sp, sp, -16
        sd \reg, 8(sp)
    .endm
    .macro POP reg
        ld \reg, 8(sp)
        addi sp, sp, 16
    .endm

    .macro PUSH2 reg1, reg2
        addi sp, sp, -16
        sd \reg1, 8(sp)
        sd \reg2, 0(sp)
    .endm
    .macro POP2 reg1, reg2
        ld \reg1, 8(sp)
        ld \reg2, 0(sp)
        addi sp, sp, 16
    .endm
    .macro PUSH4 reg1, reg2, reg3, reg4
        addi sp, sp, -32
        sd \reg1, 24(sp)
        sd \reg2, 16(sp)
        sd \reg3, 8(sp)
        sd \reg4, 0(sp)
    .endm
    .macro POP4 reg1, reg2, reg3, reg4
        ld \reg1, 24(sp)
        ld \reg2, 16(sp)
        ld \reg3, 8(sp)
        ld \reg4, 0(sp)
        addi sp, sp, 32
    .endm
    .macro SAVE_TRAP_CONTEXT
        sd ra,   0(sp)
        sd gp,   8(sp)
        sd tp,  16(sp)

        sd t0,  24(sp)
        sd t1,  32(sp)
        sd t2,  40(sp)
        sd t3,  48(sp)
        sd t4,  56(sp)
        sd t5,  64(sp)
        sd t6,  72(sp)

        sd s0,  80(sp)
        sd s1,  88(sp)
        sd s2,  96(sp)
        sd s3, 104(sp)
        sd s4, 112(sp)
        sd s5, 120(sp)
        sd s6, 128(sp)
        sd s7, 136(sp)
        sd s8, 144(sp)
        sd s9, 152(sp)
        sd s10,160(sp)
        sd s11,168(sp)

        sd a0, 176(sp)
        sd a1, 184(sp)
        sd a2, 192(sp)
        sd a3, 200(sp)
        sd a4, 208(sp)
        sd a5, 216(sp)
        sd a6, 224(sp)
        sd a7, 232(sp)

        # 240(sp) optionally stores interrupted S-mode SP
        # 248(sp) reserved
    .endm
    .macro RESTORE_TRAP_CONTEXT
        ld ra,   0(sp)
        ld gp,   8(sp)
        ld tp,  16(sp)

        ld t0,  24(sp)
        ld t1,  32(sp)
        ld t2,  40(sp)
        ld t3,  48(sp)
        ld t4,  56(sp)
        ld t5,  64(sp)
        ld t6,  72(sp)

        ld s0,  80(sp)
        ld s1,  88(sp)
        ld s2,  96(sp)
        ld s3, 104(sp)
        ld s4, 112(sp)
        ld s5, 120(sp)
        ld s6, 128(sp)
        ld s7, 136(sp)
        ld s8, 144(sp)
        ld s9, 152(sp)
        ld s10,160(sp)
        ld s11,168(sp)

        ld a0, 176(sp)
        ld a1, 184(sp)
        ld a2, 192(sp)
        ld a3, 200(sp)
        ld a4, 208(sp)
        ld a5, 216(sp)
        ld a6, 224(sp)
        ld a7, 232(sp)
    .endm

# 8-byte firmware variable named platform_dtb_ptr, stored in .bss.
# is 8 bytes aligned because it represents a 64bit address
.bss
.balign 8
dtb_node_stack:
    .space FDT_NODE_STACK_SIZE*FDT_MAX_DEPTH    # 6 values x 8 bytes => 48
dtb_context:
    dtb_context_base:
        .space 8
    dtb_context_struct_base:
        .space 8
    dtb_context_struct_size:
        .space 8
    dtb_context_strings_base:
        .space 8
    dtb_context_strings_size:
        .space 8
    dtb_context_boot_hart:
        .space 8

platform_info:
    platform_dtb_ptr:
        .space 8

    platform_ram_base:
        .space 8

    platform_ram_size:
        .space 8

    platform_uart_base:
        .space 8
    platform_clint_base:
        .space 8
    platform_mtime:
        .space 8

    platform_mtimecmp:
        .space 8
    platform_timebase_frequency:
        .space 8
    platform_hart_count:
        .space 8
    platform_hart_ids:
        .space 8*PLATFORM_MAX_HARTS
platform_ready:                 # platform structure is available 
    .space 8
platform_hart_ready:            # this specific hart can receive firmware commands/IPIs
    .space 8 * PLATFORM_MAX_HARTS
platform_hart_state:            # Implements standard SBI (Supervisor Binary Interface) for HSM (Hart State Management) 
    .space 8 * PLATFORM_MAX_HARTS
platform_hart_start_addr:       # starting point of execution PC for each hart
    .space 8 * PLATFORM_MAX_HARTS
platform_hart_start_opaque:    # Opaque Data shared between tasks 
    .space 8 * PLATFORM_MAX_HARTS
.balign 16
s_mode_test_stack:
    .space 4096
s_mode_test_stack_top:

.section .rodata
    str_memory:
        .asciz "memory"
    str_device_type:
        .asciz "device_type"
    str_reg:
        .asciz "reg"
    str_compatible:
        .asciz "compatible"
    str_ns16550a:
        .asciz "ns16550a"
    str_timer_clint:
        .asciz "riscv,clint0"
    str_timer_clint_sifive:
        .asciz "sifive,clint0"
    str_cpus:
        .asciz "cpus"
    str_timebase_frequency:
        .asciz "timebase-frequency"
    str_address_cells:
        .asciz "#address-cells"
    str_size_cells:
        .asciz "#size-cells"
    str_cpu:
        .asciz "cpu"
.text
_start:
    mv s2, a1 # QEMU keeps DTB address in reg a1 TODO check if needed

    # Must determine which Machine Hart ID win hart lottery 
    csrr t0, mhartid
    bnez t0, multi_hart_init # Jump to init multi hart, decision is hart0 inits the stack

    # init the themporary boot stack pointer
    la sp, _stack_top

    # init RAM with zero
    jal ra, init_ram

    # Now RAM is init, move the DTB to variable
    la t0, platform_dtb_ptr # t0 = &platform_dtb_ptr | t0 = address OF the variable
    sd s2, 0(t0)   # t0 (&platform_dtb_ptr) = s2 => after store platform_dtb_ptr has the address of s2 (or a1 original)

    # Configure M-mode trap_handler
    la t0, trap_handler
    csrw mtvec, t0 # 0x305 mtvec MRW Machine Trap-Handler Base Address

    # DTB - The Devicetree Blob
    # - Search and validate DTB
    # - At this stage interrupts are disabled
    # - Exceptions are enabled (can trigger illegal instruction, load access fault, misaligned load, etc.) 
    jal ra, dtb_validate
    # DTB header validation complete, output is stored in a0 as a standard approach
    li   t0, DTB_OK
    bgtu a0, t0, uart_dtb_failure # if a0 > DTB_OK then send a message to a screen or other device
    # Start context init; dtb_context_init assumes tb_validate already returned DTB_OK
    jal ra, dtb_context_init
    # Parse Flat Devicetree
    jal ra, dtb_context_parser

    # HSM init all discovered harts with HART_STATE_STOPPED
    jal ra, platform_hart_states_init
    bnez a0, stop                       # SBI init failed

    # DTB parsing finished.
    # platform_hart_ids[] and platform_hart_count are now valid.
    csrr a0, mhartid
    jal ra, platform_hart_index
    li t0, -1
    beq a0, t0, stop                    # boot hart was not discovered
    mv s0, a0                           # save boot hart index
    jal ra, platform_hart_stack
    li t0, -1
    beq a0, t0, stop                    # stack mapping failed
    # Assign the stack pointer to the boot hart
    mv sp, a0
    # set boot hart to HART_STATE_STARTED 
    la t0, platform_hart_state
    li t1, HART_STATE_STARTED
    slli t3, s0, 3                  # offset t3 = index * 8
    add t5, t0, t3                  # platform_hart_state[boot hart index] = HART_STATE_STARTED
    sd t1, 0(t5)

    # Test Machine Timer Interrupts
    # config next timer interrupt
    la a0, platform_timebase_frequency
    ld a0, 0(a0)
    jal ra, timer_set_next_interrupt # ra overwritten by new call

    # Enable Machine Timer Interrupts
    li t0, 0x80 # bit 7 in 32bit register is the MIE (Machine Interrupt Enable) bit
    csrs mie, t0 # CSR (Control and Status Register) Read and Set command
    # Enable global interrupts in M-mode
    li t0, 0x8 # bit 3 is mstatus.MIE 
    csrs mstatus, t0 # Set mstatus.MIE = 1 to enable global interrupts 

    # Set Firmware READY flag 
    # Order preceding shared-memory accesses before platform_ready = 1.
    fence rw, rw                # Synchronization between cores in multi‑core systems
    
    li t0, 1
    la t1, platform_ready
    sd t0, 0(t1)

    # Set inter-processor-interrupt platform_hart_ready flag
    # Address = platform_hart_ready + index * 8
    la t0, platform_hart_ready
    # calculate offset based on index s0
    slli t1, s0, 3  # offset t1 = index s0 * 8 bytes
    add t0, t0, t1  # platform_hart_ready[index] = base + offset

    # Make stack, mtvec and CSR initialization visible first
    fence rw, w

    # Write READY = 1
    li t1, 1
    sd t1, 0(t0)

    /*
    # calculate MSIP (Machine-Level Software Interrupt Addresses) 
    li a0, 0
    jal ra, clint_msip_address
    li a0, 1
    jal ra, clint_msip_address
    li a0, 2
    jal ra, clint_msip_address
    li a0, 3
    jal ra, clint_msip_address
    li a0, 4
    jal ra, clint_msip_address
    */

    # Test Machine Software Interrupt - Inter-Processor Interrupt
    # Before sending inter-processor-interrupt check if that hartID is ready
    li   a0, 7
    jal  ra, hart_wait_ready

    bnez a0, stop

    li a0, 7
    jal ra, hart_send_ipi 

    # test platform_hart_state_get
    li  a0, 0
    jal ra, platform_hart_state_get
    li  a0, 7
    jal ra, platform_hart_state_get
    li  a0, 8
    jal ra, platform_hart_state_get

    # Test hart 7 start at address s_mode_test_entry therefore changing from M-Mode to S-Mode
    li a0, 7
    la a1, s_mode_test_entry
    li a2, 0xAABBCCDD
    # we want to comeback here after triggering M-mode trap. Here is considered S-Mode so save the firmware stack pointer
    jal ra, platform_hart_start

    # Start firmware    
    # Send data via a0 register using a function
    la a0, _msg # Load the starting address of the string into a0
    jal ra, uart_putstring # Jump/Call the function and return the address to ra register

    #j stop #comment disabled to test the exception

    # Test Exception Handling
    ebreak # breakpoint

    j stop

stop:
    j stop

multi_hart_init:
    
    _loop_until_ready:
        la t1, platform_ready
        ld t0, 0(t1)
        beqz t0, _loop_until_ready
        # Acquire platform state published before platform_ready = 1.
        fence r, rw

        # platform discovery finalized
        csrr a0, mhartid
        jal ra, platform_hart_index
        li t0, -1
        beq a0, t0, _init_stack_fault     

        # save mhartid to use it as index in platform_hart_ready
        mv s0, a0

        jal ra, platform_hart_stack
        li t0, -1
        beq a0, t0, _init_stack_fault                    # stack mapping failed
        # Assign the stack pointer to the hart
        mv sp, a0

        # Configure M-mode trap_handler
        la t0, trap_handler
        csrw mtvec, t0 # 0x305 mtvec MRW Machine Trap-Handler Base Address

        # Enable Machine level Software Interrupts -> bit 3
        li   t0, (1 << 3)        # MSIE = bit 3
        csrs mie, t0             # set bit, preserve existing bits

        # Enable global interrupts in M-mode for this specific hart ID
        li t0, 0x8 # bit 3 is mstatus.MIE 
        csrs mstatus, t0 # Set mstatus.MIE = 1 to enable global interrupts 

        # ----------------------------------------------------------------
        # When a hart reaches this point it can signal its readiness
        # Address = platform_hart_ready + index * 8
        la t0, platform_hart_ready
        # calculate offset based on index s0
        slli t1, s0, 3  # offset t1 = index s0 * 8 bytes
        add t0, t0, t1  # platform_hart_ready[index] = base + offset

        # Make stack, mtvec and CSR initialization visible first
        fence rw, w # make sure hart 2 has succesfully init status registers and enabled the interrupts and when this is observed by hart 0 it moves further

        # Write READY = 1
        li t1, 1
        sd t1, 0(t0) 
        # ----------------------------------------------------------------

    _loop_park:
        wfi # Wait for Interrupt
        j _loop_park

    _init_stack_fault:
        wfi
        j _init_stack_fault

clint_msip_address:
    # Input:
    #   a0 = hart ID
    #
    # Output:
    #   a0 = address of MSIP register
    #   a0 = -1 in cause of fault
    # Current riscv,clint0 driver:
    #   CLINT slot follows discovered hart ordering
    PUSH ra

    # MSIP address = platform_clint_base + hart_id * 4
    jal ra, platform_hart_index     # hart ID
    li t1, -1
    beq a0, t1, 1f                 # unknown hart

    slli a0, a0, 2  
    
    la t0, platform_clint_base
    ld t0, 0(t0)

    add a0, t0, a0
    
    POP ra
    ret

    1:
        li a0, -1
        POP ra
        ret


platform_hart_stack:
    # Input:
    #   a0 = hart index
    #
    # Output:
    #   a0 = initial SP for that hart

    # a0 = hart_stacks_lower + (hart ID index + 1) *  HART_STACK_SIZE

    # invalid if index >= discovered count
    la   t0, platform_hart_count
    ld   t0, 0(t0)

    bgeu a0, t0, 1f 

    addi a0, a0, 1
    li t0, HART_STACK_SIZE  
    mul a0, a0, t0
    la t0, hart_stacks_lower
    add a0, a0, t0

    # check for overflow
    la t0, hart_stacks_top
    bgtu a0, t0, 1f
    la t0, hart_stacks_lower
    bltu a0, t0, 1f
    
    j 2f

    1:
    # . error 
    li a0, -1
    ret

    2:
    # success
    ret

platform_hart_index:
    # Input:
    #   a0 = hart ID
    #
    # Output:
    #   a0 = hart index
    #
    # If not found:
    #   a0 = -1
    # Goal: search in platform_hart_ids for hart ID and if found return the index
    la t0, platform_hart_ids
    # now t0 = start of array
    # get platform_hart_count
    la t1, platform_hart_count
    ld t1, 0(t1)
    # now t1 = number of hart IDs
    # init counter 
    li t2, 0
    # init byte address offset
    li t4, 0
    # address of current hard ID with offset
    mv t5, t0

    # No CPU nodes were discovered
    beqz t1, 2f

    _loop:
        # compare if a0 = current hart ID
        ld t3, 0(t5)
        beq a0, t3, 1f

        # increase counter and try again
        addi t2, t2, 1
        # before try again check if maximum is not exceeded
        bgeu t2, t1, 2f # index >= count -> not found
        
        # next hart ID = base address + 8-byte offset * t2
        
        slli t4, t2, 3  # t4 = t2 * 8 (2^3)
        add t5, t0, t4

        j _loop

        1:
            # hard ID found 
            mv a0, t2
            j 3f
        2:
            li a0, -1
            j 3f
        3:
        ret

init_ram:
    # t0 - current address
    # t1 - end address
    la t0, _bss_start
    la t1, _bss_end

    _bss_loop:
        bgeu t0, t1, init_ram_end
        # Store 8 bytes of zero
        sd zero, 0(t0)
        addi t0,t0,8 # increment to the next address. because on our RV64 machine we can conveniently clear 64 bits at a time.
        j _bss_loop
    init_ram_end:
        ret

uart_putstring:
    # Implementation for writting a string via UART
    # a0: pointer to the string
    # t0: temporary register to hold the character
    # t1: loop index
    PUSH ra # Save the return address onto the stack
    sd s0, 0(sp) # Save the s0 register onto the stack
    mv s0, a0 # Use s0 as pointer and preserve a0 as original value

_loop_string:
    lb a0, 0(s0) # Load the first byte of the string into a0 to keep the caracter 
    beqz a0, uart_putstring_end # if the byte is zero it means end of string    
    jal ra, uart_putchar # Call the function to send the character
    addi s0, s0, 1 # Move to the next character in the string
    
    j _loop_string # Loop through all string 

uart_putstring_end:
    # end of the string return from function
    ld s0, 0(sp) # Restore the s0 register from the stack
    POP ra # Restore the return address from the stack
    ret

uart_putchar:
    la t0, platform_uart_base
    ld t0, 0(t0)

    sb a0, 0(t0)
    ret # jalr x0, 0(ra)
    

uart_dtb_failure:
    # Input of DTB status in a0
    # no output 
    # Preserve stack pointer and a0 = DTB Status
    PUSH2 ra, a0

    la a0, _msg_dtb_fault  # Load address pointer to _msg_dtb_fault
    jal ra, uart_putstring # Jump/Call the function and return the address to ra register

    POP2 ra, a0
    ret # jalr x0, 0(ra)

_msg_dtb_fault:
    .asciz "Device Tree Blob initialization failed. Unable to located valid DTB. "
_msg:
    .asciz "Hello World after UART RAM base address self-discovery!\n"

.balign 4 # Fix for compressed instructions shifting mtvec and not triggering any int
          # Its aligned by 4 bytes because its the minimum instruction size and to be div with 4 
trap_handler:

    #On RV64, each register is 8 bytes:
    addi sp, sp, -TRAP_FRAME_SIZE
    SAVE_TRAP_CONTEXT
    
    csrr t0, mcause # Read the cause of the trap into t0
    csrr t1, mepc   # Read the program counter, it provides the address of the fault instruction
    csrr t2, mtval  # Read the trap value, may provide additional fault information

    # Distinguish exceptions from interrupts using mcause
    # bit 63 -> 1 for interrupts, 0 for exceptions
    # bit 62:5 -> always 0
    # bit 4:0 -> cause 
    # bit 63                                      bits 62..0
    #   ↓                                             ↓
    #  ---+---------------------------------------------+
    #  |  I  |                 cause code               |
    # +---+---------------------------------------------+
    bltz t0, trap_interrupt # 1 bit is negative meaning an interrupt occurd

trap_exception: # in case the jump did no occur we are in exception mode  
    /* 
    Register mcause bits[4:0] root-cause of the exception
    2: Illegal instruction
    3: Breakpoint
    11: MCALL
    */
    # bit 63 is 0 because its exception

    # Test for illegal instruction exception
    li t3, TRAP_EXCEPTION_ILLEGAL_INSTRUCTION
    beq t0, t3, trap_exception_illegal_instruction

    # Test for breakpoint exception
    li t3, TRAP_EXCEPTION_BREAKPOINT
    beq t0, t3, trap_exception_breakpoint

    # Test for ecall exception
    li t3, TRAP_EXCEPTION_S_ECALL
    beq t0, t3, trap_exception_s_ecall

    # Test for mcall exception
    li t3, TRAP_EXCEPTION_M_ECALL
    beq t0, t3, trap_exception_m_ecall

    j trap_exception_unknown

trap_instruction_32bit:
    addi t1, t1, 4
    csrw mepc, t1 # Control and Status Register Write pc+4 bytes (ebreak uncompressed)

    j trap_restore


trap_exception_illegal_instruction:
    j trap_exception_illegal_instruction

trap_exception_breakpoint:
    # Instruction lenght detection compressed or normal 64bit instruction
    # Read first 16 bits of instruction located at mepc.
    #
    # Instruction encoding bits [1:0]:
    #   00 -> 16-bit compressed
    #   01 -> 16-bit compressed
    #   10 -> 16-bit compressed
    #   11 -> longer than 16 bits
    lhu t3, 0(t1) # load half word from mepc which is same as t1 register now into t3 for comparison
    andi t4, t3, 0x3 # mask reg & 11 => 11 if instruction is not compressed
    xori t4, t4, 0x3 # xor reg & 11 => 00 if instruction is not compressed
    beqz t4, trap_instruction_32bit
    # if jump did not occur then the instruction is compressed
    addi t1, t1, 2
    csrw mepc, t1 # Control and Status Register Write pc+2 bytes (ebreak compressed)

    j trap_restore

trap_exception_m_ecall:
    j trap_exception_m_ecall

trap_exception_s_ecall:
    # skip 4 bytes which represent the length of the ecall command and restore mepc return PC after the ecall
    csrr t0, mepc           
    addi t0, t0, 4
    csrw mepc, t0
    
    # check SBI data
    j sbi_dispatch

    # restore from S-Mode trap
    #j trap_restore_from_smode

trap_exception_unknown:
    j trap_exception_unknown

trap_interrupt: 
    # 1  = Supervisor software interrupt
    # 3  = Machine software interrupt
    # 5  = Supervisor timer interrupt
    # 7  = Machine timer interrupt
    # 9  = Supervisor external interrupt
    # 11 = Machine external interrupt

    # t3 register contains root-cause
    slli t3, t0, 1 # Shift Left Immediate to remove bit 63 and isolate the root cause
    srli t3, t3, 1 # Shift Right Immediate to comeback to 64bit system and place the lower bits in the right position
    
    # Test Machine software interrupt
    li t4, TRAP_INT_SOFTWARE  # beq requires register-to-register comparison
    beq t3, t4, trap_interrupt_software # if root-cause is 3 then its a software interrupt

    # Test Machine Timer Interrupt
    li t4, TRAP_INT_MACHINE_TIMER  # beq requires register-to-register comparison
    beq t3, t4, trap_interrupt_timer # if root-cause is 7 then its a timer interrupt

    # Interrupt occured but source is unknown
    j trap_interrupt_unknown

trap_interrupt_unknown:
    j trap_interrupt_unknown    

trap_interrupt_software:
    # 
    csrr a0, mhartid
    jal  ra, clint_msip_address
    # a0 = ddress of this hart's MSIP
    li   t0, -1
    beq  a0, t0, trap_interrupt_unknown
    # clear this hart's MSIP or it will enter a loop of interrupts
    sw zero, 0(a0)

    # read hart state
    csrr a0, mhartid
    jal ra, platform_hart_state_get
    li t0, -1
    beq a0, t0, trap_interrupt_unknown
    # state = START_PENDING
    li t0, HART_STATE_START_PENDING
    # YES => read context (start address, opaque address)
    beq t0, a0, hart_start_enter_smode
    # NO => resume normal
    
    j trap_restore

hart_wait_ready:
    # Input:
    #   a0 = target hart ID
    #
    # Output:
    #   a0 = 0  ready
    #   a0 = -1 unknown hart

    PUSH ra

    jal  ra, platform_hart_index

    li   t0, -1
    beq  a0, t0, 2f

    la   t0, platform_hart_ready
    slli t1, a0, 3
    add  t0, t0, t1

    1:
        ld   t1, 0(t0)
        beqz t1, 1b

        # Acquire the writes made before the secondary published READY
        fence r, rw

        li   a0, 0
        POP  ra
        ret

    2:
        li   a0, -1
        POP  ra
        ret

hart_send_ipi:
    # Input:
    #   a0 = target hart ID
    #
    # Output:
    #   a0 = 0  success
    #   a0 = -1 invalid/unsupported hart
    PUSH ra
    jal  ra, clint_msip_address
    # a0 = ddress of target hart's MSIP
    li t0, -1
    beq a0, t0, 1f
    # Write at the target MSIP value 1 to generate an interrupt on that hart
    li t0, 1
    sw t0, 0(a0) # sw - 32bit , sd - 64bit

    li a0, 0
    j 2f
    
    1:
        li a0, -1
    2:
    POP ra
    ret

trap_interrupt_timer:
    # config next timer interrupt
    la a0, platform_timebase_frequency
    ld a0, 0(a0)
    jal ra, timer_set_next_interrupt # ra overwritten by new call
    j trap_restore

timer_set_next_interrupt:
    /* Interrupt M-Mode Timer config */
    # Input a0 = delay in timer ticks
    mv t3, a0                       # save request delay 
    #li t0, MTIME
    la t0, platform_mtime           # go to address
    ld t0, 0(t0)                    # load value from that address

    ld t4, 0(t0)                    # Read current MTIME

    #li t2, 100000 # addi only has 12-bit, pseudo li used to hold upper bits, however a 3rd register is needed
    #la t1, platform_timebase_frequency
    #ld t2, 0(t1)    # according to timebase_frequency this is 10,000,000 ticks = 1s; timebase-frequency = 10,000,000 ticks/second
    add t4, t4, t3

    #li t0, MTIMECMP
    la t0, platform_mtimecmp        # t0 = &platform_mtimecmp
    ld t0, 0(t0)                    # t0 = 0x02004000 
    sd t4, 0(t0)                    # MTIMECMP = current MTIME + requested delay in ticks
    ret

trap_interrupt_stop:
    # do nothing for now
    j trap_interrupt_stop

trap_restore:
    # recover the registers
    #On RV64, each register is 8 bytes:
    RESTORE_TRAP_CONTEXT
    addi sp, sp, TRAP_FRAME_SIZE

    mret # Return from trap

trap_stop:
    # stop the program
    j trap_stop

dtb_fault:
    # If program reached here the DTB validation was not succesful
    # Input a1 holds the status
    # Output a0 to keep best practice standard recommendation
    mv a0, a1
    j dtb_restore_stack

dtb_validate:
    /* 
    Input none, platform_dtb_ptr can be accessed globaly
    Output a0

        a0 = 0   success

        a0 = 1   invalid magic
        a0 = 2   invalid total size
        a0 = 3   unsupported version
        a0 = 4   invalid structure block
        a0 = 5   invalid strings block
        a0 = 6   invalid reservation-map offset
    */
    # Save stack frame
    # s0 = DTB base
    # s1 = totalsize
    # s2 = temporary persistent offset
    PUSH4 ra, s0, s1, s2

    # Validate magic param -> 0xDOODFEED
    la t0, platform_dtb_ptr     # t0 = Address stored in platform_dtb_ptr 
    ld s0, 0(t0)                # s0 = DTB Base Address 
    ld a2, 0(s0)                # a2 = DTB Magic number value
  
    jal ra, dtb_read_u32_big_endian
    li t5, 0xD00DFEED
    li a1, DTB_ERR_MAGIC    # we assume magic is invalid
    bne a0, t5, dtb_fault   # Magic number failed
    li a1, DTB_OK           # magic number is valid
    
    # Get totalsize param
    lwu a2, 4(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian 
    # totalsize >= 40bytes -> rather weak check, more to be checked TODO
    li a1, DTB_ERR_TOTALSIZE    # Assume totalsize invalid
    li t5, 40                   # 
    bltu a0, t5, dtb_fault       # Jump if invalid
    li a1, DTB_OK               # totalsize if valid
    mv s1, a0                   # save totalsize for later comparison 

    # Get version param
    lwu a2, 20(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    li a1, DTB_ERR_VERSION  # Assume version is wrong
    li t5, 17               # DTB version 17 is valid only with this structure
    bltu a0, t5, dtb_fault  # Jump if invalid
    li a1, DTB_OK           # version is valid

    # Get off_dt_struct param
    lwu a2, 8(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    # off_dt_struct < totalsize 
    li a1, DTB_ERR_STRUCT   # Assume structure block is invalid
    bgeu a0, s1, dtb_fault  # Jump if invalid
    li a1, DTB_OK           # valid    
    mv s2, a0               # off_dt_struct for later use

    # Get size_dt_struct param
    lwu a2, 36(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian   
    # off_dt_struct + size_dt_struct <= totalsize
    # s2            + a0             <= s1
    li a1, DTB_ERR_STRUCT   # Assume structure block is invalid
    li t5, 0                # init t5 temp
    add t5, s2, a0          # keep SUM in a temp not to overwrite s2 register (offset)
    # check for OVERFLOW -> adding 2 numbers always should result a higher number
    bltu t5, s2, dtb_fault # total size < offset, overflow
    bgtu t5, s1, dtb_fault  # Jump if invalid
    li a1, DTB_OK           # valid

    # Get off_dt_strings param
    lwu a2, 12(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    # off_dt_strings < totalsize 
    li a1, DTB_ERR_STRINGS  # Assume strings block is invalid
    bgeu a0, s1, dtb_fault  # Jump if invalid
    li a1, DTB_OK           # valid    
    mv s2, a0               # off_dt_strings for later use

    # Get size_dt_strings param
    lwu a2, 32(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    # off_dt_strings + size_dt_strings <= totalsize
    # s2            + a0             <= s1
    li a1, DTB_ERR_STRINGS  # Assume strings block is invalid
    li t5, 0                # init t5 temp
    add t5, s2, a0          # keep SUM in a temp not to overwrite s2 register (offset)
    # check for OVERFLOW -> adding 2 numbers always should result a higher number
    bltu t5, s2, dtb_fault # total size < offset, overflow 
    # in case no overflow, check for validation
    bgtu t5, s1, dtb_fault   # Jump if invalid
    li a1, DTB_OK           # valid

    # Get off_mem_rsvmap param
    lwu a2, 16(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    # off_mem_rsvmap < totalsize
    li a1, DTB_ERR_RSVMAP   # Assume reserve memory block is invalid
    bgeu a0, s1, dtb_fault  # Jump if invalid
    li a1, DTB_OK           # valid    

    # Get last_comp_version param
    lwu a2, 24(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    li a1, DTB_ERR_VERSION  # Assume version is wrong
    li t5, 17-1             # version target 17-1 = 16 supported according to standard
    bltu a0, t5, dtb_fault  # jump is invalid
    li a1, DTB_OK            # valid

    # Get boot_cpuid_phys param -> moved to dtb_context_init
    /*
    lwu a2, 28(s0) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    la t0, dtb_context_boot_hart
    sd a0, 0(t0)
    */
    li a1, DTB_OK # not to be overwritten by boot_cpuid_phys jump
    mv a0, a1
    j dtb_restore_stack

dtb_restore_stack:
    POP4 ra, s0, s1, s2
    ret

dtb_read_u32_big_endian:
    # Input a2
    # Output a0
    li t3, 0
    li t0, 2
    1: #
        #or t3, t3, t1
        li t1, 0
        andi t1, a2, 0xFF
        srli a2,a2, 8
        andi t2, a2, 0xFF
        #slli a2, a2, 8    
        slli t1, t1, 8 
        or t1, t1, t2
        or t3, t3, t1
        addi t0, t0, -1
        beqz t0, 1f # Branch if not 0    
        slli t3, t3, 16
        srli a2,a2, 8 
        bnez t0, 1b # Branch if not 01:    
        
    1:
        mv a0, t3
        ret

dtb_read_u64_big_endian_cells:
    # Input     a0 = address of first cell
    # Output    a0 = result

    # assumption the FTB has 2 cells
    PUSH4 ra, s0, s1, s2
    mv s0, a0                                # save input in s0
    lwu a2, 0(a0)                            # upper 32 bits
    jal ra, dtb_read_u32_big_endian
    mv s1, a0

    lwu a2, 4(s0)                            # lower 32 bits
    jal ra, dtb_read_u32_big_endian
    slli s1, s1, 32
    or a0, a0, s1 
    # final output in a0
    POP4 ra, s0, s1, s2
    ret


dtb_context_init:
    # Input none
    # Output a0
    # uses platform_dtb_ptr (contains the original DTB address)
    # uses dtb_read_u32_big_endian function

    # Save stack frame
    # ra = return address
    PUSH ra

    # save DTB base address from platform_dtb_ptr in in dtb_context_base
    la t0, platform_dtb_ptr             #  t0 = addres of platform_dtb_ptr
    ld t1, 0(t0)                        #  t1 = platform_dtb_ptr

    la t0, dtb_context_base     #  t0 = addres dtb_context_base
    sd t1, 0(t0)                #  dtb_context_base = platform_dtb_ptr

    # save  dtb_context_struct_base 
    # dtb_context_struct_base =  dtb_context_base + off_dt_struct
    # Get off_dt_struct param
    lwu a2, 8(t1) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    la t1,  dtb_context_base    # get the address of dtb_context_base
    ld t2, 0(t1)                # load the actual value stored at dtb_context_base 
    add a0, a0, t2
    la t0, dtb_context_struct_base
    sd a0, 0(t0) 
    
    # save dtb_context_struct_size
    # dtb_context_struct_size = size_dt_struct
    # Get size_dt_struct param
    la t1,  dtb_context_base    # get the address of dtb_context_base
    ld t2, 0(t1)                # load the actual value stored at dtb_context_base 
    lwu a2, 36(t2) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian   
    la t1,  dtb_context_struct_size     # get the address of dtb_context_struct_size
    sd a0, 0(t1)                        # save the actual value at dtb_context_struct_size 

    # save dtb_context_strings_base
    # dtb_context_strings_base = dtb_context_base + off_dt_strings
    # Get off_dt_strings param
    la t1, dtb_context_base         # get the address of dtb_context_base
    ld t2, 0(t1)                    # load the actual value stored at dtb_context_base
    lwu a2, 12(t2) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    la t1,  dtb_context_base    # get the address of dtb_context_base
    ld t2, 0(t1)                # load the actual value stored at dtb_context_base 
    add a0, a0, t2
    la t0, dtb_context_strings_base
    sd a0, 0(t0) 

    # save dtb_context_strings_size
    # dtb_context_strings_size = size_dt_strings
    # Get size_dt_strings param
    la t1,  dtb_context_base    # get the address of dtb_context_base
    ld t2, 0(t1)                # load the actual value stored at dtb_context_base 
    lwu a2, 32(t2) # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian   
    la t1,  dtb_context_strings_size     # get the address of dtb_context_strings_size
    sd a0, 0(t1)                        # save the actual value at dtb_context_strings_size

    # save dtb_context_boot_hart
    # Get boot_cpuid_phys param
    la t1,  dtb_context_base            # get the address of dtb_context_base
    ld t2, 0(t1)                        # load the actual value stored at dtb_context_base 
    lwu a2, 28(t2)                      # Load exactly 32 bits
    jal ra, dtb_read_u32_big_endian
    la t1,  dtb_context_boot_hart       # get the address of dtb_context_boot_hart
    sd a0, 0(t1)                        # save boot hart

    POP ra
    ret # jalr x0, 0(ra) 


dtb_context_parser:
    # Flat Devicetree https://devicetree-specification.readthedocs.io/en/stable/flattened-format.html
    # Read the structure block
    #   The structure block is a sequence of 32-bit big-endian tokens and all blocked are 4-byte boundary aligned 
    #   Formed from 5 tokens: 
    #       - FDT_BEGIN_NODE    1
    #       - FDT_END_NODE      2
    #       - FDT_PROP          3
    #       - FDT_NOP           4
    #       - FDT_END           9

    # save stack frame
    # ra = return address
    # s0 = current token address
    # s1 = len of property value
    # s2 = property name offset
    # s3 = struct tree depth
    # s5 = address cells
    # s6 = size cells
    # s4 = FTB node type
    # s9 = Node Property device type
    # s10 = temporary pointer for the current depth used in node stack
    PUSH4 ra, s0, s1, s2
    PUSH4 s3, s4, s8, s9
    PUSH4 s10, s5, s6, s7 

    # Start from dtb_context_struct_base
    la t1,  dtb_context_struct_base     # get the address of dtb_context_struct_base
    ld t2, 0(t1)                        # load the actual value stored at dtb_context_struct_base 

    mv s0, t2                           # s0 is current token address
    li s3, 0                            # s3 is the struct tree depth
    li s10, 0                           # temporary pointer for the current depth used in node stack
    li s5, 0                            # inherited #address-cells
    li s6, 0                            # inherited #size-cells

    # 1st loop to check for end of structure
    _fdt_struct_start:

        # read byte token
        lwu a2, 0(s0)
        jal ra, dtb_read_u32_big_endian

        # check if FDT_END
        li t0, FDT_END
        beq t0, a0, _fdt_struct_end
        
        # check for FDT_END_NODE 
        li t0, FDT_END_NODE
        beq t0, a0, _fdt_struct_end_node

        # check for FDT_PROP
        li t0, FDT_PROP
        beq t0, a0, _fdt_struct_prop

        # check for FDT_NOP
        li t0, FDT_NOP
        beq t0, a0, _fdt_struct_nop

        # check for FDT_BEGIN_NODE
        li t0, FDT_BEGIN_NODE
        beq t0, a0, _fdt_struct_begin 
        j _fdt_parser_fault

        # 2nd loop FDT_BEGIN_NODE until FDT_END_NODE
        _fdt_struct_begin:
            # begin reading from next 4 bytes
            addi s0, s0, 4

            # save parent address cells and size cells before moving to a new node
            # jump in case node is root as it has no parent
            beqz s3, 1f
            /* use a different approach to read offset = stack_size bytes
            ld s5, 32(s10)          # s5 = address size of parent
            ld s6, 40(s10)          # s6 = size cell of parent
            j 2f
            1:
                # root
                li s5, 0
                li s6, 0
            2: */ 
            1:
            addi s3, s3, 1          # increment a tree node has been identified
            # Check maximum depth reached
            li t0, FDT_MAX_DEPTH
            bgeu s3, t0, _fdt_parser_fault

            li t0, FDT_NODE_STACK_SIZE          # stack size for 1 node
            mul t0, t0, s3                      # stack node tree = 1 node memory * tree depth
            la  s10, dtb_node_stack
            add  s10, s10, t0
            # Initialize clean context
            sd zero,  0(s10)        # node type = NODE_UNKNOWN
            sd zero,  8(s10)        # property flags = 0
            sd zero, 16(s10)        # reg pointer = 0
            sd zero, 24(s10)        # reg length = 0
            sd zero, 32(s10)        # address size = 0
            sd zero, 40(s10)        # size cell = 0 

            li s4, NODE_UNKNOWN     # node type init with unknown until properties are checked 
            li s9, 0                # property type init
            li s8, 0
            li s1, 0

            # check if node type is cpus - its only done based on property name
            la a0, str_cpus
            mv a1, s0
            PUSH ra # TODO check if this is needed
            jal ra, str_compare         # check if property name is cpus
            POP ra
            bnez a0, 1f
            li s4, NODE_CPUS
            sd s4, 0(s10)

            1: 
                # move past node name
                lbu t0, 0(s0) # check 1st byte -> root node name = " "
                # if byte is null " " 
                beqz t0, 1f
                addi s0, s0, 1
                j 1b
            1:
                # skip terminating NULL
                addi s0, s0, 1

            addi s0, s0, 3      # force 4-byte aligned
            li t0, -4
            and s0, s0, t0

            j _fdt_struct_start

        _fdt_struct_prop:
            # +0x00   FDT_PROP = 3       4 bytes, big-endian
            # +0x04   len                4 bytes, big-endian
            # +0x08   nameoff            4 bytes, big-endian
            # +0x0C   property data      len bytes
            #         padding            until 4-byte alignment

            # property token reached, begin reading from next 4 bytes
            addi s0, s0, 4          # skip FDT_PROP itself  
            lwu a2, 0(s0)                           # len in big-endian
            jal ra, dtb_read_u32_big_endian
            mv s1, a0                               # save number of bytes in property data in s1
        
            # Read property name offset
            lwu a2, 4(s0)                           # name offset
            jal ra, dtb_read_u32_big_endian
            mv s2, a0                               # save offset into strings block
            
            # Resolve property name                             
            la t0, dtb_context_strings_base
            ld t0, 0(t0)
            add t0, t0, s2                          # t0 property name address = dtb_context_strings_base + nameoff           
        
            # Property value
            addi t1, s0, 8
            # t0 = address of property name 
            # t1 = address of property value
            # s1 = length of property value
            mv s7, t0                   # t0, t1 will be destroyed as temp
            mv s8, t1
            
            # check if property name = timebase-frequency
            la a0, str_timebase_frequency
            mv a1, s7
            jal ra, str_compare
            bnez a0, 7f
            # when code reach this point the cpus = "timebase-frequency"
                ori s9, s9, NODE_PROP_TIMEBASE_FREQ
                sd s9, 8(s10)
                sd s8, 16(s10)
                sd s1, 24(s10)
            7:
            # check if node type is memory
            la a0, str_device_type
            mv a1, s7
            jal ra, str_compare         # check if property name is device_type
            bnez a0, 3f
            # --------------------------
            la a0, str_memory           # check if property value is memory
            mv a1, s8
            jal ra, str_compare
            bnez a0, 3f
            # when code reach this point the device_type = memory
                li s4, NODE_MEMORY
                ori s9, s9, NODE_PROP_DEVICE_TYPE

                sd s4, 0(s10)
                sd s9, 8(s10)
            # ---------------------------
            3:
            la a0, str_cpu           # check if property value is cpu
            mv a1, s8
            jal ra, str_compare
            bnez a0, 3f
            # when code reach this point the device_type = "cpu"
                li s4, NODE_CPU
                ori s9, s9, NODE_PROP_CPU

                sd s4, 0(s10)
                sd s9, 8(s10)
            3:
            # check for property name = "reg"
            la a0, str_reg
            mv a1, s7
            jal ra, str_compare
            bnez a0, 4f
            # property name = reg
                ori s9, s9, NODE_PROP_REG
                sd s9,  8(s10)
                sd s8, 16(s10)
                sd s1, 24(s10)
            4:
            # check node property "compatible" used for serial config
            la a0, str_compatible
            mv a1, s7
            jal ra, str_compare         # 
            bnez a0, 5f
            la a0, str_ns16550a           # check if property value is "ns16550a"
            mv a1, s8
            jal ra, str_compare
            bnez a0, 6f
            # when code reach this point the compatible = "ns16550a"
                # property name = compatible
                li s4, NODE_UART
                ori s9, s9, NODE_PROP_COMPATIBLE
                sd s4, 0(s10)
                sd s9,  8(s10)
            6:
                # check for compatible = "riscv,clint0" or "sifive,clint0"
                /*
                la a0, str_timer_clint          
                mv a1, s8
                jal ra, str_compare
                bnez a0, 5f
                5:
                la a0, str_timer_clint_sifive          
                mv a1, s8
                jal ra, str_compare
                bnez a0, 5f */
                mv a0, s8
                mv a1, s1
                la a2, str_timer_clint
                jal ra, dtb_stringlist_contains
                beqz a0, 6f

                mv a0, s8
                mv a1, s1
                la a2, str_timer_clint_sifive 
                jal ra, dtb_stringlist_contains
                bnez a0, 5f

                6:
                li s4, NODE_TIMER
                ori s9, s9, NODE_PROP_COMPATIBLE
                sd s4, 0(s10)
                sd s9,  8(s10)                 
 
            5: 
            la a0, str_address_cells
            mv a1, s7
            jal ra, str_compare         # 
            bnez a0, 8f
            ori s9, s9, NODE_PROP_ADDRESS_CELLS
            sd s9, 8(s10)               # save property flags
            #sd s8, 16(s10)              # save address of property value -> used for reg pointer
            #sd s1, 24(s10)              # save len of property value     -> used for reg len
            li t0, 4                    # one 32-bit FDT cell according to standard so always read 4 bytes from this address
            bne s1, t0, _fdt_parser_fault
            lwu a2, 0(s8)               # load lowert 32bits only since property length is 4-bytes
            jal ra, dtb_read_u32_big_endian
            # a0 contains the decoded address cells
            sd a0, 32(s10)              # save number of address cells children use.

            #j _debug                    
            8:
            la a0, str_size_cells
            mv a1, s7
            jal ra, str_compare         # 
            bnez a0, 8f
            ori s9, s9, NODE_PROP_SIZE_CELLS
            sd s9, 8(s10)               # save property flags
            #sd s8, 16(s10)              # save address of property value -> used for reg pointer
            #sd s1, 24(s10)              # save len of property value     -> used for reg len
            li t0, 4                    # one 32-bit FDT cell according to standard so always read 4 bytes from this address
            bne s1, t0, _fdt_parser_fault
            lwu a2, 0(s8)               # load lowert 32bits only since property length is 4-bytes
            jal ra, dtb_read_u32_big_endian
            # a0 contains the decoded size cells
            sd a0, 40(s10)              # save number of size cells the child use          
            
            
            #j _debug
            
            8:
    #_debug_test:
            # next token
            # property data is variable so next token is s0 = s0 + s1
            addi s0, s0, 8
            add s0, s0, s1
            # align due to variable size
            addi s0, s0, 3
            li t0, -4
            and s0, s0, t0

            j _fdt_struct_start

        _fdt_struct_nop:
            j _fdt_struct_next_token

        _fdt_struct_end_node:
            beqz s3, _fdt_parser_fault      # fault if depth s3 = 0, only at end 

            ld s4,  0(s10)
            ld s9,  8(s10)
            ld s8, 16(s10)
            ld s1, 24(s10)                          # total byte length of the current reg property
            # get address-cells and size-cells of parent - stack offset
            
            li t0, 0
            addi t0, s10, -FDT_NODE_STACK_SIZE      # t0 = s10 - FDT_NODE_STACK_SIZE to reach previous saved bytes
            ld s5, 32(t0)                           # parent #address-cells 
            ld s6, 40(t0)                           # parent #size-cells

            
            # node type = memory
            li t0, NODE_MEMORY
            bne s4, t0, 1f
            # check if property name = reg
            andi t0, s9, NODE_PROP_REG
            beqz t0, _fdt_parser_fault          # if reg was not found its a faulty DTB configuration
            # 
            # SUCCESS
            # 
            # s4 = NODE_MEMORY
            # s8 = address of reg data
            # s1 = length of reg data
            # s9 = property flags 
            #
            # decode RAM base + size.
            mv a0, s8                            # use child REG pointer
            mv a1, s5                            # use parent #address-cells
            jal ra, _fdt_struct_read_cells        # a0 keeps result   

            # save RAM base in platform_ram_base
            # validate reg len => reg len s1 = (s5 +s6) * 4 bytes
            add t0, s5, s6
            slli t0, t0, 2  # no. cells * 4 bytes
            bltu s1, t0, _fdt_parser_fault  

            la t0, platform_ram_base
            sd a0, 0(t0)

            # go next 4 or 8 bytes to get memory size depending on the number of cells
            /*           ADDRESS                     SIZE
                    cell 0    cell 1            cell 2    cell 3
                    [4 bytes] [4 bytes]         [4 bytes] [4 bytes]

                    <----- s5 = 2 ----->        <----- s6 = 2 ----->
                    <---------------- s1 = 16 bytes ---------------->
        */
            slli t0, s5, 2      # t0 = s5 * 4bytes
            add s8, s8, t0
            mv a0, s8
            mv a1, s6                            # use parent #size-cells
            jal ra, _fdt_struct_read_cells        # a0 keeps result
            # save RAM memory size in platform_ram_size
            la t0, platform_ram_size
            sd a0, 0(t0)

            1:
                # Check for UART Node
                li t0, NODE_UART                                        # load for comparison
                bne s4, t0, 2f                                          # compare if node is UART type
                li t0, NODE_PROP_COMPATIBLE | NODE_PROP_REG             # load for comparison
                and t1, s9, t0                                          # check for property flags
                bne t1, t0, _fdt_parser_fault                           
                /*
                    UART reg:

                    [address cells] [size cells]
                        ↑              ↑
                    UART_BASE      region size
                */
                # validate reg len => reg len s1 = (s5 +s6) * 4 bytes
                add t0, s5, s6
                slli t0, t0, 2  # no. cells * 4 bytes
                bltu s1, t0, _fdt_parser_fault 
                mv a0, s8                                               # use child REG pointer
                mv a1, s5                                               # use parent #address-cells
                jal ra, _fdt_struct_read_cells                          # a0 keeps result                   
                la t0, platform_uart_base                               # store UART base address
                sd a0, 0(t0)

                2:
                    # Check for Timer Node
                    li t0, NODE_TIMER                                       # load for comparison
                    bne s4, t0, 3f                                          # compare if node is Timer type
                    li t0, NODE_PROP_COMPATIBLE | NODE_PROP_REG             # load for comparison
                    and t1, s9, t0                                          # check for property flags
                    bne t1, t0, _fdt_parser_fault     
                    # validate reg len => reg len s1 = (s5 +s6) * 4 bytes
                    add t0, s5, s6
                    slli t0, t0, 2  # no. cells * 4 bytes
                    bltu s1, t0, _fdt_parser_fault                       
                    mv a0, s8                                               # prepare input for call
                    mv a1, s5                                               # use parent #address-cells
                    jal ra, _fdt_struct_read_cells                          # a0 keeps result 
                    la t0, platform_clint_base
                    sd a0, 0(t0)
                    #j _debug
                    #_debug_test:
                    # a0 contains CLINT base       
                    li t0, MTIMECMP_OFFSET    
                    add t0, t0, a0
                    # check for OVERFLOW -> adding 2 numbers always should result a higher number
                    bltu t0, a0, _fdt_parser_fault # total size < offset, overflow
                    la t1, platform_mtimecmp
                    sd t0, 0(t1)
                    li t0, MTIME_OFFSET
                    add t0, t0, a0
                    bltu t0, a0, _fdt_parser_fault
                    la t1, platform_mtime
                    sd t0, 0(t1)
                    
                    3:
                        # check for cpus node
                        li t0, NODE_CPUS
                        bne s4, t0, 4f
                        li t0, NODE_PROP_TIMEBASE_FREQ
                        and t1, s9, t0
                        bne t1, t0, _fdt_parser_fault
                        # this is fixed and does not require REG handling by #address-cells or #size-cells so check for 32-bit size
                        li t0, 4
                        bne s1, t0, _fdt_parser_fault
                        lwu a2, 0(s8) # load lower 32bits only since property length is 4-bytes 
                        jal ra, dtb_read_u32_big_endian
                        # a0 contains the DTB timebase-frequency
                        la t0, platform_timebase_frequency
                        sd a0, 0(t0)
                4:
                /* 
                    check for CPU node 
                    /cpus                         ← container mapped to NODE_CPUS
                        #address-cells
                        #size-cells
                        timebase-frequency

                        cpu@0                     ← actual CPU mapped to NODE_CPU
                            device_type = "cpu"
                            reg = <0>

                        cpu@1
                            device_type = "cpu"
                            reg = <1>
                */
                li t0, NODE_CPU
                bne s4, t0, 4f
                li t0, NODE_PROP_CPU | NODE_PROP_REG
                and t1, s9, t0                                          # check for property flags
                bne t1, t0, _fdt_parser_fault
                # validate reg len => reg len s1 = (s5 +s6) * 4 bytes
                add t0, s5, s6
                slli t0, t0, 2  # no. cells * 4 bytes
                bltu s1, t0, _fdt_parser_fault 
                mv a0, s8                                               # use child REG pointer
                mv a1, s5                                               # use parent #address-cells
                jal ra, _fdt_struct_read_cells                          # a0 = hart ID
                
                la t0, platform_hart_count
                ld t1, 0(t0)                                            # t1 = current number of discovered harts

                li t2, PLATFORM_MAX_HARTS                               # validate max
                bgeu t1, t2, _fdt_parser_fault

                la t3, platform_hart_ids                                # platform_hart_ids[platform_hart_count] = hart ID
                slli t4, t1, 3                                          # t3 is starting of array in memory and to skip to number of count => index * 8 bytes
                add  t3, t3, t4                                         # t4 = t1 << 3 and jumps the start t3 = t3 base + t4 bytes offset  
                sd a0, 0(t3)                                            # platform_hart_ids[t0] = a0
                
                addi t1, t1, 1                                          # increment and store number of harts 
                sd t1, 0(t0)                                            # platform_hart_count

                #j _debug
                #_debug_test:
                4:
                # clear s4 and s9
                li s4, NODE_UNKNOWN
                li s9, 0

                addi s3, s3, -1                 # decrement tree depth
                li t0, FDT_NODE_STACK_SIZE
                mul t0, t0, s3
                la   s10, dtb_node_stack
                add  s10, s10, t0

                j _fdt_struct_next_token

    _fdt_struct_read_cells:
       # Input:
        #   a0 = pointer to first cell
        #   a1 = number of cells
        #
        # Output:
        #   a0 = decoded value
        #
        # Current RV64 support:
        #   1 cell  -> 32-bit value
        #   2 cells -> 64-bit value 
        li t0, 1
        beq a1, t0, 1f

        li t0, 2
        beq a1, t0, 2f

        j _fdt_parser_fault                 # unsupported >64-bit value

        1:
            lwu a2, 0(a0)                   # load lowert 32bits only since property length is 4-bytes
            j dtb_read_u32_big_endian
            # a0 contains result
        2:
            j dtb_read_u64_big_endian_cells

    _fdt_struct_next_token:
        addi s0, s0, 4
        j _fdt_struct_start

    _fdt_struct_end:
        bnez s3, _fdt_parser_fault      # reached end of FTD
        li a0, 0                        # According to ABI convention a0 = output, 0 - success

        POP4 s10, s5, s6, s7 
        POP4 s3, s4, s8, s9
        POP4 ra, s0, s1, s2
        ret

    _fdt_parser_fault:
        j stop 

    dtb_stringlist_contains:
        # a0 = property data pointer
        # a1 = property length
        # a2 = string we want to find
        #
        # output:
        # a0 =  0   if found
        # a0 = -1   if not found
        
        # t0 max string = a0 + a1
        add t0, a0, a1
        
        # init index byte 
        li t2, 0
        li a6, 0
        mv t6, a0
        mv t5, a2

        # asume a0 = -1
        li a0, -1

        _loop_str:
            # t1 current byte must not exceed max string
            add t1, t6, t2
            bgeu t1, t0, _loop_str_end

            # begin to compare byte by byte
            add t3, t6, t2
            lbu t3, 0(t3)               # check one byte 

            add t4, t5, a6
            lbu t4, 0(t4)               # check one byte

            bne t3, t4, 1f              # if t0 != t1 str_compare_failed             
            # if byte is null " " 
            beqz t3, 2f

            #  char are equal
            addi t2, t2, 1
            addi a6, a6, 1

            j _loop_str

            1:
                # try until end of property data pointer
                addi t2, t2, 1
                li a6, 0
                j _loop_str

            2:  
                li a0, 0
                j _loop_str_end

        _loop_str_end:
            ret

    str_compare:
        # a0 input pointer to str1
        # a1 input pointer to str2
        # a0 = output
        
        # init output with fault
        li t2, 1
        1: 
            lbu t0, 0(a0)               # check one byte 
            lbu t1, 0(a1)               # check one byte
            bne t0, t1, str_compare_failed # if t0 != t1 str_compare_failed             
            # if byte is null " " 
            beqz t0, 1f

            # increment next character
            addi a0, a0, 1
            addi a1, a1, 1

            j 1b
        1:
            # string compare successful
            li t2, 0
            j str_compare_ret

        str_compare_ret:
            mv a0, t2
            ret
        
        str_compare_failed:
            mv a0, t2
            j str_compare_ret



_debug:
    #
_debug2:
    j _debug

platform_hart_start:
    # Input:
    #   a0 = target hart ID
    #   a1 = start address
    #   a2 = opaque value
    #
    # Output:
    #   a0 = 0   success
    #   a0 = -1  invalid hart
    #   a0 = -2  hart not STOPPED
    addi sp, sp, -48 # no corresponding MACRO

    sd ra, 32(sp)
    sd s0, 24(sp)
    sd s1, 16(sp)
    sd s2,  8(sp)
    sd s3,  0(sp)

    # save hart ID for later use
    mv s0, a0
    mv s1, a1
    mv s2, a2
    
    # verify hart exist
    jal ra, platform_hart_index
    li t0, -1
    beq a0, t0, 2f      # hart ID is invalid
    mv s3, a0           # save hart index

    # get hart state 
    la t2, platform_hart_state
    li t0, 0
    slli t0, s3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    ld t1, 0(t0)

    # verify state is HART_STATE_STOPPED
    li t2, HART_STATE_STOPPED
    bne t2, t1, 3f
    
    # store start address
    la t2, platform_hart_start_addr     # start address
    li t0, 0
    slli t0, s3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    sd s1, 0(t0)                        # platform_hart_start_addr[hart ID] = start address a1

    # store opaque value 
    la t2, platform_hart_start_opaque
    li t0, 0
    slli t0, s3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    sd s2, 0(t0)

    # write state = HART_STATE_START_PENDING
    la t2, platform_hart_state
    li t0, 0
    slli t0, s3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    li t1, HART_STATE_START_PENDING
    sd t1, 0(t0)

    # fence memory to ensure states are written before other harts read the memory
    /* 
    For publishing data => 
        write shared data
        fence rw, w
        publish ready / send notification
        
    For consuming data
        read ready/state
        fence r, rw
        read/use shared data

    Another way to understand fence

    PRODUCER:
        DATA
        DATA
        DATA
        ───── FENCE ─────
        READY / SIGNAL
    CONSUMER:
        READY / SIGNAL
        ───── FENCE ─────
        DATA
        DATA
        DATA
    */
    # to order both memory and device I/O operations.
    fence iorw, iorw # hart that sends will need a counterpart at receiving fence r, rw

    # send IPI
    mv a0, s0
    jal ra, hart_send_ipi
    bnez a0, 5f

    j 1f

    5: 
        # Only reaches here after we successfully found the hart,
        # verified STOPPED, and changed it to START_PENDING.
        # Clear stale start address
        la   t0, platform_hart_start_addr
        slli t1, s3, 3
        add  t0, t0, t1
        sd   zero, 0(t0)

        # Clear stale opaque
        la   t0, platform_hart_start_opaque
        slli t1, s3, 3
        add  t0, t0, t1
        sd   zero, 0(t0)

        # Restore state
        la   t0, platform_hart_state
        slli t1, s3, 3
        add  t0, t0, t1
        li   t2, HART_STATE_STOPPED
        sd   t2, 0(t0)

        li a0, -1        
        j 4f
    3:
        li a0, -2
        j 4f
    2:
        li a0, -1
        j 4f
    1:
        li a0, 0 
        j 4f
    4:
        # return path, restore stack frame
        ld ra, 32(sp)
        ld s0, 24(sp)
        ld s1, 16(sp)
        ld s2,  8(sp)
        ld s3,  0(sp)

        addi sp, sp, 48
        ret

platform_hart_state_get:
    # Input:
    #   a0 = hart ID
    #
    # Output:
    #   a0 = SBI HSM state 0..6
    #   a0 = -1 if hart ID is invalid

    # get index from hart ID
    PUSH ra

    jal ra, platform_hart_index
    li t0, -1
    beq a0, t0, 2f
    # read platform_hart_state based on index
    la t2, platform_hart_state 
    slli t3, a0, 3                  # offset t3 = index * 8
    add t5, t2, t3                  # address = platform_hart_state base address + offset

    ld a0, 0(t5)
    j 1f

    2:
        li a0, -1
        POP ra
        ret
    1:
        POP ra
        ret

platform_hart_states_init:
    # Input: none
    #
    # Output:
    #   a0 = 0 SUCCESS
    #   a0 = other in cause of fault 
    #
    # Initializes all discovered harts with HART_STATE_STOPPED
    #
    la t0, platform_hart_count          # t0 = no. of harts
    ld t0, 0(t0)

    li t1, 0                            # t1 index to loop from 0 .. platform_hart_count
    la t2, platform_hart_state          # get start address of platform_hart_state[] array

    1:
        beqz t0, 2f
        bgeu t1, t0, 3f                  # branch to end of call if max count has been reached
        
        slli t3, t1, 3                  # offset t3 = index * 8
        add t5, t2, t3                  # address = platform_hart_state base address + offset        

        li t4, HART_STATE_STOPPED       # platform_hart_state[index] = HART_STATE_STOPPED
        sd t4, 0(t5)

        addi t1, t1,  1                 # index++
        j 1b

    2:
        li a0, -1
        ret
    3:
        li a0, 0
        ret


.balign 4 # RISC-V compressed instruction  - 4 bytes normal instruction lenght
s_mode_test_entry:
    # test register stack frame
    li s3, 0x3333
    li s7, 0x7777
    li t6, 0x6666
    li a3, 0xAAAA

    # test version
    li a7, SBI_BASE_EXTENSION_EID
    li a6, SBI_BASE_GET_SPEC_VERSION
    ecall
    
    # test Implementation ID
    li a7, SBI_BASE_EXTENSION_EID
    li a6, IRONHART_SBI_SPEC_ID
    ecall

    # test Implementation version
    li a7, SBI_BASE_EXTENSION_EID
    li a6, SBI_BASE_GET_IMPL_VERSION
    ecall

    # test marchid
    li a7, 0x10 # SBI Base Extension
    li a6, 5    # get marchid 
    ecall       # test environmental call from S-Mode

    # test mvendorid
    li a7, 0x10 # SBI Base Extension
    li a6, 4    # get mvendorid 
    ecall       # test environmental call from S-Mode
    
    # test probe extension
    li a7, SBI_BASE_EXTENSION_EID
    li a6, SBI_BASE_PROBE_EXTENSION
    li a0, SBI_BASE_EXTENSION_EID
    ecall
    
    # test probe unsupported extension
    li a7, SBI_BASE_EXTENSION_EID
    li a6, SBI_BASE_PROBE_EXTENSION
    li a0, 0x12345678
    ecall

    # test mimpid
    li a7, 0x10 # SBI Base Extension
    li a6, 6    # get mimpid 
    ecall
    
    # negative test
    li a7, SBI_BASE_EXTENSION_EID
    li a6, 99
    ecall

    li a7, 0x12345678
    li a6, 0
    ecall

    1:
        j 1b

.balign 4
sbi_dispatch:
    # Input
    # a7 = SBI Extension ID (EID)
    # a6 = SBI Function ID  (FID)
    # a0-a5 = function arguments
    #
    # Output
    # a0 = SBI error code   
    # a1 = SBI return value
    #
    # because right now we are located in M-Mode which can call any functions and a0..a7 are caller-saved registers
    # meaning any function is allowed to overwrite them it is possible to lose a6 and a7 => best design choice to read
    # directly from the stack to get correct value
    # live a7 = working register
    # 232(sp) = = original S-mode a7 at ecall time
    #
    ld t0, 232(sp)        # original S-mode a7 = EID
    ld t1, 224(sp)        # original S-mode a6 = FID

    li t2, SBI_BASE_EXTENSION_EID
    bne t2, t0, 1f

    # check for sbi_get_spec_version
    li t2, SBI_BASE_GET_SPEC_VERSION
    beq t2, t1, sbi_get_spec_version

    # check for sbi_get_impl_id
    li t2, SBI_BASE_GET_IMPL_ID
    beq t2, t1, sbi_get_impl_id

    # check for sbi_get_impl_version
    li t2, SBI_BASE_GET_IMPL_VERSION
    beq t2, t1, sbi_get_impl_version

    # check for sbi_probe_extension
    li t2, SBI_BASE_PROBE_EXTENSION
    beq t2, t1, sbi_probe_extension

    # check for sbi_get_mvendorid
    li t2, SBI_BASE_GET_MVENDORID
    beq t2, t1, sbi_get_mvendorid

    # check for sbi_get_marchid
    li t2, SBI_BASE_GET_MARCHID
    beq t2, t1, sbi_get_marchid

    # check for sbi_get_mimpid
    li t2, SBI_BASE_GET_MIMPID
    beq t2, t1, sbi_get_mimpid

    # if this reaches w/o jump its a memory error
    j 1f

    # all below calls will work with t3/t4 registers to return a0/a1 values to S-Mode trap frame
    sbi_get_spec_version:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = encoded SBI version
        #
        li t3, SBI_SUCCESS
        li t4, SBI_SPEC_VERSION
        j 2f

    sbi_get_impl_id:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = encoded SBI ID
        #
        li t3, SBI_SUCCESS
        li t4, IRONHART_SBI_SPEC_ID
        j 2f

    sbi_get_impl_version:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = encoded SBI implementationID
        #
        li t3, SBI_SUCCESS
        li t4, IRONHART_SBI_IMPL_VERSION
        j 2f
    sbi_probe_extension:
        # Input:  
        #       original a0 = EID
        # Output:
        #       a0 = SBI_SUCCESS = 0
        #       a1 = 0  -> extension is NOT available
        #       a1 != 0 -> extension IS available
        #
        # Arguments:
        #       a7 = EID of the extension containing the function being called
        #       
        # t0, 232(sp) a7 = EID
        # t1, 224(sp) a6 = FID
        # t3, 176(sp) a0 = SBI error code
        # t4, 184(sp) a1 = SBI return value
        ld t3, 176(sp) # a0 -> load the EID to probe from the original S-mode trap frame
        # TODO now only support SBI_BASE_EXTENSION_EID = 0x10
        # for future make an array of supported EID and check if the requested EID is in the array
        li t5, SBI_BASE_EXTENSION_EID
        bne t3, t5, 3f
        # SUCCESS
        li t3, SBI_SUCCESS
        li t4, 1 # extension is available
        j 2f
        3:
            # EID is not found in array, therefore not supported
            li t3, SBI_SUCCESS
            li t4, 0 # extension is NOT available
            j 2f

    sbi_get_mvendorid:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = CSR mvendorid
        #
        li t3, SBI_SUCCESS
        csrr t4, mvendorid
        j 2f
    sbi_get_marchid:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = CSR marchid
        #
        li t3, SBI_SUCCESS
        csrr t4, marchid
        j 2f
    sbi_get_mimpid:
        # Input:  none
        # Output:
        #       a0 = 0
        #       a1 = CSR mimpid
        #
        li t3, SBI_SUCCESS
        csrr t4, mimpid
        j 2f
    1:
        # unsupported base extension
        li a0, SBI_ERR_NOT_SUPPORTED    # write in the original S-Mode trap frame
        sd a0, 176(sp)                  # return a0
        li a1, 0
        sd a1, 184(sp)                  # return a1
        j trap_restore_from_smode
    2:
        # restore from S-Mode trap
        #sd t0, 232(sp)        # save new S-mode a7 = EID
        #sd t1, 224(sp)        # save new S-mode a6 = FID
        sd t3, 176(sp)        # save new S-mode a0 = SBI error code
        sd t4, 184(sp)        # save new S-mode a1 = SBI return value
        j trap_restore_from_smode


trap_handler_from_smode:
    # first instruction of the M-mode trap handler is to exchange sp with mscratch
    /* 
        Before trap:
        sp       = supervisor stack
        mscratch = M-mode firmware stack
    */
    csrrw sp, mscratch, sp

    # handover the execution of M-Mode trap_handler
    j trap_handler
    
hart_start_enter_smode:
    
    # as receiver first fence then read data from memort
    fence r, rw
    
    csrr a0, mhartid
    jal ra, platform_hart_index
    li t0, -1
    beq a0, t0, trap_interrupt_unknown      # hart ID is invalid
    mv t3, a0                               # save hart index

    PUSH2 s1, s2 

    # load start address
    la t2, platform_hart_start_addr     # start address
    li t0, 0
    slli t0, t3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    ld s1, 0(t0)                        # platform_hart_start_addr[hart ID] = start address a1

    # store opaque value 
    la t2, platform_hart_start_opaque
    li t0, 0
    slli t0, t3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    ld s2, 0(t0) # TODO s2 

    # -------------------------------------------------------------------
    # prepare supervisor context
    #
     /* 
        set mepc
        set MPP=S
        set satp=0
        set a0/a1
        configure PMP
        mark STARTED
        release M-mode trap frame
        mret
    */
    # the goal is to change the mret from call pc to new start address
    csrw mepc, s1 # future PC = s_mode_test_entry
    # mstatus.MPP bit 12:11 represent the Machine Previous Privilege 
    # MPP = 00 → U-mode
    # MPP = 01 → S-mode
    # MPP = 11 → M-mode
    li   t0, (3 << 11)       # 0x1800 = 11 at bits 12:11
    csrc mstatus, t0         # Clear bit xx -> 00 
    li   t0, (1 << 11)       # 0x0800 = 01 at bits 12:11
    csrs mstatus, t0         # Set bit 00 -> 01
    # disable virtual memory - the mret will fetch directly from physical address
    # First S-mode test uses bare physical addressing.
    # No page tables / virtual memory yet.
    csrw satp, zero
    # set a0/a1 - SBI hart_start entry arguments 
    # a0 = hart ID
    # a1 = opaque data
    csrr a0, mhartid
    mv a1, s2
    # configure PMP - Physical Memory Protection
    #
   /* example: setting pmpaddr0 to all ones meaning where is it allowed -> all available memory for S-Mode
               setting pmpcfg0 show how the memory can be accessed:
   
        bit    meaning

        7      L       lock
        4:3    A       address matching mode
        2      X       execute
        1      W       write
        0      R       read
    */
    li   t0, -1
    csrw pmpaddr0, t0

    li   t0, 0x1f          # NAPOT + R/W/X
    csrw pmpcfg0, t0

    # disable S-Mode Supervisor Interrupts at entry 
    # during initializing phase make sure there is no S-Mode interrupts
    # until the S-Mode can init fully and set its own trap_handler
    csrci sstatus, 2        # clear sstatus.SIE, bit 1

    # state = STARTED
    la t2, platform_hart_state
    li t0, 0
    slli t0, t3, 3                      # offset  = index * 8
    add t0, t0, t2                      # address = base address + offset
    li t1, HART_STATE_STARTED
    sd t1, 0(t0)

    POP2 s1, s2

    # Discard the old M-mode interrupt frame without restoring all registers
    addi sp, sp, TRAP_FRAME_SIZE

    # save the M-mode stack
    csrw mscratch, sp
    
    # provide the S-Mode stack
    la sp, s_mode_test_stack_top
    # set mtvec for S-Mode
    la  t0, trap_handler_from_smode
    csrw mtvec, t0

    mret

trap_restore_from_smode:
    /* 
        restore the same saved register frame
        free the 80-byte M-mode frame
        swap sp and mscratch
        execute mret
    */
    RESTORE_TRAP_CONTEXT
    addi sp, sp, TRAP_FRAME_SIZE
    # Before:
    #   sp       = M-mode firmware stack
    #   mscratch = saved S-mode stack
    #
    # After:
    #   sp       = restored S-mode stack
    #   mscratch = M-mode firmware stack
    csrrw sp, mscratch, sp

    mret
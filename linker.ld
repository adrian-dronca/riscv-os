ENTRY(_start)

SECTIONS
{
    . = 0x80000000; # Place the program starting at address 0x80000000. This is the start of RAM on QEMU's RISC-V virt platform

    .text : { # code instructions 
        *(.text)
        *(.text.*)
    }

    .data : { # variables
        *(.data)
        *(.data.*)
    }

    .bss : ALIGN(8) { # zero-initialized variables
        _bss_start = .;
        *(.bss)
        *(.bss.*)
        _bss_end = .;
    }
    # stack area start here
    /*                                                                              */
    /*   ------------------------------------------------------------------------   */
    /* lower address                                                                */                                               
    /*                                                                              */
    /* hart_stacks_lower:                                                           */
    /*     ┌───────────────┐                                                        */
    /*     │ hart 0 stack  │                                                        */
    /*     │    4096 B     │                                                        */
    /*     ├───────────────┤                                                        */
    /*     │ hart 1 stack  │                                                        */
    /*     │    4096 B     │                                                        */
    /*     ├───────────────┤                                                        */
    /*     │ hart 2 stack  │                                                        */
    /*     │    4096 B     │                                                        */
    /*     ├───────────────┤                                                        */
    /*     │ hart 3 stack  │                                                        */
    /*     │    4096 B     │                                                        */
    /*     └───────────────┘                                                        */
    /* hart_stacks_top:                                                             */
    /*                                                                              */
    /* higher address                                                               */
    /* ---------------------------------------------------------------------------  */
    /*                                                                              */
    . = ALIGN(16); # top is 16-byte aligned
    hart_stacks_lower = .;
    . += 1M; # max stack memory size 
    hart_stacks_top = .;
    _stack_top = .;
    # stack area stops here, _stack_top points to maximum and normally stack starts after bss section grows until it reaches _stack_top
}

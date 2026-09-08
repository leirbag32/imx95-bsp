/***************************************************************************
 * Copyright (c) 2024 Microsoft Corporation
 * Copyright (c) 2026-present Eclipse ThreadX contributors
 * SPDX-License-Identifier: MIT
 *
 * Adapted for MCUXpresso SDK, i.MX95 Cortex-M7 (FRDM-IMX95):
 *  - first free RAM taken from the SDK linker symbol __HeapLimit
 *  - SysTick configured in C with SystemCoreClock (see hello_world.c)
 **************************************************************************/

    .global     _tx_initialize_unused_memory
    .global     _tx_timer_interrupt
    .global     __tx_NMIHandler
    .global     __tx_BadHandler
    .global     __tx_SVCallHandler
    .global     __tx_DBGHandler
    .global     __tx_PendSVHandler
    .global     __tx_SysTickHandler
    .global     __tx_IntHandler

    .text 32
    .align 4
    .syntax unified

// VOID   _tx_initialize_low_level(VOID)
    .global  _tx_initialize_low_level
    .thumb_func
_tx_initialize_low_level:

    /* Disable interrupts during ThreadX initialization.  */
    CPSID   i

    /* First free RAM after the SDK heap (passed to tx_application_define). */
    LDR     r0, =_tx_initialize_unused_memory
    LDR     r1, =__HeapLimit
    STR     r1, [r0]

    /* Enable the DWT cycle counter.  */
    LDR     r0, =0xE0001000
    LDR     r1, [r0]
    ORR     r1, r1, #1
    STR     r1, [r0]

    /* SysTick is configured in C: SysTick_Config(SystemCoreClock / TX_TIMER_TICKS_PER_SECOND) */

    /* Configure system handler priorities.  */
    MOV     r0, #0xE000E000                         // System Control Space base
    LDR     r1, =0x00000000                         // Rsrv, UsgF, BusF, MemM
    STR     r1, [r0, #0xD18]
    LDR     r1, =0xFF000000                         // SVCall lowest
    STR     r1, [r0, #0xD1C]
    LDR     r1, =0x40FF0000                         // SysTick 0x40, PendSV lowest
    STR     r1, [r0, #0xD20]

    BX      lr

/* Unused vector shells.  */
    .thumb_func
__tx_BadHandler:
    B       __tx_BadHandler

    .global  __tx_HardfaultHandler
    .thumb_func
__tx_HardfaultHandler:
    B       __tx_HardfaultHandler

    .thumb_func
__tx_SVCallHandler:
    B       __tx_SVCallHandler

/* Generic interrupt handler template */
    .thumb_func
__tx_IntHandler:
    PUSH    {r0, lr}
#ifdef TX_ENABLE_EXECUTION_CHANGE_NOTIFY
    BL      _tx_execution_isr_enter
#endif
#ifdef TX_ENABLE_EXECUTION_CHANGE_NOTIFY
    BL      _tx_execution_isr_exit
#endif
    POP     {r0, lr}
    BX      LR

/* System tick: overrides the SDK's weak SysTick_Handler */
    .global  SysTick_Handler
    .thumb_func
__tx_SysTickHandler:
    .thumb_func
SysTick_Handler:
    PUSH    {r0, lr}
#ifdef TX_ENABLE_EXECUTION_CHANGE_NOTIFY
    BL      _tx_execution_isr_enter
#endif
    BL      _tx_timer_interrupt
#ifdef TX_ENABLE_EXECUTION_CHANGE_NOTIFY
    BL      _tx_execution_isr_exit
#endif
    POP     {r0, lr}
    BX      lr

    .thumb_func
__tx_NMIHandler:
    B       __tx_NMIHandler

    .thumb_func
__tx_DBGHandler:
    B       __tx_DBGHandler

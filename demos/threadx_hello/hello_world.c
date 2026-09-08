#include "tx_api.h"
#include "fsl_debug_console.h"
#include "board.h"
#include "app.h"

static TX_THREAD hello_thread;
static UCHAR hello_stack[1024];

static void hello_entry(ULONG arg)
{
    (void)arg;
    while (1) {
        PRINTF("Hello from ThreadX on i.MX95 M7, tick=%lu\r\n", tx_time_get());
        tx_thread_sleep(TX_TIMER_TICKS_PER_SECOND);
    }
}

void tx_application_define(void *first_unused_memory)
{
    (void)first_unused_memory;
    SysTick_Config(SystemCoreClock / TX_TIMER_TICKS_PER_SECOND);
    tx_thread_create(&hello_thread, "hello", hello_entry, 0,
                     hello_stack, sizeof(hello_stack),
                     1, 1, TX_NO_TIME_SLICE, TX_AUTO_START);
}

int main(void)
{
    BOARD_InitHardware();
    tx_kernel_enter();
    return 0;
}

/** @file main.c
 *
 * @brief Blink an LED on a SAM Arm Cortex-M (BARR-C:2018 style example).
 *
 * GUESS: LED0 on PC18 as on the SAM E54 Xplained Pro board, and the core
 * clock at F_CPU from project.mk. The SAM E54 starts at 48 MHz (DFLL), the
 * SAM D21 at 1 MHz, and this example keeps the reset clock. Change the
 * LED_* macros and the clock in "Configure project" to match your board.
 *
 * Uses the device headers of the Microchip Device Family Pack (sam.h, header
 * format 2.x with PORT_REGS and GROUP) and the CMSIS SysTick timer.
 */

#include <sam.h>
#include <stdint.h>

/** @brief Index of the LED's port group (0 = PORTA, 1 = PORTB, 2 = PORTC). */
#define LED_GROUP     (2U)
/** @brief Bit number of the LED pin within its port group. */
#define LED_BIT       (18U)
/** @brief Bit mask of the LED pin. */
#define LED_MASK      (1UL << LED_BIT)
/** @brief Half of the blink period, in milliseconds. */
#define BLINK_HALF_MS (500UL)
/** @brief Milliseconds per second. */
#define MS_PER_SECOND (1000UL)
/** @brief SysTick reload value for a 1 ms period (SysTick counts F_CPU). */
#define SYSTICK_1MS   ((F_CPU / MS_PER_SECOND) - 1UL)

/*!
 * @brief Busy-wait using the SysTick timer.
 *
 * @param[in] delay_ms Time to wait, in milliseconds.
 */
static void
delay_ms (uint32_t delay_ms)
{
    SysTick->LOAD = SYSTICK_1MS;
    SysTick->VAL  = 0UL;
    SysTick->CTRL = SysTick_CTRL_CLKSOURCE_Msk | SysTick_CTRL_ENABLE_Msk;

    for (uint32_t elapsed = 0UL; elapsed < delay_ms; elapsed++)
    {
        while (0UL == (SysTick->CTRL & SysTick_CTRL_COUNTFLAG_Msk))
        {
            /* Wait for the 1 ms period to end. */
        }
    }

    SysTick->CTRL = 0UL;
}

/*!
 * @brief Program entry point: toggles the LED forever.
 *
 * @return Never returns.
 */
int
main (void)
{
    PORT_REGS->GROUP[LED_GROUP].PORT_DIRSET = LED_MASK;

    for (;;)
    {
        PORT_REGS->GROUP[LED_GROUP].PORT_OUTTGL = LED_MASK;
        delay_ms(BLINK_HALF_MS);
    }
}

/*** end of file ***/

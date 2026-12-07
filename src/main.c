/** @file main.c
 *
 * @brief Blink an LED on the ATmega640 (BARR-C:2018 style example).
 *
 * The timing logic lives in blink.c (unit tested on the PC), the register
 * access in led.c. main() only ties them to a fixed tick.
 * Set the clock in "Configure project" to match your board.
 */

#include "blink.h"
#include "led.h"

#include <stdint.h>
#include <util/delay.h>

/** @brief Length of one tick, in milliseconds. */
#define BLINK_TICK_MS    (10U)
/** @brief Half of the blink period, in milliseconds. */
#define BLINK_HALF_MS    (500U)
/** @brief Half of the blink period, in ticks (cast: 50 fits in 16 bits). */
#define BLINK_HALF_TICKS ((uint16_t)(BLINK_HALF_MS / BLINK_TICK_MS))

/*!
 * @brief Program entry point: toggles the LED forever.
 *
 * @return Never returns.
 */
int
main (void)
{
    blink_t blinker;

    led_init();
    blink_init(&blinker, BLINK_HALF_TICKS);

    for (;;)
    {
        led_set(blink_tick(&blinker));
        _delay_ms(BLINK_TICK_MS);
    }
}

/*** end of file ***/

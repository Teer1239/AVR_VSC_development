/** @file main.c
 *
 * @brief Blink an LED on the ATmega640 (BARR-C:2018 style example).
 *
 * GUESS: LED on PB7 and a 16 MHz clock (as on Arduino-Mega-style boards).
 * Change the LED_* macros and the clock in "Configure project" to match
 * your board.
 */

#include <stdint.h>
#include <avr/io.h>
#include <util/delay.h>

/** @brief Data direction register of the LED port. */
#define LED_DDR       DDRB
/** @brief Output register of the LED port. */
#define LED_PORT      PORTB
/** @brief Bit number of the LED pin within its port. */
#define LED_BIT       PB7
/** @brief Bit mask of the LED pin. */
#define LED_MASK      ((uint8_t)(1U << LED_BIT))
/** @brief Half of the blink period, in milliseconds. */
#define BLINK_HALF_MS (500U)

/*!
 * @brief Program entry point: toggles the LED forever.
 *
 * @return Never returns.
 */
int
main (void)
{
    LED_DDR |= LED_MASK;

    for (;;)
    {
        LED_PORT ^= LED_MASK;
        _delay_ms(BLINK_HALF_MS);
    }
}

/*** end of file ***/

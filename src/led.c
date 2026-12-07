/** @file led.c
 *
 * @brief Status LED driver for the ATmega640.
 *
 * GUESS: LED on PB7, active high (as on Arduino-Mega-style boards). Change the
 * LED_* macros to match your board.
 */

#include "led.h"

#include <avr/io.h>
#include <stdint.h>

/** @brief Data direction register of the LED port. */
#define LED_DDR  DDRB
/** @brief Output register of the LED port. */
#define LED_PORT PORTB
/** @brief Bit number of the LED pin within its port. */
#define LED_BIT  PB7
/** @brief Bit mask of the LED pin (cast: the shift result fits in 8 bits). */
#define LED_MASK ((uint8_t)(1U << LED_BIT))

/*!
 * @brief Make the LED pin an output, LED off.
 */
void
led_init (void)
{
    LED_PORT &= (uint8_t)~LED_MASK; /* Cast: drop the high bits of ~. */
    LED_DDR |= LED_MASK;
}

/*!
 * @brief Switch the LED on or off.
 *
 * @param[in] b_on true for on, false for off.
 */
void
led_set (bool b_on)
{
    if (b_on)
    {
        LED_PORT |= LED_MASK;
    }
    else
    {
        LED_PORT &= (uint8_t)~LED_MASK; /* Cast: drop the high bits of ~. */
    }
}

/*** end of file ***/

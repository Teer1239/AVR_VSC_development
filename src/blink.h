/** @file blink.h
 *
 * @brief Blink timing logic, free of hardware access so it can be unit tested
 *        on the PC (tests/unit/test_blink.cpp).
 */

#ifndef BLINK_H
#define BLINK_H

#include <stdbool.h>
#include <stdint.h>

/** @brief State of one blinking output. Initialise with blink_init(). */
typedef struct
{
    uint16_t half_period; /**< Ticks the output stays on, then off. */
    uint16_t elapsed;     /**< Ticks since the last change. */
    bool     b_is_on;     /**< Current output state. */
} blink_t;

void blink_init(blink_t * p_blink, uint16_t half_period);
bool blink_tick(blink_t * p_blink);

#endif /* BLINK_H */

/*** end of file ***/

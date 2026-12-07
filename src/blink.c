/** @file blink.c
 *
 * @brief Blink timing logic: decides when an output toggles, counted in ticks.
 *
 * No register access here: the caller drives the hardware (see led.c), which
 * keeps this module testable on the PC.
 */

#include "blink.h"

#include <stddef.h>

/** @brief Shortest allowed half period, in ticks. */
#define BLINK_MIN_HALF_PERIOD (1U)

/*!
 * @brief Prepare a blinker. The output starts off.
 *
 * @param[out] p_blink     Blinker to initialise. Ignored if NULL.
 * @param[in]  half_period Ticks per on or off phase; 0 is treated as 1.
 */
void
blink_init (blink_t * p_blink, uint16_t half_period)
{
    if (NULL != p_blink)
    {
        if (half_period < BLINK_MIN_HALF_PERIOD)
        {
            half_period = BLINK_MIN_HALF_PERIOD;
        }

        p_blink->half_period = half_period;
        p_blink->elapsed     = 0U;
        p_blink->b_is_on     = false;
    }
}

/*!
 * @brief Advance the blinker by one tick.
 *
 * The output changes every @c half_period ticks.
 *
 * @param[in,out] p_blink Blinker set up with blink_init().
 * @return The output state after this tick; false if @p p_blink is NULL.
 */
bool
blink_tick (blink_t * p_blink)
{
    bool b_is_on = false;

    if (NULL != p_blink)
    {
        p_blink->elapsed++;

        if (p_blink->elapsed >= p_blink->half_period)
        {
            p_blink->elapsed = 0U;
            p_blink->b_is_on = !p_blink->b_is_on;
        }

        b_is_on = p_blink->b_is_on;
    }

    return b_is_on;
}

/*** end of file ***/

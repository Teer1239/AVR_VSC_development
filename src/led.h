/** @file led.h
 *
 * @brief Thin hardware layer for the status LED (the only module here that
 *        touches its port registers).
 */

#ifndef LED_H
#define LED_H

#include <stdbool.h>

void led_init(void);
void led_set(bool b_on);

#endif /* LED_H */

/*** end of file ***/

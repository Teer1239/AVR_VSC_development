/** @file test_blink.cpp
 *
 * @brief Unit tests for src/blink.c, run on the PC with GoogleTest (make test).
 */

#include <gtest/gtest.h>

#include <cstdint>

extern "C"
{
#include "blink.h"
}

namespace
{

/** Advance @p p_blink by @p ticks and return the last output state. */
bool
run_ticks (blink_t * p_blink, uint32_t ticks)
{
    bool b_is_on = false;
    for (uint32_t idx = 0U; idx < ticks; idx++)
    {
        b_is_on = blink_tick(p_blink);
    }
    return b_is_on;
}

} // namespace

TEST(Blink, StartsOff)
{
    blink_t blinker {};
    blink_init(&blinker, 5U);

    EXPECT_FALSE(blinker.b_is_on);
    EXPECT_EQ(0U, blinker.elapsed);
}

TEST(Blink, StaysOffUntilHalfPeriodHasPassed)
{
    blink_t blinker {};
    blink_init(&blinker, 5U);

    EXPECT_FALSE(run_ticks(&blinker, 4U));
    EXPECT_TRUE(blink_tick(&blinker));
}

TEST(Blink, TogglesEveryHalfPeriod)
{
    blink_t blinker {};
    blink_init(&blinker, 3U);

    for (uint32_t cycle = 0U; cycle < 10U; cycle++)
    {
        EXPECT_TRUE(run_ticks(&blinker, 3U)) << "cycle " << cycle;
        EXPECT_FALSE(run_ticks(&blinker, 3U)) << "cycle " << cycle;
    }
}

TEST(Blink, ZeroHalfPeriodTogglesEveryTick)
{
    blink_t blinker {};
    blink_init(&blinker, 0U);

    EXPECT_TRUE(blink_tick(&blinker));
    EXPECT_FALSE(blink_tick(&blinker));
    EXPECT_TRUE(blink_tick(&blinker));
}

TEST(Blink, LongestHalfPeriodDoesNotOverflow)
{
    blink_t blinker {};
    blink_init(&blinker, UINT16_MAX);

    EXPECT_FALSE(run_ticks(&blinker, UINT16_MAX - 1U));
    EXPECT_TRUE(blink_tick(&blinker));
    EXPECT_TRUE(run_ticks(&blinker, UINT16_MAX - 1U));
    EXPECT_FALSE(blink_tick(&blinker));
}

TEST(Blink, NullPointerIsIgnored)
{
    blink_init(nullptr, 5U);
    EXPECT_FALSE(blink_tick(nullptr));
}

"""Simulator test for src/main.c: the LED on PB7 blinks with a 1 s period.

Runs the real firmware ELF (build/firmware.elf) in simavr. Run with `make sim-test`.
"""

import unittest

import simavr

LED_PIN = "B7"
HALF_PERIOD_US = 500_000
TOLERANCE = 0.02            # loop overhead adds well under 1 %
SIM_TIME_MS = 3200          # enough for six toggles


class BlinkTest(unittest.TestCase):
    """Timing of the blinking LED."""

    @classmethod
    def setUpClass(cls):
        cls.result = simavr.run(SIM_TIME_MS, pins=[LED_PIN])

    def test_runs_without_crash(self):
        self.assertEqual("timeout", self.result.end_reason)

    def test_led_starts_off(self):
        first = self.result.pins[LED_PIN][0]
        self.assertEqual(0, first[1])

    def test_led_toggles_every_half_second(self):
        edges = self.result.edges(LED_PIN)
        self.assertGreaterEqual(len(edges), 5, f"too few toggles: {edges}")
        for before, after in zip(edges, edges[1:]):
            self.assertAlmostEqual(HALF_PERIOD_US, after - before,
                                   delta=HALF_PERIOD_US * TOLERANCE)

    def test_first_toggle_after_half_period(self):
        first_edge = self.result.edges(LED_PIN)[0]
        self.assertAlmostEqual(HALF_PERIOD_US, first_edge,
                               delta=HALF_PERIOD_US * TOLERANCE)


if __name__ == "__main__":
    unittest.main()

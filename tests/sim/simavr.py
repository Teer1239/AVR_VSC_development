"""Helpers for simulator tests: run firmware in simavr (through simrun) and
return what it did on its pins and UARTs.

`make sim-test` sets these environment variables:
  SIMRUN    path to the simrun binary (built from tests/sim/simrun.c)
  FIRMWARE  firmware ELF to run
  SIM_MCU   simavr core, e.g. atmega1280 for an ATmega640 build
  SIM_FREQ  CPU clock in Hz (F_CPU from project.mk)
"""

import os
import subprocess
from dataclasses import dataclass, field

EVENT_FIELDS = 3


@dataclass
class SimResult:
    """Events of one simulation run. Times are microseconds of simulated time."""

    pins: dict = field(default_factory=dict)   # "B7" -> [(us, level), ...]
    uart: dict = field(default_factory=dict)   # "0" -> [(us, line), ...]
    end_us: float = 0.0
    end_reason: str = ""

    def edges(self, pin):
        """Times (us) at which `pin` changed level, ignoring its first value."""
        return [t for t, _ in self.pins.get(pin, [])[1:]]

    def lines(self, uart="0"):
        """Text lines the firmware sent on a UART."""
        return [text for _, text in self.uart.get(uart, [])]


def run(time_ms, pins=(), uarts=(), firmware=None):
    """Simulate `time_ms` milliseconds and return a SimResult."""
    cmd = [os.environ["SIMRUN"],
           "-m", os.environ["SIM_MCU"],
           "-f", os.environ["SIM_FREQ"],
           "-t", str(time_ms)]
    for pin in pins:
        cmd += ["-p", pin]
    for uart in uarts:
        cmd += ["-u", str(uart)]
    cmd.append(firmware or os.environ["FIRMWARE"])

    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=120, check=False)
    if proc.returncode not in (0, 1):
        raise RuntimeError(f"simrun failed ({proc.returncode}): {proc.stderr.strip()}")

    result = SimResult()
    for line in proc.stdout.splitlines():
        parts = line.split(" ", EVENT_FIELDS - 1)
        if len(parts) < EVENT_FIELDS:
            continue
        try:
            stamp = float(parts[0])
        except ValueError:
            continue    # simavr's own messages, e.g. "Loaded 422 .text"
        kind, rest = parts[1], parts[2]
        if kind == "pin":
            name, level = rest.split()
            result.pins.setdefault(name, []).append((stamp, int(level)))
        elif kind.startswith("uart"):
            result.uart.setdefault(kind[len("uart"):], []).append((stamp, rest))
        elif kind == "end":
            result.end_us, result.end_reason = stamp, rest
    return result

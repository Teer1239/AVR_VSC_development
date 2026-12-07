// SPDX-License-Identifier: GPL-3.0-or-later
//
// simrun: run AVR firmware in the simavr simulator for a fixed simulated time and
// print what it does on its pins and UART, one event per line, for the tests in
// tests/sim/. Host-side test tool only: it links libsimavr (GPL-3.0), so this
// file is GPL-3.0-or-later. It never ends up in the firmware.
//
// Usage: simrun [-m mcu] [-f hz] [-t ms] [-p B7]... [-u 0]... firmware.elf
//   -m  simavr core (default atmega1280; simavr has no atmega640 core)
//   -f  CPU clock in Hz (default 16000000)
//   -t  simulated time in milliseconds (default 1000)
//   -p  watch an output pin, port letter + bit, e.g. B7 (repeatable)
//   -u  capture a UART by number, e.g. 0 (repeatable)
//
// Output (times in microseconds of simulated time):
//   <us> pin B7 1
//   <us> uart0 <one line of text>
//   <us> end timeout|done|crashed
// Exit status: 0 = ran (timeout or done), 1 = firmware crashed, 2 = usage/load error.

#include <getopt.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <avr_ioport.h>
#include <avr_uart.h>
#include <sim_avr.h>
#include <sim_elf.h>
#include <sim_time.h>

#define MAX_PINS  16
#define MAX_UARTS 4
#define LINE_MAX  256

typedef struct
{
    avr_t * p_avr;
    char    port;
    uint8_t bit;
    int     last; // -1 until the first event
} pin_watch_t;

typedef struct
{
    avr_t * p_avr;
    char    name;
    size_t  len;
    char    line[LINE_MAX];
} uart_watch_t;

static double
now_us (avr_t * p_avr)
{
    return (double)p_avr->cycle * 1e6 / (double)p_avr->frequency;
}

static void
pin_changed (struct avr_irq_t * p_irq, uint32_t value, void * p_param)
{
    (void)p_irq;
    pin_watch_t * p_pin = p_param;
    int           level = (value != 0U) ? 1 : 0;

    if (level != p_pin->last)
    {
        p_pin->last = level;
        printf("%.1f pin %c%u %d\n", now_us(p_pin->p_avr), p_pin->port,
               (unsigned)p_pin->bit, level);
    }
}

static void
uart_flush (uart_watch_t * p_uart)
{
    if (p_uart->len > 0U)
    {
        p_uart->line[p_uart->len] = '\0';
        printf("%.1f uart%c %s\n", now_us(p_uart->p_avr), p_uart->name,
               p_uart->line);
        p_uart->len = 0U;
    }
}

static void
uart_byte (struct avr_irq_t * p_irq, uint32_t value, void * p_param)
{
    (void)p_irq;
    uart_watch_t * p_uart = p_param;
    char           ch     = (char)(value & 0xFFU);

    if ('\n' == ch)
    {
        uart_flush(p_uart);
    }
    else if ('\r' != ch)
    {
        p_uart->line[p_uart->len++] = ch;
        if (p_uart->len >= (LINE_MAX - 1U))
        {
            uart_flush(p_uart);
        }
    }
}

static void
usage (void)
{
    fprintf(stderr, "usage: simrun [-m mcu] [-f hz] [-t ms] [-p B7]... [-u 0]... "
                    "firmware.elf\n");
}

int
main (int argc, char * argv[])
{
    const char *  mcu      = "atmega1280";
    uint32_t      freq     = 16000000U;
    uint32_t      time_ms  = 1000U;
    pin_watch_t   pins[MAX_PINS];
    uart_watch_t  uarts[MAX_UARTS];
    size_t        pin_cnt  = 0U;
    size_t        uart_cnt = 0U;
    int           opt      = 0;

    memset(pins, 0, sizeof(pins));
    memset(uarts, 0, sizeof(uarts));

    while ((opt = getopt(argc, argv, "m:f:t:p:u:h")) != -1)
    {
        switch (opt)
        {
            case 'm':
                mcu = optarg;
                break;
            case 'f':
                freq = (uint32_t)strtoul(optarg, NULL, 10);
                break;
            case 't':
                time_ms = (uint32_t)strtoul(optarg, NULL, 10);
                break;
            case 'p':
                if ((pin_cnt >= MAX_PINS) || (strlen(optarg) != 2U) ||
                    (optarg[0] < 'A') || (optarg[0] > 'L') ||
                    (optarg[1] < '0') || (optarg[1] > '7'))
                {
                    fprintf(stderr, "simrun: bad pin '%s' (use e.g. B7)\n", optarg);
                    return 2;
                }
                pins[pin_cnt].port = optarg[0];
                pins[pin_cnt].bit  = (uint8_t)(optarg[1] - '0');
                pins[pin_cnt].last = -1;
                pin_cnt++;
                break;
            case 'u':
                if ((uart_cnt >= MAX_UARTS) || (strlen(optarg) != 1U))
                {
                    fprintf(stderr, "simrun: bad UART '%s' (use e.g. 0)\n", optarg);
                    return 2;
                }
                uarts[uart_cnt].name = optarg[0];
                uart_cnt++;
                break;
            default:
                usage();
                return 2;
        }
    }

    if ((optind != (argc - 1)) || (0U == freq))
    {
        usage();
        return 2;
    }

    elf_firmware_t firmware;
    memset(&firmware, 0, sizeof(firmware));
    if (elf_read_firmware(argv[optind], &firmware) != 0)
    {
        fprintf(stderr, "simrun: cannot read %s\n", argv[optind]);
        return 2;
    }

    avr_t * p_avr = avr_make_mcu_by_name(mcu);
    if (NULL == p_avr)
    {
        fprintf(stderr, "simrun: simavr has no core '%s' (simavr --list-cores)\n",
                mcu);
        return 2;
    }
    avr_init(p_avr);
    firmware.frequency = freq;
    avr_load_firmware(p_avr, &firmware);
    p_avr->frequency = freq;

    for (size_t idx = 0U; idx < pin_cnt; idx++)
    {
        avr_irq_t * p_irq = avr_io_getirq(
            p_avr, AVR_IOCTL_IOPORT_GETIRQ(pins[idx].port), pins[idx].bit);
        if (NULL == p_irq)
        {
            fprintf(stderr, "simrun: %s has no port %c\n", mcu, pins[idx].port);
            return 2;
        }
        pins[idx].p_avr = p_avr;
        avr_irq_register_notify(p_irq, pin_changed, &pins[idx]);
    }

    for (size_t idx = 0U; idx < uart_cnt; idx++)
    {
        uint32_t    flags = 0U;
        avr_irq_t * p_irq = avr_io_getirq(
            p_avr, AVR_IOCTL_UART_GETIRQ(uarts[idx].name), UART_IRQ_OUTPUT);
        if (NULL == p_irq)
        {
            fprintf(stderr, "simrun: %s has no UART%c\n", mcu, uarts[idx].name);
            return 2;
        }
        // We print the lines ourselves; stop simavr printing them too.
        avr_ioctl(p_avr, AVR_IOCTL_UART_GET_FLAGS(uarts[idx].name), &flags);
        flags &= ~(uint32_t)AVR_UART_FLAG_STDIO;
        avr_ioctl(p_avr, AVR_IOCTL_UART_SET_FLAGS(uarts[idx].name), &flags);
        uarts[idx].p_avr = p_avr;
        avr_irq_register_notify(p_irq, uart_byte, &uarts[idx]);
    }

    avr_cycle_count_t limit = (avr_cycle_count_t)freq * time_ms / 1000U;
    int               state = cpu_Running;

    while ((cpu_Done != state) && (cpu_Crashed != state) &&
           (p_avr->cycle < limit))
    {
        state = avr_run(p_avr);
    }

    for (size_t idx = 0U; idx < uart_cnt; idx++)
    {
        uart_flush(&uarts[idx]);
    }

    const char * p_reason = (cpu_Done == state)      ? "done"
                            : (cpu_Crashed == state) ? "crashed"
                                                     : "timeout";
    printf("%.1f end %s\n", now_us(p_avr), p_reason);
    avr_terminate(p_avr);

    return (cpu_Crashed == state) ? 1 : 0;
}

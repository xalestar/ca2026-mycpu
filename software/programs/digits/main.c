// SPDX-License-Identifier: MIT
// Question Q3 of T3: the counters around a function of our own. digit_sum adds
// the digits of a number in a given base, with two divisions in each round of
// its loop. It is measured twice as perf does it: event n on
// mhpmcounter<n + 2>, all counters frozen, zeroed, released and frozen again.
// The second time, the write that freezes them comes one instruction later.
//
// Class privileged: the machine-mode counters and mcountinhibit, MyCPU with
// Zicsr only.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

// Every program is built for every ARCH (also without Zicsr, where this one is
// never run): its CSR instructions are assembled with Zicsr enabled locally.
#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))

#define INHIBIT_ALL 0x7fdu  // CY, IR, HPM3..HPM10

// volatile, so that the compiler does not compute the sum itself
static volatile uint32_t number = 1234567890u, number_base = 10;

__attribute__((noinline, used)) uint32_t digit_sum(uint32_t n, uint32_t base)
{
    uint32_t sum = 0;

    do {
        sum += n % base;
        n /= base;
    } while (n != 0);
    return sum;
}

// Releases the counters, calls digit_sum and runs `end`, which freezes them
// again. One block, so that both measurements hold the same instructions but
// for `end`.
#define MEASURE(n, base, end)                                              \
    ({                                                                     \
        register uint32_t a0_ __asm__("a0") = (n);                         \
        register uint32_t a1_ __asm__("a1") = (base);                      \
        register uint32_t s1_ __asm__("s1") = INHIBIT_ALL;                 \
        __asm__ volatile(                                                  \
            ZICSR_ON                                                       \
            "csrw mcountinhibit, zero\n\tcall digit_sum\n\t" end ZICSR_OFF \
            : "+r"(a0_), "+r"(a1_)                                         \
            : "r"(s1_)                                                     \
            : "ra", "a2", "a3", "a4", "a5", "a6", "a7", "t0", "t1", "t2",  \
              "t3", "t4", "t5", "t6", "memory");                           \
        a0_;                                                               \
    })

static void start(void)
{
    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
}

// Prints the counters and returns whether the partition identity holds.
static int report(const char *name, uint32_t sum)
{
    uint32_t cycles = CSRR(mcycle), instret = CSRR(minstret);
    uint32_t e1 = CSRR(mhpmcounter3), e2 = CSRR(mhpmcounter4);
    uint32_t e3 = CSRR(mhpmcounter5), e4 = CSRR(mhpmcounter6);
    uint32_t e5 = CSRR(mhpmcounter7), e6 = CSRR(mhpmcounter8);
    uint32_t e7 = CSRR(mhpmcounter9), e8 = CSRR(mhpmcounter10);
    int exact = cycles - instret == e1 + e4 + e5 + e6 + e7 + e8;

    printf("%s: digit sum %u, partition %s\n", name, (unsigned) sum,
           exact ? "exact" : "broken");
    printf("perf: %s mcycle %u minstret %u\n", name, (unsigned) cycles,
           (unsigned) instret);
    printf("perf: %s events %u %u %u %u %u %u %u %u\n", name, (unsigned) e1,
           (unsigned) e2, (unsigned) e3, (unsigned) e4, (unsigned) e5,
           (unsigned) e6, (unsigned) e7, (unsigned) e8);
    return exact;
}

int main(void)
{
    uint32_t n = number, base = number_base, sum;
    int exact;

    start();
    sum = MEASURE(n, base, "csrw mcountinhibit, s1\n\tnop");
    exact = report("before", sum);

    start();
    sum = MEASURE(n, base, "nop\n\tcsrw mcountinhibit, s1");
    exact &= report("after", sum);

    CSRW(mcountinhibit, 0);
    return exact ? 0 : 1;
}

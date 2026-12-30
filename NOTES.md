# Nixie clock FPGA code: fixes and optimization notes

Files:

| File | What it is |
|---|---|
| `NixieClockFPGA250Code.vhd` | The design (`NixieClockFPGA250Code`). Synthesize this one. |
| `NixieClockFPGA250Code_tb.vhd` | Self-checking testbench (`NixieClockFPGA250Code_tb`). |
| `run_sim.sh` | Compiles and runs the testbench with GHDL. Exits non-zero on failure. |
| `NixieClockAGL030.vhd` | Top level for the older AGL030 clock (`NixieClockAGL030`). Wraps the design above. |
| `NixieClock_AGL030_io.pdc` | Pin constraints for the AGL030 clock. |
| `AGL030_pin_trace.md` | The AGL030 board's pins, traced by hand from the Rev 4.0 schematic's headers. |

The timer constants are generics whose defaults are the real 10 MHz values;
the testbench overrides them (a "second" is 64 clocks), so there is one source
file for both the FPGA and simulation.

The FPGA is a Microsemi **IGLOO AGL250** (`clock_schematic.pdf`). Being flash
based, it ignores signal initial values (`:= '0'`) at power up, so every
register that matters is cleared by the reset instead.

## Building for the older AGL030 clock

The older clock uses an **AGL030V5-VQG100** (768 tiles). The same design
fits: the AGL250 build used 592 tiles. Its board is routed differently from
Rev 4.0, so it has its own pin file.

In Libero, make a separate project (so the AGL250 project stays as it is):

- Family IGLOO, die **AGL030V5**, package **100 VQFP**, speed STD,
  core voltage 1.5 V.
- Add `NixieClockFPGA250Code.vhd` and `NixieClockAGL030.vhd`; set
  **`NixieClockAGL030`** as the root (top level).
- Import `NixieClock_AGL030_io.pdc` as the I/O constraint file.

The wrapper drops the three test-point outputs, which the old board doesn't
have. The old board feeds the 10 MHz clock to pin 13 without the 249 ohm
series resistor of Rev 4.0; that doesn't matter to the design.

## Running the simulation

```sh
sudo apt-get install ghdl      # or a release from github.com/ghdl/ghdl
./run_sim.sh                   # about 2 minutes; ends with "TESTBENCH PASSED"
./run_sim.sh --wave=wave.ghw   # also dump waveforms for GTKWave
```

The testbench only looks at the tube outputs, which is what a person would see.
It covers:

1. Reset values (00:00:00, 12:00:00 in 12 hour mode, 01-01-00).
2. A full 24 hours in Run mode, with the display checked against the expected
   time **every second**, then the date has moved on by one day.
3. Hold freezes the time.
4. Setting the hours in 24 hour mode, including the "10Hours = 2" case the
   author flagged.
5. Midnight at the end of every kind of month: 31/30-day months, Feb in leap
   and non-leap years (2000, 2023, 2024, 2090, 2096), Dec 31 into a new year,
   and 2099 to 2000.
6. The day carry problem the author flagged (below).
7. 12 hour mode: shows the same time as 24 hour mode, can be used to set the
   time, and is checked at every hour of a full day.
8. The manual reset button, `out_DebouncedTestSw` and the LED blink.

The same testbench run against the **original** code reports 15 failures. The
current design passes, builds as strict VHDL-93 with only standard IEEE
libraries, and GHDL synthesizes it without latches.

## Optimization (second round)

The design was rewritten around the optimization list from the first round.
The ports, the switches and what the clock does are the same, and the
testbench above passes without changes. As an extra check, the previous design
and this one were simulated side by side with the same random switch and
button presses for 300,000 simulated seconds (three random seeds), comparing
every tube every second. They matched everywhere except the one intended
change listed below. (A deliberately broken copy of the new design was caught
straight away, so the comparison does see differences.)

| | Before | After |
|---|---|---|
| Lines of VHDL | 2,136 | 651 |
| 3-input LUTs (estimate) | 539 | 370 |
| Flip-flops (estimate) | 233 | 189 |

The size estimate comes from the open source GHDL + Yosys flow, mapped to
3-input LUTs, which is close to an IGLOO VersaTile. Libero's numbers will
differ, but the trend should hold. The AGL250 has 6,144 VersaTiles, so space
was never tight. The bigger win is that every rule is now in one place.

What changed:

1. **One count-enable chain.** `SecTick -> TenSecTick -> MinTick -> ... ->
   TenYearTick`: each is a one-clock pulse when that digit should advance,
   and each stage is the previous one AND "that digit is at its last value".
   The registered carry flags (`SecsCntrCO_H` and friends) are gone, along
   with the long AND chains that repeated them, so a carry can never go stale.
   That was the class of bug behind the day-carry problem.
2. **One day counter for every month length.** `DaysCounter` was ~500 lines
   of four near-identical copies; `Days` is ~50. The month length comes from
   `LastDayOfMonthBCD`.
3. **No "Hold" branches.** A clocked register keeps its value when it is not
   assigned, so the `X <= X;` branches (some of them unreachable) are gone.
4. **One debouncer** for all ten switches (a `for ... generate`), and a
   **2 flip-flop synchronizer** in front of it, so no logic ever sees a raw,
   asynchronous switch input.
5. **The LED toggles on the 1 Hz tick.** The separate 24-bit LED counter is
   gone. The timers compare with `>=`, so a random power-up value can't make
   a second last 1.7 s. The `g_LED_1HZ` generic went with the counter.
6. **Standard IEEE types only.** `numeric_std` with `unsigned(3 downto 0)`
   digits, so `conv_std_logic_vector(10#9#, 4)` is just `9`.
   `std_logic_arith`/`std_logic_unsigned` (and `-fsynopsys`) are no longer
   needed.
7. **One decoder function** (`to_onehot`) and a single registered stage for
   the tube outputs (it was two), so the cathode drives never glitch.
8. **Commented-out code removed.** It is in the git history.
9. **Tube outputs:** vectors inside the design, but the 54 single-bit
   **ports are unchanged**, so your Libero pin assignments still apply.
   Renaming the ports to vectors would mean redoing the pin constraint file.

**The one change in behaviour:** in a leap-year February, pressing the day
ones button on the 29th now goes to **01**, the same as the last day of every
other month (and Feb 28 in other years). It used to go to 20.

## What was fixed (first round)

These fixes carried over into the rewrite.

### 1. Latch on `out_DebouncedTestSw` ("This one was definately causing a problem!!!!!")

`SetHours_DaysSwDebounce` assigned `out_DebouncedTestSw` in an `else` branch
outside both the reset and the clock edge. That isn't a flip-flop, so
synthesis builds a latch (GHDL: *latch infered for net "out_DebouncedTestSw"*,
and the build stops). All 10 debouncers had that outer `else` ("Makes code
more robust"). Code outside `if reset / elsif rising_edge` never makes a
design more robust and should never be there. The `else` branches are
removed, and `out_DebouncedTestSw` is now a one-line concurrent assignment at
the bottom of the file.

### 2. `std_logic_signed` made every comparison signed ("using >= should be more robust, BUT caused PROBLEMS in several places!")

With `ieee.std_logic_signed`, every `<`, `>=` and so on treats a 4-bit
counter as a signed number, so `"1000"` (8) and `"1001"` (9) are -8 and -7.
`DaysCount >= 9` is therefore true when the day is 3:

```
with std_logic_signed:   3 >= 9 is true
with std_logic_unsigned: 3 >= 9 is false
```

That is why `>=` misbehaved and every comparison ended up as `=` (`--->= NO`).
The first round switched to `std_logic_unsigned`; the rewrite uses
`numeric_std` `unsigned` digits, so `>=` is safe to use. The one
ordering comparison already in the code (`HrsCnt_24HrMode < 2` in the 24 hour
counter) had the same latent bug.

### 3. Day-of-month carry ("Cannot generate a proper Carry Out when setting the Tens Days count!")

`TotalDaysCntrCO_H` means "today is the last day of the month", and the month
counter only advances when it is `'1'` at midnight. It was a register that 70
separate lines in `DaysCounter` had to keep right, and the set-Ten-Days
branches couldn't know the right value. Real failures (all in the testbench):

* Setting **Feb 08 then tens of days** gives Feb 28 with the carry at `'0'`.
  At midnight the date went to **Feb 01**, not Mar 01. This happens in every
  non-leap year if you set the day ones digit first.
* Setting **Jan 30, then the month to April**: April 30 rolled over to
  **April 01**.
* Setting **Jan 31, then the month to February**: the day counted on to
  "**32**" (tube 2 goes blank).
* Non-leap February, tens of days from 19 gave an illegal **Feb 29**.

Fix: the carry is now worked out from the current day and the month length
(`LastDayOfMonthBCD`: 28/29/30/31), so it is always right however the day was
reached. It uses `>=`, so a leftover impossible day (Feb 31 after changing the
month) rolls over to the 1st of the next month at midnight. The non-leap
February tens-of-days step 1 -> 2 now goes to 20, the same as the leap-year
code already did.

### 4. 12 hour and 24 hour modes kept two separate times (not flagged, found by testing)

There were two independent hour counters. Setting the time in 12 hour mode
didn't change the 24 hour count, which is what advances the **date** at
midnight. Setting it in 24 hour mode didn't change the 12 hour display, so
flipping the switch showed a different time. Reset also showed "00" in 12 hour
mode.

Fix: one time of day (the 24 hour counter), which the set buttons change in
either mode. The 12 hour display is converted from it (00 -> 12, 13 -> 01, ...
23 -> 11). Joel's 12 hour counter process (~90 lines) is gone. There is no
AM/PM indicator, so the 24 hour mode is still the sensible one for setting the
time.

### 5. Holding the manual reset button didn't hold the clock in reset (not flagged, found by testing)

The reset button's debouncer was cleared by the reset it produced. Holding the
button gave a string of short reset pulses, and between them every other
debouncer (including Run/Hold) read `'0'`, so the clock ran. You could let go
and see 00:00:01. Now only the power-up reset clears that debouncer, and the
clock stays at zero for as long as the button is held.

### Flagged, checked, and left alone

* **24 hour Set Ten Hours "Told to do 2 different things when 10Hours = 2!"**:
  the code that actually runs is fine. Ten Hours 1 -> 2 clears the ones digit,
  so 23 (and its carry) can only be reached with the ones button, which sets
  the carry. Test 4 covers it.
* **"Why won't the same code here, as below, work?"** (in February
  set-days): the commented-out version's `else` keeps `DaysCount` the same
  instead of adding 1, so the button did nothing on any legal day.
* **Leap year logic ("needs checking for syntax and logic")**: correct for
  2000-2099. The tests cover 2000, 2023, 2024, 2090 and 2096.

### Behaviour worth knowing (not changed)

* Setting the ones of hours at 23 goes to **00**, which also clears the tens.
  Everywhere else the ones button keeps the tens digit (19 -> 10). That's
  harmless, but it's an inconsistency you may want to change.
* An impossible date left over from setting (e.g. Feb 31) is shown until
  midnight, then becomes the 1st of the next month. To correct it at once
  instead, clamp the day whenever the month or year changes.
* Holding a set button steps the digit once per second.

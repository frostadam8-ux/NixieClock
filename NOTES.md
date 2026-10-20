# Nixie clock FPGA code: fixes and optimization notes

Files:

| File | What it is |
|---|---|
| `main` | The design (`NixieClockFPGA250Code`). Synthesize this one. |
| `testbench` | Self-checking testbench (`NixieClockFPGA250Code_tb`). |
| `run_sim.sh` | Compiles and runs the testbench with GHDL. Exits non-zero on failure. |

`main_sim` is gone. The three timer constants are now generics whose defaults
are the real 10 MHz values, and the testbench overrides them (a "second" is 64
clocks). With one source file, a fix can't land in one copy and be missed in
the other.

## Running the simulation

```sh
sudo apt-get install ghdl      # or a release from github.com/ghdl/ghdl
./run_sim.sh                   # about 2.5 minutes; ends with "TESTBENCH PASSED"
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

The same testbench run against the **original** code reports 15 failures. On
the fixed code it reports 0. The fixed design also builds as VHDL-93 with
`-fexplicit` (the way Quartus and ModelSim treat these libraries), and GHDL
synthesizes it without latches.

## What was fixed

Each fix is marked `FIXED:` in `main`.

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
The library is now `std_logic_unsigned`, and `>=` is safe to use. The one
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

## Where to optimize

Rough order, biggest win first. The testbench checks behaviour, not structure,
so run `./run_sim.sh` after each change and it will catch any regression.

1. **`DaysCounter` is ~500 lines; it can be ~40.** It is four near-identical
   copies (non-leap Feb, leap Feb, 30-day, 31-day) that differ only in the
   last day. `LastDayOfMonthBCD` now holds that number, so one copy can do all
   four: in Run, `if TotalDaysCntrCO_H = '1' then day := 01 elsif ones = 9
   then ...`. Setting works the same way, compared against
   `LastDayOfMonthBCD`. The same applies, on a smaller scale, to the hours
   and months counters.

2. **Delete every "Hold" branch.** A clocked register already keeps its value
   when it isn't assigned, so `X <= X;` branches do nothing. Several are
   unreachable anyway: "Hold Ten Hours", "Hold Ten Days" (x4) and "Hold Ten
   Months" repeat the exact condition of the "Hold" branch just above them.
   The inner `else` blocks in the debouncers (`Sample1 <= Sample1;` ...) are
   no-ops too.

3. **Make every carry flag combinational, like the day carry now is.**
   `SecsCntrCO_H` is just `SecondsCount = 9`, `MinsCntrCO_H` is
   `MinutesCount = 9`, and so on. As registers, every branch has to keep them
   right, and that is the class of bug in fix 3. Better still, build one
   enable chain:

   ```vhdl
   SecTick  <= r_TMR_1HZ and not DebouncedRunorHoldTime_H;
   MinTick  <= SecTick  when SecondsCount = 9 and TenSecondsCount = 5 else '0';
   HourTick <= MinTick  when MinutesCount = 9 and TenMinutesCount = 5 else '0';
   DayTick  <= HourTick when TenHrsCnt_24HrMode = 2 and HrsCnt_24HrMode = 3 else '0';
   ```

   Then each counter tests one signal instead of AND-ing up to eight
   (`TenMinsCntrCO_H and MinsCntrCO_H and TenSecsCntrCO_H and ...`).

4. **One debouncer instead of ten.** The 10 debounce processes (~250 lines) are
   identical apart from names. Write it once, as a small entity or a
   `for ... generate` over a `std_logic_vector` of the switches.

   While you're there, **add a 2-flop synchronizer**: the raw, asynchronous
   switch input goes straight into logic (`... and (SetHours_Days_H)`), which
   can go metastable. Sample it through two flip-flops first, and use the
   synchronized copy everywhere.

5. **The LED blink timer duplicates the 1 Hz timer.** `p_TMR_1HZ` and
   `p_Blink_LED` are both 24-bit counters to 10,000,000 that run in lock step.
   Toggle `r_Blink_1HZ` whenever `r_TMR_1HZ = '1'` and drop `r_LED_1HZ`: that
   saves 24 flip-flops and a comparator.

6. **Use standard IEEE types.** `std_logic_arith`/`std_logic_unsigned` are old
   Synopsys packages, not IEEE standard, and the file also pulls in
   `numeric_std`, which declares the same type names. Pick `numeric_std` only:
   store digits as `unsigned(3 downto 0)` (or `natural range 0 to 9`), so
   `conv_std_logic_vector(10#9#, 4)` becomes just `9`. Most of the file's
   length is those calls.

7. **One decoder function.** The six 10-bit decoders and eight mux processes
   could be one `function to_onehot(d : unsigned) return std_logic_vector` and
   a few lines of muxing. The extra two register stages (mux, then decoder)
   add 200 ns of latency, which is invisible, so registering them is optional.

8. **Remove commented-out code.** The unused 10 Hz/4 Hz/0.5 Hz timers, Brent's
   debouncer and the old Test processes are in git history if you want them.

9. **Tube outputs as vectors** (`Tube2 : out std_logic_vector(9 downto 0)`)
   instead of 54 single-bit ports. That means updating the pin assignments, so
   it is the least urgent.

10. **Give the files `.vhd` extensions** (e.g. `NixieClockFPGA250Code.vhd`,
    `NixieClockFPGA250Code_tb.vhd`); most tools pick the language from the
    extension. `run_sim.sh` copies them to `.vhd` names for now.

For a sense of size: once 1-3 are done, the counters (seconds through years)
should fit in about 200 lines, compared with ~1100 now, and that is where
every bug so far has been.

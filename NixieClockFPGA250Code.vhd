--------------------------------------------------------------------------------
-- NixieClockFPGA250Code.vhd
--
-- Nixie tube clock for the Microsemi IGLOO AGL250V5-VQG100I with a 10 MHz
-- oscillator (see clock_schematic.pdf). Six tubes show HH:MM:SS in time mode
-- and DD-MM-YY in date mode, with a 12/24 hour switch, a Run/Hold switch and
-- set buttons for each digit.
--
-- Based on Jeff Blakeley's original code (with contributions from Joel, Jason,
-- Brent and James); the git history has the original version. This version
-- keeps the same ports, switches and behaviour but is written with each
-- function in one place:
--   * one debouncer for all ten switches, with a 2 flip-flop synchronizer
--   * one count-enable chain: second -> minute -> hour -> day -> month -> year
--   * carries ("this digit is about to roll over") worked out from the
--     counts, never stored, so they can't go stale
--   * one day-of-month counter for all month lengths
--   * one digit-to-tube decoder function
-- NOTES.md lists the changes and the reasons for them.
--
-- IGLOO note: flash FPGAs ignore signal initial values (":= '0'") at power up,
-- so every register that matters is cleared by MasterReset_H instead.
--
-- Simulation: the timer constants are generics. Their defaults are the real
-- 10 MHz values, so synthesize this file as-is; the testbench overrides them
-- so a "second" is 64 clocks. Run ./run_sim.sh to check the design.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity NixieClockFPGA250Code is
  generic (
    g_CNT_500Hz : natural := 20000;      --Clocks per debounce sample (2 ms)
    g_CNT_1HZ   : natural := 10000000    --Clocks per second
  );
  port (
    SysClk              : in  std_logic;  --10 MHz
    PowerUpReset_L       : in  std_logic;  --From the power supervisor chip
    ManualReset_H        : in  std_logic;
    RunorHoldTime_H      : in  std_logic;  --'1' = Hold (set buttons work)
    TimeorDateMode_H     : in  std_logic;  --'1' = Date
    Mode12or24Hour_H     : in  std_logic;  --'1' = 24 hour
    SetSecs_Yrs_H        : in  std_logic;
    Set10Secs_Yrs_H      : in  std_logic;
    SetMins_Mnths_H      : in  std_logic;
    Set10Mins_Mnths_H    : in  std_logic;
    SetHours_Days_H      : in  std_logic;
    Set10Hrs_Days_H      : in  std_logic;
    out_r_TMR_500Hz      : out std_logic;  --Debounce sample pulse (test point)
    out_r_TMR_1HZ        : out std_logic;  --One clock pulse per second
    out_led_drive        : out std_logic;  --1 second on, 1 second off
    out_DebouncedTestSw  : out std_logic;  --Debounced SetHours_Days button
    Tube1Digit0          : out std_logic;
    Tube1Digit1          : out std_logic;
    Tube1Digit2          : out std_logic;
    Tube1Digit3          : out std_logic;
    Tube2Digit0          : out std_logic;
    Tube2Digit1          : out std_logic;
    Tube2Digit2          : out std_logic;
    Tube2Digit3          : out std_logic;
    Tube2Digit4          : out std_logic;
    Tube2Digit5          : out std_logic;
    Tube2Digit6          : out std_logic;
    Tube2Digit7          : out std_logic;
    Tube2Digit8          : out std_logic;
    Tube2Digit9          : out std_logic;
    Tube3Digit0          : out std_logic;
    Tube3Digit1          : out std_logic;
    Tube3Digit2          : out std_logic;
    Tube3Digit3          : out std_logic;
    Tube3Digit4          : out std_logic;
    Tube3Digit5          : out std_logic;
    Tube4Digit0          : out std_logic;
    Tube4Digit1          : out std_logic;
    Tube4Digit2          : out std_logic;
    Tube4Digit3          : out std_logic;
    Tube4Digit4          : out std_logic;
    Tube4Digit5          : out std_logic;
    Tube4Digit6          : out std_logic;
    Tube4Digit7          : out std_logic;
    Tube4Digit8          : out std_logic;
    Tube4Digit9          : out std_logic;
    Tube5Digit0          : out std_logic;
    Tube5Digit1          : out std_logic;
    Tube5Digit2          : out std_logic;
    Tube5Digit3          : out std_logic;
    Tube5Digit4          : out std_logic;
    Tube5Digit5          : out std_logic;
    Tube5Digit6          : out std_logic;
    Tube5Digit7          : out std_logic;
    Tube5Digit8          : out std_logic;
    Tube5Digit9          : out std_logic;
    Tube6Digit0          : out std_logic;
    Tube6Digit1          : out std_logic;
    Tube6Digit2          : out std_logic;
    Tube6Digit3          : out std_logic;
    Tube6Digit4          : out std_logic;
    Tube6Digit5          : out std_logic;
    Tube6Digit6          : out std_logic;
    Tube6Digit7          : out std_logic;
    Tube6Digit8          : out std_logic;
    Tube6Digit9          : out std_logic
  );
end NixieClockFPGA250Code;

architecture rtl of NixieClockFPGA250Code is

  --One BCD digit (0-9)
  subtype t_Digit is unsigned(3 downto 0);

  --Which cathode of a tube to light: bit N lights digit N, one bit at a time.
  --Anything that is not 0-9 lights nothing.
  function to_onehot(d : t_Digit) return std_logic_vector is
    variable v : std_logic_vector(9 downto 0) := (others => '0');
  begin
    if d <= 9 then
      v(to_integer(d)) := '1';
    end if;
    return v;
  end function;

  ------------------------------------------------------------------ Timers
  signal r_CNT_500HZ : natural range 0 to g_CNT_500Hz - 1 := 0;
  signal r_CNT_1HZ   : natural range 0 to g_CNT_1HZ - 1   := 0;
  signal r_TMR_500HZ : std_logic := '0';   --One clock pulse every 2 ms
  signal r_TMR_1HZ   : std_logic := '0';   --One clock pulse every second
  signal r_Blink_1HZ : std_logic := '0';   --Toggles every second (LED)

  ------------------------------------------------------------------ Switches
  --All ten switches go through the same debouncer, one bit each
  constant SW_MODE12OR24 : natural := 0;
  constant SW_TIMEORDATE : natural := 1;
  constant SW_RUNORHOLD  : natural := 2;
  constant SW_SECS_YRS   : natural := 3;
  constant SW_10SECS_YRS : natural := 4;
  constant SW_MINS_MNTHS : natural := 5;
  constant SW_10MINS_MNTHS : natural := 6;
  constant SW_HOURS_DAYS : natural := 7;
  constant SW_10HRS_DAYS : natural := 8;
  constant SW_MANUALRESET : natural := 9;

  signal RawSwitches_H : std_logic_vector(9 downto 0);
  signal Sync1Switches_H, Sync2Switches_H : std_logic_vector(9 downto 0) := (others => '0');
  signal Sample1Switches_H, Sample2Switches_H : std_logic_vector(9 downto 0) := (others => '0');
  signal DebouncedSwitches_H : std_logic_vector(9 downto 0) := (others => '0');
  signal SwitchReset_H : std_logic_vector(9 downto 0);

  signal Debounced24HourMode_H : std_logic;   --'1' = 24 hour, '0' = 12 hour
  signal DebouncedDateMode_H   : std_logic;   --'1' = date, '0' = time
  signal DebouncedHold_H       : std_logic;   --'1' = hold (set), '0' = run

  ------------------------------------------------------------------ Reset
  signal MasterReset_H         : std_logic := '1';
  signal CombinedResetSignal_H : std_logic;
  signal D1Reset_L             : std_logic := '0';

  ------------------------------------------------------------------ Time and date
  signal SecondsCount, TenSecondsCount : t_Digit := (others => '0');
  signal MinutesCount, TenMinutesCount : t_Digit := (others => '0');
  signal HoursCount, TenHoursCount     : t_Digit := (others => '0');  --00-23
  signal DaysCount, TenDaysCount       : t_Digit := (others => '0');
  signal MonthsCount, TenMonthsCount   : t_Digit := (others => '0');
  signal YearsCount, TenYearsCount     : t_Digit := (others => '0');

  --Count enables. Each is a one clock pulse when that digit should advance.
  --Run mode: a carry chain, each stage enabled by the one before it at its
  --last value (59 seconds -> next minute, and so on).
  signal SecTick, TenSecTick, MinTick, TenMinTick, HourTick : std_logic;
  signal DayTick, MonthTick, YearTick, TenYearTick          : std_logic;
  --Hold mode: once a second, step the digit whose set button is held
  signal SetTimeTick, SetDateTick : std_logic;

  signal LeapYear_H        : std_logic;
  signal LastDayOfMonthBCD : unsigned(7 downto 0);  --x"28" .. x"31"
  signal LastDayOfMonth_H  : std_logic;            --today is the last day

  --12 hour mode display of the hours (from the 24 hour count)
  signal Hours12Count, TenHours12Count : t_Digit;

  ------------------------------------------------------------------ Display
  --What each tube shows, before decoding
  signal Tube1Count, Tube2Count, Tube3Count : t_Digit;
  signal Tube4Count, Tube5Count, Tube6Count : t_Digit;
  --Decoded cathode drives, registered so the outputs never glitch
  signal Tube1, Tube2, Tube3, Tube4, Tube5, Tube6 : std_logic_vector(9 downto 0) :=
    (others => '0');

begin

  --------------------------------------------------------------------------
  -- Reset
  --------------------------------------------------------------------------
  --The debounced manual reset button and the power-up reset from the
  --supervisor chip go through a dual rank synchronizer: the reset turns on
  --at once and turns off in step with the clock.
  CombinedResetSignal_H <= DebouncedSwitches_H(SW_MANUALRESET) or (not PowerUpReset_L);

  ResetSynchronizer: process (CombinedResetSignal_H, SysClk) is
  begin
    if (CombinedResetSignal_H = '1') then
      D1Reset_L <= '0';
      MasterReset_H <= '1';
    elsif rising_edge(SysClk) then
      D1Reset_L <= '1';
      MasterReset_H <= not D1Reset_L;
    end if;
  end process ResetSynchronizer;

  --------------------------------------------------------------------------
  -- Timers
  --------------------------------------------------------------------------
  --Not reset, so the 1 second ticks keep going while the reset button is held.
  --">=" (not "=") so a random power-up value can't make a counter run long.
  Timers: process (SysClk) is
  begin
    if rising_edge(SysClk) then
      r_TMR_500HZ <= '0';
      if (r_CNT_500HZ >= g_CNT_500Hz - 1) then
        r_CNT_500HZ <= 0;
        r_TMR_500HZ <= '1';
      else
        r_CNT_500HZ <= r_CNT_500HZ + 1;
      end if;

      r_TMR_1HZ <= '0';
      if (r_CNT_1HZ >= g_CNT_1HZ - 1) then
        r_CNT_1HZ <= 0;
        r_TMR_1HZ <= '1';
        r_Blink_1HZ <= not r_Blink_1HZ;  --LED: 1 second on, 1 second off
      else
        r_CNT_1HZ <= r_CNT_1HZ + 1;
      end if;
    end if;
  end process Timers;

  --------------------------------------------------------------------------
  -- Switch debouncer (Jason's method), for all ten switches at once
  --------------------------------------------------------------------------
  RawSwitches_H <= (SW_MODE12OR24   => Mode12or24Hour_H,
                    SW_TIMEORDATE   => TimeorDateMode_H,
                    SW_RUNORHOLD    => RunorHoldTime_H,
                    SW_SECS_YRS     => SetSecs_Yrs_H,
                    SW_10SECS_YRS   => Set10Secs_Yrs_H,
                    SW_MINS_MNTHS   => SetMins_Mnths_H,
                    SW_10MINS_MNTHS => Set10Mins_Mnths_H,
                    SW_HOURS_DAYS   => SetHours_Days_H,
                    SW_10HRS_DAYS   => Set10Hrs_Days_H,
                    SW_MANUALRESET  => ManualReset_H);

  --The switches can change at any moment, so pass them through two flip-flops
  --before any logic sees them (a flip-flop that samples a changing input can
  --go metastable; the second one gives it a whole clock to settle).
  SwitchSynchronizer: process (SysClk) is
  begin
    if rising_edge(SysClk) then
      Sync1Switches_H <= RawSwitches_H;
      Sync2Switches_H <= Sync1Switches_H;
    end if;
  end process SwitchSynchronizer;

  --Every 2 ms, take a sample. A switch counts as on once three samples in a
  --row (4-6 ms) are on, and as off as soon as one sample is off.
  --The manual reset button's debouncer is only cleared by the power-up reset:
  --if the reset it causes cleared it too, holding the button would give a
  --string of short reset pulses instead of a steady reset.
  SwitchReset_H <= (SW_MANUALRESET => not PowerUpReset_L, others => MasterReset_H);

  SwitchDebouncers: for i in RawSwitches_H'range generate
    SwitchDebouncer: process (SysClk, SwitchReset_H(i)) is
    begin
      if (SwitchReset_H(i) = '1') then
        Sample1Switches_H(i) <= '0';
        Sample2Switches_H(i) <= '0';
        DebouncedSwitches_H(i) <= '0';
      elsif rising_edge(SysClk) then
        if (r_TMR_500HZ = '1') then
          Sample1Switches_H(i) <= Sync2Switches_H(i);
          Sample2Switches_H(i) <= Sample1Switches_H(i);
          DebouncedSwitches_H(i) <= Sync2Switches_H(i) and Sample1Switches_H(i) and
                                    Sample2Switches_H(i);
        end if;
      end if;
    end process SwitchDebouncer;
  end generate SwitchDebouncers;

  Debounced24HourMode_H <= DebouncedSwitches_H(SW_MODE12OR24);
  DebouncedDateMode_H   <= DebouncedSwitches_H(SW_TIMEORDATE);
  DebouncedHold_H       <= DebouncedSwitches_H(SW_RUNORHOLD);

  --------------------------------------------------------------------------
  -- Count enables
  --------------------------------------------------------------------------
  --Run: the carry chain. Each digit advances when everything to its right is
  --at its last value (e.g. the minutes advance at xx:59).
  SecTick     <= r_TMR_1HZ and not DebouncedHold_H;
  TenSecTick  <= SecTick     when (SecondsCount = 9)    else '0';
  MinTick     <= TenSecTick  when (TenSecondsCount = 5) else '0';
  TenMinTick  <= MinTick     when (MinutesCount = 9)    else '0';
  HourTick    <= TenMinTick  when (TenMinutesCount = 5) else '0';
  DayTick     <= HourTick    when (TenHoursCount = 2) and (HoursCount = 3) else '0';
  MonthTick   <= DayTick     when (LastDayOfMonth_H = '1') else '0';
  YearTick    <= MonthTick   when (TenMonthsCount = 1) and (MonthsCount = 2) else '0';
  TenYearTick <= YearTick    when (YearsCount = 9)      else '0';

  --Hold: the set buttons step their digit once a second while held. The same
  --six buttons set the time in time mode and the date in date mode.
  SetTimeTick <= r_TMR_1HZ and DebouncedHold_H and not DebouncedDateMode_H;
  SetDateTick <= r_TMR_1HZ and DebouncedHold_H and DebouncedDateMode_H;

  --------------------------------------------------------------------------
  -- Calendar facts
  --------------------------------------------------------------------------
  --Leap years in 2000-2099: every year divisible by 4. With two BCD digits
  --that is an even tens digit with 0, 4 or 8, or an odd tens digit with 2 or 6.
  LeapYear_H <= '1' when ((TenYearsCount(0) = '0') and
                          ((YearsCount = 0) or (YearsCount = 4) or (YearsCount = 8))) or
                         ((TenYearsCount(0) = '1') and
                          ((YearsCount = 2) or (YearsCount = 6)))
                else '0';

  --Thirty days hath September, April, June and November...
  LastDayOfMonthBCD <= x"29" when (TenMonthsCount = 0) and (MonthsCount = 2) and (LeapYear_H = '1') else
                       x"28" when (TenMonthsCount = 0) and (MonthsCount = 2) else
                       x"30" when ((TenMonthsCount = 0) and ((MonthsCount = 4) or
                                   (MonthsCount = 6) or (MonthsCount = 9))) or
                                  ((TenMonthsCount = 1) and (MonthsCount = 1)) else
                       x"31";

  --">=" so an impossible day left over from setting the date (e.g. the 31st,
  --then the month set to April) still moves on to the 1st of the next month.
  LastDayOfMonth_H <= '1' when (TenDaysCount & DaysCount) >= LastDayOfMonthBCD else '0';

  --------------------------------------------------------------------------
  -- Seconds and minutes
  --------------------------------------------------------------------------
  --Run: 00-59 with carries. Hold: each set button steps its own digit and
  --leaves the other alone (ones 0-9, tens 0-5).
  SecondsAndMinutes: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      SecondsCount    <= (others => '0');
      TenSecondsCount <= (others => '0');
      MinutesCount    <= (others => '0');
      TenMinutesCount <= (others => '0');
    elsif rising_edge(SysClk) then
      if (SecTick = '1') or
         ((SetTimeTick = '1') and (DebouncedSwitches_H(SW_SECS_YRS) = '1')) then
        if (SecondsCount = 9) then
          SecondsCount <= (others => '0');
        else
          SecondsCount <= SecondsCount + 1;
        end if;
      end if;

      if (TenSecTick = '1') or
         ((SetTimeTick = '1') and (DebouncedSwitches_H(SW_10SECS_YRS) = '1')) then
        if (TenSecondsCount = 5) then
          TenSecondsCount <= (others => '0');
        else
          TenSecondsCount <= TenSecondsCount + 1;
        end if;
      end if;

      if (MinTick = '1') or
         ((SetTimeTick = '1') and (DebouncedSwitches_H(SW_MINS_MNTHS) = '1')) then
        if (MinutesCount = 9) then
          MinutesCount <= (others => '0');
        else
          MinutesCount <= MinutesCount + 1;
        end if;
      end if;

      if (TenMinTick = '1') or
         ((SetTimeTick = '1') and (DebouncedSwitches_H(SW_10MINS_MNTHS) = '1')) then
        if (TenMinutesCount = 5) then
          TenMinutesCount <= (others => '0');
        else
          TenMinutesCount <= TenMinutesCount + 1;
        end if;
      end if;
    end if;
  end process SecondsAndMinutes;

  --------------------------------------------------------------------------
  -- Hours (always kept as 00-23; 12 hour mode is only a display format)
  --------------------------------------------------------------------------
  --Hold, ones button: steps the ones digit (09 -> 00, 19 -> 10, 23 -> 00).
  --Hold, tens button: 0x -> 10 -> 20 -> 00 (clears the ones digit).
  --Pressing both buttons does nothing.
  Hours: process (SysClk, MasterReset_H) is
    variable SetOnes, SetTens : boolean;
  begin
    if (MasterReset_H = '1') then
      HoursCount    <= (others => '0');
      TenHoursCount <= (others => '0');
    elsif rising_edge(SysClk) then
      SetOnes := (SetTimeTick = '1') and (DebouncedSwitches_H(SW_HOURS_DAYS) = '1') and
                 (DebouncedSwitches_H(SW_10HRS_DAYS) = '0');
      SetTens := (SetTimeTick = '1') and (DebouncedSwitches_H(SW_10HRS_DAYS) = '1') and
                 (DebouncedSwitches_H(SW_HOURS_DAYS) = '0');

      if (HourTick = '1') or SetOnes then
        if (TenHoursCount = 2) and (HoursCount = 3) then  --23 -> 00
          HoursCount    <= (others => '0');
          TenHoursCount <= (others => '0');
        elsif (HoursCount = 9) then
          HoursCount <= (others => '0');
          if (HourTick = '1') then                         --09 -> 10, 19 -> 20
            TenHoursCount <= TenHoursCount + 1;
          end if;
        else
          HoursCount <= HoursCount + 1;
        end if;
      elsif SetTens then
        HoursCount <= (others => '0');
        if (TenHoursCount >= 2) then
          TenHoursCount <= (others => '0');
        else
          TenHoursCount <= TenHoursCount + 1;
        end if;
      end if;
    end if;
  end process Hours;

  --12 hour display: 00 -> 12, 01-12 the same, 13-23 -> 01-11.
  --(There is no AM/PM indicator, so set the time in 24 hour mode.)
  TwelveHourDisplay: process (TenHoursCount, HoursCount) is
  begin
    if (TenHoursCount = 0) and (HoursCount = 0) then           --00 -> 12
      TenHours12Count <= to_unsigned(1, 4);
      Hours12Count    <= to_unsigned(2, 4);
    elsif (TenHoursCount = 0) or
          ((TenHoursCount = 1) and (HoursCount <= 2)) then     --01-12 the same
      TenHours12Count <= TenHoursCount;
      Hours12Count    <= HoursCount;
    elsif (TenHoursCount = 1) then                             --13-19 -> 01-07
      TenHours12Count <= to_unsigned(0, 4);
      Hours12Count    <= HoursCount - 2;
    elsif (HoursCount <= 1) then                               --20-21 -> 08-09
      TenHours12Count <= to_unsigned(0, 4);
      Hours12Count    <= HoursCount + 8;
    else                                                       --22-23 -> 10-11
      TenHours12Count <= to_unsigned(1, 4);
      Hours12Count    <= HoursCount - 2;
    end if;
  end process TwelveHourDisplay;

  --------------------------------------------------------------------------
  -- Days
  --------------------------------------------------------------------------
  --Run: at the end of the month (LastDayOfMonth_H) go back to the 1st.
  --Hold, ones button: the last day of the month -> 01, otherwise steps the
  --ones digit (09 -> 01, as there is no day 00; 19 -> 10; 29 -> 20).
  --Hold, tens button: 0x -> 1x, then 1x -> 2x (20 in February), then
  --2x -> 30 (01 in February), then 3x -> 01.
  --Pressing both buttons does nothing.
  Days: process (SysClk, MasterReset_H) is
    variable SetOnes, SetTens : boolean;
    variable February : boolean;
  begin
    if (MasterReset_H = '1') then
      DaysCount    <= to_unsigned(1, 4);
      TenDaysCount <= (others => '0');
    elsif rising_edge(SysClk) then
      SetOnes := (SetDateTick = '1') and (DebouncedSwitches_H(SW_HOURS_DAYS) = '1') and
                 (DebouncedSwitches_H(SW_10HRS_DAYS) = '0');
      SetTens := (SetDateTick = '1') and (DebouncedSwitches_H(SW_10HRS_DAYS) = '1') and
                 (DebouncedSwitches_H(SW_HOURS_DAYS) = '0');
      February := (TenMonthsCount = 0) and (MonthsCount = 2);

      if (DayTick = '1') or SetOnes then
        if (LastDayOfMonth_H = '1') then                   --last day -> 01
          DaysCount    <= to_unsigned(1, 4);
          TenDaysCount <= (others => '0');
        elsif (DaysCount = 9) then
          if (DayTick = '1') then                          --09 -> 10 ...
            DaysCount    <= (others => '0');
            TenDaysCount <= TenDaysCount + 1;
          elsif (TenDaysCount = 0) then                    --set: 09 -> 01
            DaysCount <= to_unsigned(1, 4);
          else                                             --set: 19 -> 10 ...
            DaysCount <= (others => '0');
          end if;
        else
          DaysCount <= DaysCount + 1;
        end if;
      elsif SetTens then
        if (TenDaysCount = 0) then                         --0x -> 1x
          TenDaysCount <= to_unsigned(1, 4);
        elsif (TenDaysCount = 1) then                      --1x -> 2x (Feb: 20)
          TenDaysCount <= to_unsigned(2, 4);
          if February then
            DaysCount <= (others => '0');
          end if;
        elsif (TenDaysCount = 2) and not February then     --2x -> 30
          TenDaysCount <= to_unsigned(3, 4);
          DaysCount    <= (others => '0');
        else                                               --3x (or Feb 2x) -> 01
          TenDaysCount <= (others => '0');
          DaysCount    <= to_unsigned(1, 4);
        end if;
      end if;
    end if;
  end process Days;

  --------------------------------------------------------------------------
  -- Months
  --------------------------------------------------------------------------
  --Run: 01-12, then back to 01.
  --Hold, ones button: steps the ones digit (09 -> 01, 12 -> 10).
  --Hold, tens button: 0x -> 10, 1x -> 01.
  --Pressing both buttons does nothing.
  Months: process (SysClk, MasterReset_H) is
    variable SetOnes, SetTens : boolean;
  begin
    if (MasterReset_H = '1') then
      MonthsCount    <= to_unsigned(1, 4);
      TenMonthsCount <= (others => '0');
    elsif rising_edge(SysClk) then
      SetOnes := (SetDateTick = '1') and (DebouncedSwitches_H(SW_MINS_MNTHS) = '1') and
                 (DebouncedSwitches_H(SW_10MINS_MNTHS) = '0');
      SetTens := (SetDateTick = '1') and (DebouncedSwitches_H(SW_10MINS_MNTHS) = '1') and
                 (DebouncedSwitches_H(SW_MINS_MNTHS) = '0');

      if (MonthTick = '1') or SetOnes then
        if (TenMonthsCount = 1) and (MonthsCount = 2) then
          if (MonthTick = '1') then                        --12 -> 01
            TenMonthsCount <= (others => '0');
            MonthsCount    <= to_unsigned(1, 4);
          else                                             --set: 12 -> 10
            MonthsCount <= (others => '0');
          end if;
        elsif (MonthsCount = 9) then
          if (MonthTick = '1') then                        --09 -> 10
            TenMonthsCount <= to_unsigned(1, 4);
            MonthsCount    <= (others => '0');
          else                                             --set: 09 -> 01
            MonthsCount <= to_unsigned(1, 4);
          end if;
        else
          MonthsCount <= MonthsCount + 1;
        end if;
      elsif SetTens then
        if (TenMonthsCount = 0) then                       --0x -> 10
          TenMonthsCount <= to_unsigned(1, 4);
          MonthsCount    <= (others => '0');
        else                                               --1x -> 01
          TenMonthsCount <= (others => '0');
          MonthsCount    <= to_unsigned(1, 4);
        end if;
      end if;
    end if;
  end process Months;

  --------------------------------------------------------------------------
  -- Years (00-99, i.e. 2000-2099)
  --------------------------------------------------------------------------
  --Hold: each set button steps its own digit 0-9 and leaves the other alone.
  Years: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      YearsCount    <= (others => '0');
      TenYearsCount <= (others => '0');
    elsif rising_edge(SysClk) then
      if (YearTick = '1') or
         ((SetDateTick = '1') and (DebouncedSwitches_H(SW_SECS_YRS) = '1')) then
        if (YearsCount = 9) then
          YearsCount <= (others => '0');
        else
          YearsCount <= YearsCount + 1;
        end if;
      end if;

      if (TenYearTick = '1') or
         ((SetDateTick = '1') and (DebouncedSwitches_H(SW_10SECS_YRS) = '1')) then
        if (TenYearsCount = 9) then
          TenYearsCount <= (others => '0');
        else
          TenYearsCount <= TenYearsCount + 1;
        end if;
      end if;
    end if;
  end process Years;

  --------------------------------------------------------------------------
  -- Display
  --------------------------------------------------------------------------
  --          Tube 1/2       Tube 3/4      Tube 5/6
  --  time:   hours          minutes       seconds
  --  date:   day of month   month         year
  Tube1Count <= TenDaysCount    when (DebouncedDateMode_H = '1') else
                TenHoursCount   when (Debounced24HourMode_H = '1') else
                TenHours12Count;
  Tube2Count <= DaysCount       when (DebouncedDateMode_H = '1') else
                HoursCount      when (Debounced24HourMode_H = '1') else
                Hours12Count;
  Tube3Count <= TenMonthsCount  when (DebouncedDateMode_H = '1') else TenMinutesCount;
  Tube4Count <= MonthsCount     when (DebouncedDateMode_H = '1') else MinutesCount;
  Tube5Count <= TenYearsCount   when (DebouncedDateMode_H = '1') else TenSecondsCount;
  Tube6Count <= YearsCount      when (DebouncedDateMode_H = '1') else SecondsCount;

  TubeDecoders: process (SysClk) is
  begin
    if rising_edge(SysClk) then
      Tube1 <= to_onehot(Tube1Count);
      Tube2 <= to_onehot(Tube2Count);
      Tube3 <= to_onehot(Tube3Count);
      Tube4 <= to_onehot(Tube4Count);
      Tube5 <= to_onehot(Tube5Count);
      Tube6 <= to_onehot(Tube6Count);
    end if;
  end process TubeDecoders;

  --Tubes 1 and 3 only have the digits they can ever show (0-3 and 0-5)
  Tube1Digit0 <= Tube1(0); Tube1Digit1 <= Tube1(1); Tube1Digit2 <= Tube1(2);
  Tube1Digit3 <= Tube1(3);

  Tube2Digit0 <= Tube2(0); Tube2Digit1 <= Tube2(1); Tube2Digit2 <= Tube2(2);
  Tube2Digit3 <= Tube2(3); Tube2Digit4 <= Tube2(4); Tube2Digit5 <= Tube2(5);
  Tube2Digit6 <= Tube2(6); Tube2Digit7 <= Tube2(7); Tube2Digit8 <= Tube2(8);
  Tube2Digit9 <= Tube2(9);

  Tube3Digit0 <= Tube3(0); Tube3Digit1 <= Tube3(1); Tube3Digit2 <= Tube3(2);
  Tube3Digit3 <= Tube3(3); Tube3Digit4 <= Tube3(4); Tube3Digit5 <= Tube3(5);

  Tube4Digit0 <= Tube4(0); Tube4Digit1 <= Tube4(1); Tube4Digit2 <= Tube4(2);
  Tube4Digit3 <= Tube4(3); Tube4Digit4 <= Tube4(4); Tube4Digit5 <= Tube4(5);
  Tube4Digit6 <= Tube4(6); Tube4Digit7 <= Tube4(7); Tube4Digit8 <= Tube4(8);
  Tube4Digit9 <= Tube4(9);

  Tube5Digit0 <= Tube5(0); Tube5Digit1 <= Tube5(1); Tube5Digit2 <= Tube5(2);
  Tube5Digit3 <= Tube5(3); Tube5Digit4 <= Tube5(4); Tube5Digit5 <= Tube5(5);
  Tube5Digit6 <= Tube5(6); Tube5Digit7 <= Tube5(7); Tube5Digit8 <= Tube5(8);
  Tube5Digit9 <= Tube5(9);

  Tube6Digit0 <= Tube6(0); Tube6Digit1 <= Tube6(1); Tube6Digit2 <= Tube6(2);
  Tube6Digit3 <= Tube6(3); Tube6Digit4 <= Tube6(4); Tube6Digit5 <= Tube6(5);
  Tube6Digit6 <= Tube6(6); Tube6Digit7 <= Tube6(7); Tube6Digit8 <= Tube6(8);
  Tube6Digit9 <= Tube6(9);

  --------------------------------------------------------------------------
  -- Other outputs
  --------------------------------------------------------------------------
  out_r_TMR_500HZ     <= r_TMR_500HZ;
  out_r_TMR_1HZ       <= r_TMR_1HZ;
  out_led_drive       <= r_Blink_1HZ;
  out_DebouncedTestSw <= DebouncedSwitches_H(SW_HOURS_DAYS);

end rtl;

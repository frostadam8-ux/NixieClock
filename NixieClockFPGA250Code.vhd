--------------------------------------------------------------------------------
-- NixieClockFPGA250Code.vhd
--
-- Digital transcription of the printed/scanned source (fpga_code_compressed.pdf),
-- with the problems the original author flagged in their comments fixed.
-- Every fix is marked with a "FIXED:" comment; see NOTES.md for the list, and
-- for ideas on simplifying/optimizing the code.
--
-- Simulation: the timer constants are now generics (g_CNT_500Hz, g_CNT_1HZ,
-- g_LED_1HZ). Their defaults are the real 10 MHz values, so synthesize this
-- file as-is; the testbench overrides them so a "second" is 64 clocks.
-- Run ./run_sim.sh to check the design.
--
-- IMPORTANT: This was retyped from a printout by an AI assistant. Spot-check
-- the numeric literals (the conv_std_logic_vector(10#N#,4) values) against
-- your printed original, since a wrong digit there compiles cleanly but
-- silently changes rollover behavior.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.std_logic_unsigned.all; --was std_logic_signed: that made every
  --compare SIGNED, so "1000"/"1001" (8/9) were treated as -8/-7. That is why
  --">=" comparisons "caused PROBLEMS in several places" (see NOTES.md).
use ieee.std_logic_arith.all;

entity NixieClockFPGA250Code is
  generic (
    --Timer terminal counts. The defaults are the real 10 MHz values used for
    --the FPGA build. A testbench can override them (e.g. g_CNT_1HZ => 64) so a
    --simulated 'second' is short, without needing a separate copy of this file.
    g_CNT_500Hz : natural := 20000;      --For debouncing switch inputs
    g_CNT_1HZ   : natural := 10000000;   --Normal Nixie Clk operation
    g_LED_1HZ   : natural := 10000000    --For Nixie LED op.
  );
  port (
    SysClk              : in  std_logic;
    PowerUpReset_L       : in  std_logic;
    ManualReset_H        : in  std_logic;
    RunorHoldTime_H      : in  std_logic;
    TimeorDateMode_H     : in  std_logic;
    Mode12or24Hour_H     : in  std_logic;
    SetSecs_Yrs_H        : in  std_logic;
    Set10Secs_Yrs_H      : in  std_logic;
    SetMins_Mnths_H      : in  std_logic;
    Set10Mins_Mnths_H    : in  std_logic;
    SetHours_Days_H      : in  std_logic;
    --In_TestHours_H     : in  std_logic;  -- commented out in original
    Set10Hrs_Days_H      : in  std_logic;
    out_r_TMR_500Hz      : out std_logic;  --Added for NIXIE debounce processes
    --Out_TestHours      : out std_logic;
    --out_r_TMR_10HZ     : out std_logic;  --Added in case needed - not used
    --out_r_TMR_4HZ      : out std_logic;  --Added in case needed - not used
    out_r_TMR_1HZ        : out std_logic;  --Added for Nixie Clk operation
    --out_r_TMR_Half_HZ  : out std_logic;  --Added in case needed - not used
    out_led_drive        : out std_logic;
    out_DebouncedTestSw  : out std_logic;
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

  signal MasterReset_H : std_logic := '0';  -- '0' For simulation only

  --Constants to create the frequencies needed:
  --Formula is: (10 MHz / 1 Hz * 100% duty cycle)
  --So for 1 Hz: 10,000,000 / 1 * 1 = 10,000,000
  --This may not be the correct usage of their formula!
  --I want the digits to be 1 sec on and 1 sec off. It works!

  constant c_CNT_500Hz : natural := g_CNT_500Hz; --For debouncing switch inputs
  --constant c_CNT_10HZ : natural := 1000000;   --Might need this
  --constant c_CNT_4HZ  : natural := 2500000;   --Might need this
  --constant c_CNT_1HZ  : natural := 100000;    --For testing fast cnt (temp)
  constant c_CNT_1HZ   : natural := g_CNT_1HZ;   --Normal Nixie Clk operation
  constant c_LED_1HZ   : natural := g_LED_1HZ;   --For Nixie LED op.
  --constant c_CNT_Half_HZ : natural := 20000000; --Might need this

  --These signals will be the counters:
  signal r_CNT_500HZ : natural range 0 to c_CNT_500HZ;   --For debouncing switch inputs
  --signal r_CNT_10HZ : natural range 0 to c_CNT_10HZ;
  --signal r_CNT_4HZ  : natural range 0 to c_CNT_4HZ;
  signal r_CNT_1HZ   : natural range 0 to c_CNT_1HZ;     --Normal Nixie Clk operation
  signal r_LED_1HZ   : natural range 0 to c_LED_1HZ;     --For Nixie LED op.
  --signal r_CNT_Half_HZ : natural range 0 to c_CNT_Half_HZ;

  --These signals will toggle at the frequencies needed:
  signal r_TMR_500HZ : std_logic := '0';   --For debouncing switch inputs
  --signal r_TMR_10HZ : std_logic := '0';  --Might need this
  --signal r_TMR_4HZ  : std_logic := '0';  --Might need this
  signal r_TMR_1HZ   : std_logic := '0';   --For Nixie Clk operation
  signal r_Blink_1HZ : std_logic := '0';   --Used to toggle the LED & digits
  --signal r_TMR_Half_HZ : std_logic := '0';

  --Internal signals I need for debouncing the manual switches for Nixie code
  signal DebouncedMode12or24Hour_H : std_logic := '0'; --Mode12or24HourSwitch
  signal Sample1Mode12or24Hour_H   : std_logic := '0';
  signal Sample2Mode12or24Hour_H   : std_logic := '0';

  signal DebouncedTimeorDateMode_H : std_logic := '0'; --TimeorDateMode Switch
  signal Sample1TimeorDateMode_H   : std_logic := '0';
  signal Sample2TimeorDateMode_H   : std_logic := '0';

  signal DebouncedRunorHoldTime_H : std_logic := '0';  --RunorHoldTime Switch
  signal Sample1RunorHoldTime_H   : std_logic := '0';
  signal Sample2RunorHoldTime_H   : std_logic := '0';

  signal DebouncedManualReset_H : std_logic := '0';    --ManualReset Switch
  signal Sample1ManualReset_H   : std_logic := '0';
  signal Sample2ManualReset_H   : std_logic := '0';

  signal DebouncedSetSecs_Yrs_H : std_logic := '0';    --SetSecs_Yrs Switch
  signal Sample1SetSecs_Yrs_H   : std_logic := '0';
  signal Sample2SetSecs_Yrs_H   : std_logic := '0';

  signal DebouncedSet10Secs_Yrs_H : std_logic := '0';  --Set10Secs_Yrs Switch
  signal Sample1Set10Secs_Yrs_H   : std_logic := '0';
  signal Sample2Set10Secs_Yrs_H   : std_logic := '0';

  signal DebouncedSetMins_Mnths_H : std_logic := '0';  --SetMins_Mnths Switch
  signal Sample1SetMins_Mnths_H   : std_logic := '0';
  signal Sample2SetMins_Mnths_H   : std_logic := '0';

  signal DebouncedSet10Mins_Mnths_H : std_logic := '0'; --Set10Mins_Mnths Switch
  signal Sample1Set10Mins_Mnths_H   : std_logic := '0';
  signal Sample2Set10Mins_Mnths_H   : std_logic := '0';

  signal DebouncedSetHours_Days_H : std_logic := '0';  --SetHours_Days Switch
  signal Sample1SetHours_Days_H   : std_logic := '0';
  signal Sample2SetHours_Days_H   : std_logic := '0';

  signal DebouncedSet10Hrs_Days_H : std_logic := '0';  --Set10Hrs_Days Switch
  signal Sample1Set10Hrs_Days_H   : std_logic := '0';
  signal Sample2Set10Hrs_Days_H   : std_logic := '0';

  --**More signals need to be added here for the newly developed code**
  signal SecondsCount : std_logic_vector(3 downto 0) := "0000"; --jcn initial
  --condition set to "0000" for simulation, - set Days & Months = 1
  signal SecsCntrCO_H : std_logic := '0';

  signal TenSecondsCount : std_logic_vector(3 downto 0) := "0000";
  signal TenSecsCntrCO_H : std_logic := '0';

  signal MinutesCount : std_logic_vector(3 downto 0) := "0000";
  signal MinsCntrCO_H : std_logic := '0';

  signal TenMinutesCount : std_logic_vector(3 downto 0) := "0000";
  signal TenMinsCntrCO_H : std_logic := '0';

  signal HrsCnt_12HrMode    : std_logic_vector(3 downto 0) := "0000";
  signal TenHrsCnt_12HrMode : std_logic_vector(3 downto 0) := "0000";

  signal HrsCnt_24HrMode        : std_logic_vector(3 downto 0) := "0000";
  signal TenHrsCnt_24HrMode     : std_logic_vector(3 downto 0) := "0000";
  signal TenHrsCntrCO24HrMode_H : std_logic := '0';

  signal DaysCount         : std_logic_vector(3 downto 0) := "0000";
  signal TenDaysCount      : std_logic_vector(3 downto 0) := "0000";
  signal TotalDaysCntrCO_H : std_logic := '0';
  signal DayOfMonthBCD     : std_logic_vector(7 downto 0);
  signal LastDayOfMonthBCD : std_logic_vector(7 downto 0);

  signal MonthsCount          : std_logic_vector(3 downto 0) := "0000";
  signal TenMonthsCount       : std_logic_vector(3 downto 0) := "0000";
  signal TotalMnthsCntrCO_H   : std_logic := '0';
  signal MonthFebruary_H      : std_logic := '0';
  signal ThirtyDayMonths_H    : std_logic := '0';
  signal ThirtyOneDayMonths_H : std_logic := '0';

  --signal TotalMonthsCount : std_logic_vector (3 downto 0) := "0000";

  signal YearsCount     : std_logic_vector(3 downto 0) := "0000";
  signal YearsCntrCO_H  : std_logic := '0';
  signal TenYearsCount  : std_logic_vector(3 downto 0) := "0000";
  signal LeapYearFlag_H : std_logic := '0';
  signal EvenDecade_H   : std_logic := '0';

  --For Master Reset signal
  signal CombinedResetSignal_H : std_logic := '0';
  signal D1Reset_L             : std_logic := '0';

  --For Mux #1
  signal MuxedHrsCnt : std_logic_vector(3 downto 0);
  --For Mux #2
  signal MuxedTenHrsCnt : std_logic_vector(3 downto 0);
  --For Mux #3
  signal Muxed_Muxed10Hrsor10DaysCnt : std_logic_vector(3 downto 0);
  signal Muxed_Muxed10Hrsor10DaysCntDecodedCnt : std_logic_vector(9 downto 0);
  --For Mux #4
  signal Muxed_MuxedHrsorDaysCnt : std_logic_vector(3 downto 0);
  signal Muxed_MuxedHrsorDaysCntDecodedCnt : std_logic_vector(9 downto 0);
  --For Mux #5
  signal Muxed10Minsor10MnthsCnt : std_logic_vector(3 downto 0);
  signal Muxed10Minsor10MnthsCntDecodedCnt : std_logic_vector(9 downto 0);
  --For Mux #6
  signal MuxedMinsorMnthsCnt : std_logic_vector(3 downto 0);
  signal MuxedMinsorMnthsCntDecodedCnt : std_logic_vector(9 downto 0);
  --For Mux #7
  signal Muxed10Secsor10YrsCnt : std_logic_vector(3 downto 0);
  signal Muxed10Secsor10YrsCntDecodedCnt : std_logic_vector(9 downto 0);
  --For Mux #8
  signal MuxedSecsorYrsCnt : std_logic_vector(3 downto 0);
  signal MuxedSecsorYrsCntDecodedCnt : std_logic_vector(9 downto 0);

  --**The 'new' Days, Months, & Years signals must be declared & initialized.**

begin

  --------------------------- CLOCK AND RESET Section --------------------------
  --The following 2 processes combine the debounced manual reset signal from
  --the manual reset switch with the power up reset signal from the circuit
  --board power supervisor chip to form the combined reset signal. This combined
  --reset signal is then used with the 2 dual rank synchronizers to form the
  --synchronized MasterReset_H signal.

  CombinedResetSignal_H <= (DebouncedManualReset_H) or (not PowerUpReset_L);

  --D1Reset_Reg is part of the dual rank synchronizer to filter the reset signal
  D1Reset_Reg: process (CombinedResetSignal_H, SysClk) is
  begin
    if (CombinedResetSignal_H = '1') then
      D1Reset_L <= '0';
    elsif (rising_edge(SysClk)) then
      D1Reset_L <= '1';
    end if;
  end process D1Reset_Reg;

  --D2Reset_Reg is part of the dual rank synchronizer to filter the reset signal
  D2Reset_Reg: process (CombinedResetSignal_H, SysClk) is
  begin
    if (CombinedResetSignal_H = '1') then
      MasterReset_H <= '1';
    elsif (rising_edge(SysClk)) then
      MasterReset_H <= not D1Reset_L;
    end if;
  end process D2Reset_Reg;

  --------------------------------------------------------------------------------
  --The following processes toggle the specific signal at a different frequency.
  --They all run continuously even if only one of the processes are being used at
  --any given time.
  --------------------------------------------------------------------------------

  --These following 6 processes generate some timer signals which may be needed

  p_TMR_500HZ: process (SysClk) is --Used in debouncing the input signals
  begin
    if (rising_edge(SysClk)) then
      if (r_CNT_500HZ = c_CNT_500HZ - 1) then --  -1, since cntr starts at 0
        --r_TOGGLE_10HZ <= not r_TOGGLE_10HZ;
        r_TMR_500HZ <= '1';  --A 100 ns pulse is generated here every 2ms
        r_CNT_500HZ <= 0;    --No single quotes - Natural #
      else
        r_TMR_500HZ <= '0';
        r_CNT_500HZ <= r_CNT_500HZ + 1;
      end if;
    end if;
  end process p_TMR_500HZ;

  --p_TMR_10HZ: process (SysClk) is --Might need this timer
  --begin
  --  if (rising_edge(SysClk)) then
  --    if (r_CNT_10HZ = c_CNT_10HZ - 1) then --  -1, since cntr starts at 0
  --      ----r_TOGGLE_10HZ <= not r_TOGGLE_10HZ;
  --      --r_TMR_10HZ <= '1';
  --      --r_CNT_10HZ <= 0;  --No single quotes - Natural #
  --    --else
  --      --r_TMR_10HZ <= '0';
  --      --r_CNT_10HZ <= r_CNT_10HZ + 1;
  --    --end if;
  --  --end if;
  --end process p_TMR_10HZ;

  --p_TMR_4HZ: process (SysClk) is --Might need this timer
  --begin
  --  if (rising_edge(SysClk)) then
  --    if (r_CNT_4HZ = c_CNT_4HZ - 1) then --  -1, since cntr starts at 0
  --      ----r_TOGGLE_4HZ <= not r_TOGGLE_4HZ;
  --      --r_TMR_4HZ <= '1';
  --      --r_CNT_4HZ <= 0;  --No single quotes - Natural #
  --    --else
  --      --r_TMR_4HZ <= '0';
  --      --r_CNT_4HZ <= r_CNT_4HZ + 1;
  --    --end if;
  --  --end if;
  --end process p_TMR_4HZ;

  p_TMR_1HZ: process (SysClk) is --Changed name for Nixie Clk operation
  begin
    if (rising_edge(SysClk)) then
      if (r_CNT_1HZ = c_CNT_1HZ - 1) then --  -1, since counter starts at 0
        --r_TOGGLE_1HZ <= not r_TOGGLE_1HZ;
        r_TMR_1HZ <= '1';  --Added for Nixie operation
        r_CNT_1HZ <= 0;    --No single quotes - Natural #
      else
        r_TMR_1HZ <= '0';  --Added for Nixie operation
        r_CNT_1HZ <= r_CNT_1HZ + 1;
      end if;
    end if;
  end process p_TMR_1HZ;

  --p_TMR_Half_HZ: process (SysClk) is --Might need this timer
  --begin
  --  if (rising_edge(SysClk)) then
  --    if (r_CNT_Half_HZ = c_CNT_Half_HZ - 1) then --  -1, counter starts at 0
  --      ----r_TOGGLE_10HZ <= not r_TOGGLE_10HZ;
  --      --r_TMR_Half_HZ <= '1';
  --      --r_CNT_Half_HZ <= 0;  --No single quotes - Natural #
  --    --else
  --      --r_TMR_Half_HZ <= '0';
  --      --r_CNT_Half_HZ <= r_CNT_Half_HZ + 1;
  --    --end if;
  --  --end if;
  --end process p_TMR_Half_HZ;

  p_Blink_LED: process (SysClk) is --Process kept for the Nixie circuitry
  begin
    if (rising_edge(SysClk)) then
      if (r_LED_1HZ = c_LED_1HZ - 1) then --  -1, since counter starts at 0
        r_Blink_1HZ <= not r_Blink_1HZ; --Causes the LED & digits to blink
        r_LED_1HZ <= 0;    --No single quotes - Natural #
      else
        r_LED_1HZ <= r_LED_1HZ + 1;
      end if;
    end if;
  end process p_Blink_LED;

  --------------------------------------------------------------------------------
  --These following 10 processes debounce the input signals for use

  --This is my code (I got from Brent H.) which I believe would work fine.
  --However, I'm thinking about using Jason's code as shown below this section.

  --Mode12or24HourSwDebounce: process (SysClk, MasterReset_H) is
  --begin
  --  if (MasterReset_H = '1') then
  --    DebouncedMode12or24Hour_H <= '0';
  --    Sample1Mode12or24Hour_H <= '0';
  --    Sample2Mode12or24Hour_H <= '0';
  --  elsif (rising_edge(SysClk)) then
  --    if (r_TMR_500HZ = '1') then
  --      if (Mode12or24Hour_H = '1') and (Sample1Mode12or24Hour_H = '1')
  --      --and (Sample2Mode12or24Hour_H = '1') then
  --        --DebouncedMode12or24Hour_H <= '1'; --Asserts signal after average of 5ms
  --        --Sample1Mode12or24Hour_H <= '1'; --or set to itself
  --        --Sample2Mode12or24Hour_H <= '1'; --or set to itself
  --      --elsif (Mode12or24Hour_H = '1') and (Sample1Mode12or24Hour_H = '1')
  --      --and (Sample2Mode12or24Hour_H <= '0') then
  --        --Sample1Mode12or24Hour_H <= '1';
  --        --Sample2Mode12or24Hour_H <= '1';
  --        --DebouncedMode12or24Hour_H <= '0';
  --      --elsif (Mode12or24Hour_H = '1') and (Sample1Mode12or24Hour_H = '0')
  --      --and (Sample2Mode12or24Hour_H = '0') then
  --        --Sample1Mode12or24Hour_H <= '1';
  --        --Sample2Mode12or24Hour_H <= '0';
  --        --DebouncedMode12or24Hour_H <= '0';
  --      --else
  --        --Sample1Mode12or24Hour_H <= '0';
  --        --Sample2Mode12or24Hour_H <= '0';
  --        --DebouncedMode12or24Hour_H <= '0';
  --      --end if;
  --    --end if;
  --  --end if;
  --end process Mode12or24HourSwDebounce;

  --Jason's method of switch debouncing
  Mode12or24HourSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedMode12or24Hour_H <= '0';
      Sample1Mode12or24Hour_H <= '0';
      Sample2Mode12or24Hour_H <= '0';
    elsif (rising_edge(SysClk)) then
      if (r_TMR_500HZ = '1') then --Timer pulse high for 100ns every 2ms
        Sample1Mode12or24Hour_H <= Mode12or24Hour_H;
        Sample2Mode12or24Hour_H <= Sample1Mode12or24Hour_H;
        DebouncedMode12or24Hour_H <= (Sample1Mode12or24Hour_H) and
          (Sample2Mode12or24Hour_H) and (Mode12or24Hour_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1Mode12or24Hour_H <= Sample1Mode12or24Hour_H;
        Sample2Mode12or24Hour_H <= Sample2Mode12or24Hour_H;
        DebouncedMode12or24Hour_H <= DebouncedMode12or24Hour_H;
      end if;
    end if;
  end process Mode12or24HourSwDebounce;

  --Jason's method of switch debouncing
  TimeorDateModeSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedTimeorDateMode_H <= '0';
      Sample1TimeorDateMode_H <= '0';
      Sample2TimeorDateMode_H <= '0';
    elsif (rising_edge(SysClk)) then
      if (r_TMR_500HZ = '1') then --Timer pulse high for 100ns every 2ms
        Sample1TimeorDateMode_H <= TimeorDateMode_H;
        Sample2TimeorDateMode_H <= Sample1TimeorDateMode_H;
        DebouncedTimeorDateMode_H <= (Sample1TimeorDateMode_H) and
          (Sample2TimeorDateMode_H) and (TimeorDateMode_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1TimeorDateMode_H <= Sample1TimeorDateMode_H;
        Sample2TimeorDateMode_H <= Sample2TimeorDateMode_H;
        DebouncedTimeorDateMode_H <= DebouncedTimeorDateMode_H;
      end if;
    end if;
  end process TimeorDateModeSwDebounce;

  --Jason's method of switch debouncing
  RunorHoldTimeSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedRunorHoldTime_H <= '0';
      Sample1RunorHoldTime_H <= '0';
      Sample2RunorHoldTime_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1RunorHoldTime_H <= RunorHoldTime_H;
        Sample2RunorHoldTime_H <= Sample1RunorHoldTime_H;
        DebouncedRunorHoldTime_H <= (Sample1RunorHoldTime_H) and
          (Sample2RunorHoldTime_H) and (RunorHoldTime_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1RunorHoldTime_H <= Sample1RunorHoldTime_H;
        Sample2RunorHoldTime_H <= Sample2RunorHoldTime_H;
        DebouncedRunorHoldTime_H <= DebouncedRunorHoldTime_H;
      end if;
    end if;
  end process RunorHoldTimeSwDebounce;

  --Jason's method of switch debouncing
  --FIXED: this debouncer used to be cleared by MasterReset_H, i.e. by the very
  --reset it creates. Holding the button then gave a string of short reset
  --pulses instead of a steady reset, and between pulses the clock ran (the
  --Run/Hold debouncer was cleared too). Now only the power-up reset clears it,
  --so the clock stays in reset for as long as the button is held.
  ManualResetSwDebounce: process (SysClk, PowerUpReset_L) is
  begin
    if (PowerUpReset_L = '0') then
      DebouncedManualReset_H <= '0';
      Sample1ManualReset_H <= '0';
      Sample2ManualReset_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1ManualReset_H <= ManualReset_H;
        Sample2ManualReset_H <= Sample1ManualReset_H;
        DebouncedManualReset_H <= (Sample1ManualReset_H) and
          (Sample2ManualReset_H) and (ManualReset_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1ManualReset_H <= Sample1ManualReset_H;
        Sample2ManualReset_H <= Sample2ManualReset_H;
        DebouncedManualReset_H <= DebouncedManualReset_H;
      end if;
    end if;
  end process ManualResetSwDebounce;

  --Jason's method of switch debouncing
  SetSecs_YrsSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSetSecs_Yrs_H <= '0';
      Sample1SetSecs_Yrs_H <= '0';
      Sample2SetSecs_Yrs_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1SetSecs_Yrs_H <= SetSecs_Yrs_H;
        Sample2SetSecs_Yrs_H <= Sample1SetSecs_Yrs_H;
        DebouncedSetSecs_Yrs_H <= (Sample1SetSecs_Yrs_H) and
          (Sample2SetSecs_Yrs_H) and (SetSecs_Yrs_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1SetSecs_Yrs_H <= Sample1SetSecs_Yrs_H;
        Sample2SetSecs_Yrs_H <= Sample2SetSecs_Yrs_H;
        DebouncedSetSecs_Yrs_H <= DebouncedSetSecs_Yrs_H;
      end if;
    end if;
  end process SetSecs_YrsSwDebounce;

  --Jason's method of switch debouncing
  Set10Secs_YrsSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSet10Secs_Yrs_H <= '0';
      Sample1Set10Secs_Yrs_H <= '0';
      Sample2Set10Secs_Yrs_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1Set10Secs_Yrs_H <= Set10Secs_Yrs_H;
        Sample2Set10Secs_Yrs_H <= Sample1Set10Secs_Yrs_H;
        DebouncedSet10Secs_Yrs_H <= (Sample1Set10Secs_Yrs_H) and
          (Sample2Set10Secs_Yrs_H) and (Set10Secs_Yrs_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1Set10Secs_Yrs_H <= Sample1Set10Secs_Yrs_H;
        Sample2Set10Secs_Yrs_H <= Sample2Set10Secs_Yrs_H;
        DebouncedSet10Secs_Yrs_H <= DebouncedSet10Secs_Yrs_H;
      end if;
    end if;
  end process Set10Secs_YrsSwDebounce;

  --Jason's method of switch debouncing
  SetMins_MnthsSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSetMins_Mnths_H <= '0';
      Sample1SetMins_Mnths_H <= '0';
      Sample2SetMins_Mnths_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1SetMins_Mnths_H <= SetMins_Mnths_H;
        Sample2SetMins_Mnths_H <= Sample1SetMins_Mnths_H;
        DebouncedSetMins_Mnths_H <= (Sample1SetMins_Mnths_H) and
          (Sample2SetMins_Mnths_H) and (SetMins_Mnths_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1SetMins_Mnths_H <= Sample1SetMins_Mnths_H;
        Sample2SetMins_Mnths_H <= Sample2SetMins_Mnths_H;
        DebouncedSetMins_Mnths_H <= DebouncedSetMins_Mnths_H;
      end if;
    end if;
  end process SetMins_MnthsSwDebounce;

  --Jason's method of switch debouncing
  Set10Mins_MnthsSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSet10Mins_Mnths_H <= '0';
      Sample1Set10Mins_Mnths_H <= '0';
      Sample2Set10Mins_Mnths_H <= '0';
    elsif (rising_edge(SysClk)) then
      if (r_TMR_500HZ = '1') then
        Sample1Set10Mins_Mnths_H <= Set10Mins_Mnths_H;
        Sample2Set10Mins_Mnths_H <= Sample1Set10Mins_Mnths_H;
        DebouncedSet10Mins_Mnths_H <= (Sample1Set10Mins_Mnths_H) and
          (Sample2Set10Mins_Mnths_H) and (Set10Mins_Mnths_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1Set10Mins_Mnths_H <= Sample1Set10Mins_Mnths_H;
        Sample2Set10Mins_Mnths_H <= Sample2Set10Mins_Mnths_H;
        DebouncedSet10Mins_Mnths_H <= DebouncedSet10Mins_Mnths_H;
      end if;
    end if;
  end process Set10Mins_MnthsSwDebounce;

  --*****This one was definately causing a problem!!!!!
  --This test code worked - assigned the input and the output
  --Test: process (SysClk, MasterReset_H) is
  --begin
  --  if (MasterReset_H = '1') then
  --    DebouncedSetHours_Days_H <= '0';
  --    Sample1SetHours_Days_H <= '0';
  --    Sample2SetHours_Days_H <= '0';
  --  elsif (rising_edge(SysClk)) then
  --    if (r_TMR_500HZ = '1') then
  --      if (SetHours_Days_H = '1') then
  --        DebouncedSetHours_Days_H <= '1';
  --        out_DebouncedTestSw <= DebouncedSetHours_Days_H; --I/O assignment
  --      elsif (SetHours_Days_H = '0') then
  --        DebouncedSetHours_Days_H <= '0';
  --        out_DebouncedTestSw <= DebouncedSetHours_Days_H; --I/O assignment
  --      end if;
  --    end if;
  --  end if;
  --end process Test;

  --Jason's method of switch debouncing --This code works now!!
  --FIXED: out_DebouncedTestSw used to be assigned in this process, including
  --in an 'else' branch outside the clock edge. That is not a flip-flop, so
  --synthesis inferred a LATCH (the "definately causing a problem" above).
  --It is now a plain concurrent assignment at the bottom of the file, and
  --none of the debouncers have code outside the reset/clock-edge branches.
  SetHours_DaysSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSetHours_Days_H <= '0';
      Sample1SetHours_Days_H <= '0';
      Sample2SetHours_Days_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1SetHours_Days_H <= SetHours_Days_H;
        Sample2SetHours_Days_H <= Sample1SetHours_Days_H;
        DebouncedSetHours_Days_H <= (Sample1SetHours_Days_H) and
          (Sample2SetHours_Days_H) and (SetHours_Days_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1SetHours_Days_H <= Sample1SetHours_Days_H;
        Sample2SetHours_Days_H <= Sample2SetHours_Days_H;
        DebouncedSetHours_Days_H <= DebouncedSetHours_Days_H;
      end if;
    end if;
  end process SetHours_DaysSwDebounce;

  --Jason's method of switch debouncing
  Set10Hrs_DaysSwDebounce: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      DebouncedSet10Hrs_Days_H <= '0';
      Sample1Set10Hrs_Days_H <= '0';
      Sample2Set10Hrs_Days_H <= '0';
    elsif (rising_edge(SysClk)) then --Timer pulse high for 100ns every 2ms
      if (r_TMR_500HZ = '1') then
        Sample1Set10Hrs_Days_H <= Set10Hrs_Days_H;
        Sample2Set10Hrs_Days_H <= Sample1Set10Hrs_Days_H;
        DebouncedSet10Hrs_Days_H <= (Sample1Set10Hrs_Days_H) and
          (Sample2Set10Hrs_Days_H) and (Set10Hrs_Days_H); --Asserts signal
      else --These below get clocked in by 10MHz clock when TMR /= 1
        Sample1Set10Hrs_Days_H <= Sample1Set10Hrs_Days_H;
        Sample2Set10Hrs_Days_H <= Sample2Set10Hrs_Days_H;
        DebouncedSet10Hrs_Days_H <= DebouncedSet10Hrs_Days_H;
      end if;
    end if;
  end process Set10Hrs_DaysSwDebounce;

  --The new process that generates the Seconds Time Count and incorporates the
  --DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H switch and
  --the DebouncedSetSecs_Yrs_H switch
  SecondsCounter: process (SysClk, MasterReset_H) is --Process counts Seconds
  begin
    if (MasterReset_H = '1') then
      SecondsCount <= conv_std_logic_vector(10#0#, 4); --Resets Counter to 0
      SecsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') then
        if (SecondsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          --Could use >= here for a little more robust code?
          SecondsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
          SecsCntrCO_H <= '0';
        elsif (SecondsCount = conv_std_logic_vector(10#8#, 4)) then
          SecondsCount <= SecondsCount + 1; --Counter gets incremented
          SecsCntrCO_H <= '1'; --Generates the SecsCntrCO_H signal
        else
          SecondsCount <= SecondsCount + 1; --Counter gets incremented
          SecsCntrCO_H <= '0';
        end if;
      --Hold Seconds counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSetSecs_Yrs_H = '0') then
        SecondsCount <= SecondsCount; --Hold Mode
        SecsCntrCO_H <= SecsCntrCO_H;
      --Set Seconds count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSetSecs_Yrs_H = '1') then
        if (SecondsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          SecondsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
          SecsCntrCO_H <= '0';
        elsif (SecondsCount = conv_std_logic_vector(10#8#, 4)) then
          SecondsCount <= SecondsCount + 1; --Counter gets incremented
          SecsCntrCO_H <= '1'; --Generates the SecsCntrCO_H signal
        else
          SecondsCount <= SecondsCount + 1; --Counter gets incremented
          SecsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process SecondsCounter;

  --The new process that generates the Tens of Seconds Time Count and
  --incorporates the DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H
  --switch and the DebouncedSet10Secs_Yrs_H switch
  TenSecondsCounter: process (SysClk, MasterReset_H) is --Counts Tens Seconds
  begin
    if (MasterReset_H = '1') then
      TenSecondsCount <= conv_std_logic_vector(10#0#, 4); --Resets Counter to 0
      TenSecsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and (SecsCntrCO_H = '1') then
        if (TenSecondsCount = conv_std_logic_vector(10#5#, 4)) then --->= NO
          TenSecondsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 5
          TenSecsCntrCO_H <= '0';
        elsif (TenSecondsCount = conv_std_logic_vector(10#4#, 4)) then
          TenSecondsCount <= TenSecondsCount + 1; --Counter gets incremented
          TenSecsCntrCO_H <= '1'; --Generates the TenSecsCntrCO_H signal
        else
          TenSecondsCount <= TenSecondsCount + 1; --Counter gets incremented
          TenSecsCntrCO_H <= '0';
        end if;
      --Hold Ten Seconds counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSet10Secs_Yrs_H = '0') then
        TenSecondsCount <= TenSecondsCount; --Hold Mode
        TenSecsCntrCO_H <= TenSecsCntrCO_H;
      --Set Ten Seconds count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSet10Secs_Yrs_H = '1') then
        if (TenSecondsCount = conv_std_logic_vector(10#5#, 4)) then --->= NO
          TenSecondsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 5
          TenSecsCntrCO_H <= '0';
        elsif (TenSecondsCount = conv_std_logic_vector(10#4#, 4)) then
          TenSecondsCount <= TenSecondsCount + 1; --Counter gets incremented
          TenSecsCntrCO_H <= '1'; --Generates the TenSecsCntrCO_H signal
        else
          TenSecondsCount <= TenSecondsCount + 1; --Counter gets incremented
          TenSecsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process TenSecondsCounter;

  --The new process that generates the Minutes Time Count and incorporates the
  --DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H switch and
  --the DebouncedSetMins_Mnths_H switch
  MinutesCounter: process (SysClk, MasterReset_H) is --Process counts Minutes
  begin
    if (MasterReset_H = '1') then
      MinutesCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0 on Rst
      MinsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') then
        if (MinutesCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          MinutesCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if 9
          MinsCntrCO_H <= '0';
        elsif (MinutesCount = conv_std_logic_vector(10#8#, 4)) then
          MinutesCount <= MinutesCount + 1; --Counter gets incremented
          MinsCntrCO_H <= '1'; --generates the MinsCntrCO_H signal
        else
          MinutesCount <= MinutesCount + 1; --Counter gets incremented
          MinsCntrCO_H <= '0';
        end if;
      --Hold Minutes counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSetMins_Mnths_H = '0') then
        MinutesCount <= MinutesCount; --Hold Mode
        MinsCntrCO_H <= MinsCntrCO_H;
      --Set Minutes count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSetMins_Mnths_H = '1') then
        if (MinutesCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          MinutesCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
          MinsCntrCO_H <= '0';
        elsif (MinutesCount = conv_std_logic_vector(10#8#, 4)) then
          MinutesCount <= MinutesCount + 1; --Counter gets incremented
          MinsCntrCO_H <= '1'; --Generates the MinsCntrCO_H signal
        else
          MinutesCount <= MinutesCount + 1; --Counter gets incremented
          MinsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process MinutesCounter;

  --The new process that generates the Ten Minutes Time Count and incorporates
  --the DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H switch and
  --the DebouncedSet10Mins_Mnths_H switch
  TenMinutesCounter: process (SysClk, MasterReset_H) is --Process cnts 10 Mins
  begin
    if (MasterReset_H = '1') then
      TenMinutesCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0
      TenMinsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (MinsCntrCO_H = '1') and (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') then
        if (TenMinutesCount = conv_std_logic_vector(10#5#, 4)) then --->= NO
          TenMinutesCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if 5
          TenMinsCntrCO_H <= '0';
        elsif (TenMinutesCount = conv_std_logic_vector(10#4#, 4)) then
          TenMinutesCount <= TenMinutesCount + 1; --Counter gets incremented
          TenMinsCntrCO_H <= '1'; --generates the TenMinsCntrCO_H signal
        else
          TenMinutesCount <= TenMinutesCount + 1; --Counter gets incremented
          TenMinsCntrCO_H <= '0';
        end if;
      --Hold Ten Minutes counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSet10Mins_Mnths_H = '0') then
        TenMinutesCount <= TenMinutesCount; --Hold Mode
        TenMinsCntrCO_H <= TenMinsCntrCO_H;
      --Set Ten Minutes count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and (DebouncedSet10Mins_Mnths_H = '1') then
        if (TenMinutesCount = conv_std_logic_vector(10#5#, 4)) then --->= NO
          TenMinutesCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 5
          TenMinsCntrCO_H <= '0';
        elsif (TenMinutesCount = conv_std_logic_vector(10#4#, 4)) then
          TenMinutesCount <= TenMinutesCount + 1; --Counter gets incremented
          TenMinsCntrCO_H <= '1'; --Generates the TenMinsCntrCO_H signal
        else
          TenMinutesCount <= TenMinutesCount + 1; --Counter gets incremented
          TenMinsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process TenMinutesCounter;

  --FIXED: The 12 Hour Mode used to have its own Hours/TenHours counter
  --(Joel's Hrsand10HrsCounter_12HrMode process). The two counters were only
  --in step if the time was never set: setting the time in 12 Hour Mode did not
  --change the 24 hour count (which is what advances the date at midnight), and
  --setting it in 24 Hour Mode did not change the 12 hour count. There is now
  --one time of day (the 24 hour count), set in either mode, and the 12 hour
  --display is worked out from it: 00 -> 12, 13 -> 01 ... 23 -> 11.
  --(There is no AM/PM indicator, so set the time in 24 Hour Mode.)
  TwelveHourDisplay: process (TenHrsCnt_24HrMode, HrsCnt_24HrMode) is
  begin
    if (TenHrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) and
       (HrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) then          --00 -> 12
      TenHrsCnt_12HrMode <= conv_std_logic_vector(10#1#, 4);
      HrsCnt_12HrMode <= conv_std_logic_vector(10#2#, 4);
    elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) or
          ((TenHrsCnt_24HrMode = conv_std_logic_vector(10#1#, 4)) and
           (HrsCnt_24HrMode <= conv_std_logic_vector(10#2#, 4))) then  --01-12 same
      TenHrsCnt_12HrMode <= TenHrsCnt_24HrMode;
      HrsCnt_12HrMode <= HrsCnt_24HrMode;
    elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#1#, 4)) then  --13-19 -> 01-07
      TenHrsCnt_12HrMode <= conv_std_logic_vector(10#0#, 4);
      HrsCnt_12HrMode <= HrsCnt_24HrMode - 2;
    elsif (HrsCnt_24HrMode <= conv_std_logic_vector(10#1#, 4)) then    --20-21 -> 08-09
      TenHrsCnt_12HrMode <= conv_std_logic_vector(10#0#, 4);
      HrsCnt_12HrMode <= HrsCnt_24HrMode + 8;
    else                                                               --22-23 -> 10-11
      TenHrsCnt_12HrMode <= conv_std_logic_vector(10#1#, 4);
      HrsCnt_12HrMode <= HrsCnt_24HrMode - 2;
    end if;
  end process TwelveHourDisplay;

  --This process is what generates the Hours and TenHours Time Count for the
  --24 Hour Mode time display. Jeff wrote this code. Included Jason's corrections.
  --This is now THE time of day for both modes (see TwelveHourDisplay above),
  --so its Hold and Set branches work in 12 Hour Mode too.
  --This code handles/works both the Hours and the Ten Hours code together.
  Hrsand10HrsCounter_24HrMode: process (SysClk, MasterReset_H) is
  begin
    --starting async logic section
    if (MasterReset_H = '1') then --async logic for the reset
      TenHrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4); --Set TenHrs Cnt to 0
      HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4); --Set Hrs Cnt to 0
      TenHrsCntrCO24HrMode_H <= '0'; --Needed for carryout to initialize at 0
    elsif (rising_edge(SysClk)) then --async logic for the clock
      --starting sync logic section
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') then
        if (TenHrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) then
          if (HrsCnt_24HrMode /= conv_std_logic_vector(10#9#, 4)) then
            HrsCnt_24HrMode <= HrsCnt_24HrMode + 1; --increment HrsCnt
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          elsif (HrsCnt_24HrMode = conv_std_logic_vector(10#9#, 4)) then
            TenHrsCnt_24HrMode <= conv_std_logic_vector(10#1#, 4);
            HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
            TenHrsCntrCO24HrMode_H <= '0';
          else
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            HrsCnt_24HrMode <= HrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          end if;
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#1#, 4)) then
          if (HrsCnt_24HrMode /= conv_std_logic_vector(10#9#, 4)) then
            HrsCnt_24HrMode <= HrsCnt_24HrMode + 1; --increment HrsCnt
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          elsif (HrsCnt_24HrMode = conv_std_logic_vector(10#9#, 4)) then
            TenHrsCnt_24HrMode <= conv_std_logic_vector(10#2#, 4);
            HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
            TenHrsCntrCO24HrMode_H <= '0';
          else
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            HrsCnt_24HrMode <= HrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          end if;
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) then
          if (HrsCnt_24HrMode < conv_std_logic_vector(10#2#, 4)) then
            HrsCnt_24HrMode <= HrsCnt_24HrMode + 1; --increment HrsCnt
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          elsif (HrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) then
            HrsCnt_24HrMode <= HrsCnt_24HrMode + 1;
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '1'; --should enable days counter to count
          elsif (HrsCnt_24HrMode = conv_std_logic_vector(10#3#, 4)) then
            TenHrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
            HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
            TenHrsCntrCO24HrMode_H <= '0';
          else
            TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
            HrsCnt_24HrMode <= HrsCnt_24HrMode;
            TenHrsCntrCO24HrMode_H <= '0';
          end if;
        end if;
      --Hours Hold and Set functions for the Hours Count in the 24 Hour Mode
      --This code does not count the Hours it just increments the Hours count
      --for setting the count
      --Hold Hours counting function code (24 Hour Mode)
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and --(either 12 or 24 Hour Mode)
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        HrsCnt_24HrMode <= HrsCnt_24HrMode; --Hold HoursCnt in 24HrMode
        TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode; --Hold TenHrsCnt in 24HrMode
        TenHrsCntrCO24HrMode_H <= TenHrsCntrCO24HrMode_H; --Hold TenHrsCntrCO
      --Set Hours count function code (24 Hour Mode)
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and --(either 12 or 24 Hour Mode)
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '1') then
        if (TenHrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) and --->= NO
           (HrsCnt_24HrMode = conv_std_logic_vector(10#9#, 4)) then
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#1#, 4)) and
              (HrsCnt_24HrMode = conv_std_logic_vector(10#9#, 4)) then
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#1#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) and
              (HrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) then
          TenHrsCntrCO24HrMode_H <= '1'; --CO generated in this pass
          HrsCnt_24HrMode <= HrsCnt_24HrMode + 1;
          TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) and
              (HrsCnt_24HrMode = conv_std_logic_vector(10#3#, 4)) then
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        else
          HrsCnt_24HrMode <= HrsCnt_24HrMode + 1;
          TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
          TenHrsCntrCO24HrMode_H <= '0';
        end if;
      --Ten Hours Hold and Set functions for the Ten Hours Count in the 24 Hour Mode
      --This code does not count the Ten Hours it just increments the Ten Hours
      --count for setting the count
      --Hold Ten Hours counting function code (24 Hour Mode)
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and --(either 12 or 24 Hour Mode)
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        HrsCnt_24HrMode <= HrsCnt_24HrMode; --Hold HoursCnt in 24HrMode
        TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode; --Hold TenHrsCnt in 24HrMode
        TenHrsCntrCO24HrMode_H <= TenHrsCntrCO24HrMode_H; --Hold TenHrsCntrCO
      --Set Ten Hours count function code (24 Hour Mode)
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '0') and --(either 12 or 24 Hour Mode)
            (DebouncedSet10Hrs_Days_H = '1') and (DebouncedSetHours_Days_H = '0') then
        if (TenHrsCnt_24HrMode = conv_std_logic_vector(10#0#, 4)) then
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#1#, 4);
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#1#, 4)) then
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#2#, 4);
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        --This code has a problem! Told to do 2 different things when 10Hours = 2!
        --CHECKED: the code below is fine as it is. Ten Hours 1 -> 2 clears the
        --ones digit, so 23 (and the CO) can only be reached with the ones
        --button, which does set the CO. The testbench covers this case.
        --Recheck when advancing the Days Count.
        --Right now the setting procedure makes you set the hours last and
        --therefore this may not even be a problem because the CO gets set as
        --part of the ones of hours which has to get set last in the setting
        --procedure!
        --elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) and
        --(HrsCount_24HrMode = conv_std_logic_vector(10#3#, 4)) then
        --HrsCnt_24HrMode <= HrsCnt_24HrMode;
        --TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
        --TenHrsCntrCO24HrMode_H <= '1'; --CO generated in this pass
        --Tens count doesn't get incremented here!
        elsif (TenHrsCnt_24HrMode = conv_std_logic_vector(10#2#, 4)) then
          TenHrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          HrsCnt_24HrMode <= conv_std_logic_vector(10#0#, 4);
          TenHrsCntrCO24HrMode_H <= '0';
        else
          TenHrsCnt_24HrMode <= TenHrsCnt_24HrMode;
          HrsCnt_24HrMode <= HrsCnt_24HrMode;
          TenHrsCntrCO24HrMode_H <= '0';
        end if;
      end if;
    end if;
  end process Hrsand10HrsCounter_24HrMode;

  --*******************************************************************
  --*****For testing the Date code*****
  --LeapYearFlag_H <= '0'; --Change value here for testing
  ----If 10 year count is odd and the years count is either a 2 or a 6
  ------Its a Leap year - LeapYearFlag = 1 or yes
  ----If 10 year count is even and the years count is either a 0, 4, or 8
  ------Its a Leap Year - LeapYearFlag = 1 or yes
  ------Except year 2100, it is not a Leap Year
  --TotalMonthsCount <= conv_std_logic_vector(10#1#, 4); --Generate new signal - DONE
  --The 2 signals below are confusing! Code at end generates the proper signals now.
  --ThirtyOneDayMonths_H <= '1'; --1cnt or 3cnt or 5cnt or 7cnt or 8cnt or 10cnt or 12cnt
  --ThirtyDayMonths_H <= '0'; --4cnt or 6cnt or 9cnt or 11cnt

  --FIXED: TotalDaysCntrCO_H ("today is the last day of the month") used to be
  --a register that each branch below had to set or clear. The set-Ten-Days
  --branches can't know the right value ("Cannot generate a proper Carry Out
  --when setting the Tens Days count!"), so e.g. setting Feb 18 -> 28 left the
  --CO at '0' and the month never advanced. It is now worked out directly from
  --the day and the month length, so it is always right, however the day was
  --reached. Using >= also catches an illegal day left over from changing the
  --month (e.g. 31 then set the month to April), which now rolls to the 1st.
  DayOfMonthBCD <= TenDaysCount & DaysCount;
  LastDayOfMonthBCD <= x"28" when (MonthFebruary_H = '1') and (LeapYearFlag_H = '0') else
                       x"29" when (MonthFebruary_H = '1') else
                       x"30" when (ThirtyDayMonths_H = '1') else
                       x"31";
  TotalDaysCntrCO_H <= '1' when (DayOfMonthBCD >= LastDayOfMonthBCD) else '0';

  --The process that generates the Days Date Count and incorporates the
  --DebouncedRunorHoldTime_H switch and the DebouncedTimeorDateMode_H switch and
  --the DebouncedSetHours_Days_H switch and the DebouncedSet10Hours_Days_H switch.
  --There are 4 major sections to generating the Days date code!
  --Days routines for Non Leap Years, Leap Years, 30 Day Months, and 31 Day Months
  DaysCounter: process (SysClk, MasterReset_H) is --Process counts Days
  begin
    if (MasterReset_H = '1') then
      DaysCount <= conv_std_logic_vector(10#1#, 4); --Sets cntr to 1 on Reset
      TenDaysCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0 on Reset
    elsif (rising_edge(SysClk)) then
      --***#1 THIS CODE IS FOR GENERATING THE DAYS COUNT IN FEBRUARY FOR NON LEAP YEARS***
      if (r_TMR_1HZ = '1') and (LeapYearFlag_H = '0') and
         (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
         (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '0') and
         (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
         (TenHrsCntrCO24HrMode_H = '1') then --updates on the 24 Hours Count
        if (TotalDaysCntrCO_H = '1') then --last day (28) or past it
          DaysCount <= conv_std_logic_vector(10#1#, 4); --Count goes to 1 here
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --reset 10Days Count
        elsif (DaysCount = conv_std_logic_vector(10#9#, 4)) and --->= NO
              --using >= should be more robust, BUT caused PROBLEMS in several places!
              ((TenDaysCount = conv_std_logic_vector(10#0#, 4)) or
               (TenDaysCount = conv_std_logic_vector(10#1#, 4))) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= TenDaysCount + 1;
        elsif (DaysCount = conv_std_logic_vector(10#7#, 4)) and
              (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          DaysCount <= conv_std_logic_vector(10#8#, 4);
          TenDaysCount <= TenDaysCount;
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Days Hold and Set functions for the Days Count in the Date Mode
      --This code does not count the Days it just increments the Days count
      --for setting the count
      --Hold Non Leap Years - Days holding function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '0') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set Non Leap Years - Days setting function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '0') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '1') then
        --Why won't the same code here, as below, work? It does not work here!
        --if ((DaysCount = conv_std_logic_vector(10#9#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#2#, 4))) or
        --((DaysCount = conv_std_logic_vector(10#0#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#3#, 4))) or
        --((DaysCount = conv_std_logic_vector(10#1#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
        --DaysCount <= conv_std_logic_vector(10#1#, 4);
        --TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        --else
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --end if;
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) and
           (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4); --can never be a 00 day
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#7#, 4)) then
          DaysCount <= conv_std_logic_vector(10#8#, 4);
          TenDaysCount <= TenDaysCount;
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#8#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        elsif ((DaysCount = conv_std_logic_vector(10#9#, 4)) and --checks for
               (TenDaysCount = conv_std_logic_vector(10#2#, 4))) or --illegal codes
              ((DaysCount = conv_std_logic_vector(10#0#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) or
              ((DaysCount = conv_std_logic_vector(10#1#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Ten Days Hold and Set functions for the Ten Days Count in the Date Mode
      --This code does not count the Ten Days it just increments the Ten Days
      --count for setting the count
      --Hold Non Leap Years - Ten Days holding function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '0') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set Non Leap Years - Ten Days setting function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '0') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '1') and (DebouncedSetHours_Days_H = '0') then
        --Why won't the same code here, as below, work? It does not work here!
        --if ((DaysCount = conv_std_logic_vector(10#9#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#2#, 4))) or
        --((DaysCount = conv_std_logic_vector(10#0#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#3#, 4))) or
        --((DaysCount = conv_std_logic_vector(10#1#, 4)) and
        --(TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
        --DaysCount <= conv_std_logic_vector(10#1#, 4);
        --TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        --else
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --end if;
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
          DaysCount <= DaysCount;
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#2#, 4);
          DaysCount <= conv_std_logic_vector(10#0#, 4); --FIXED: was DaysCount,
          --which turned 19 into an illegal Feb 29 in a non leap year
        --The code had a problem! Was told to do 2 different things when 10Days = 2!
        --Cannot generate a proper Carry Out when setting the Tens Days count!
        --Right now the setting procedure makes you set the Days last and
        --therefore this may not even be a problem because the CO gets set as
        --part of the ones of Days which has to get set last in the setting
        --procedure!
        --elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
        --(DaysCount = conv_std_logic_vector(10#8#, 4)) then --count 28 here
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --TotalDaysCntrCO_H <= '1'; --CO generated in this pass
        --Tens count doesn't get incremented here! 10Days must 'increment' here!
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
          DaysCount <= conv_std_logic_vector(10#1#, 4); --can never be a 00 day
        elsif ((DaysCount = conv_std_logic_vector(10#9#, 4)) and --checks for
               (TenDaysCount = conv_std_logic_vector(10#2#, 4))) or --illegal codes
              ((DaysCount = conv_std_logic_vector(10#0#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) or
              ((DaysCount = conv_std_logic_vector(10#1#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount;
          TenDaysCount <= TenDaysCount;
        end if;
      --***#2 THIS CODE IS FOR GENERATING THE DAYS COUNT IN FEBRUARY FOR LEAP YEARS***
      elsif (r_TMR_1HZ = '1') and (LeapYearFlag_H = '1') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '0') and
            (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
            (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
            (TenHrsCntrCO24HrMode_H = '1') then --updates on the 24 Hours Count
        if (TotalDaysCntrCO_H = '1') then --last day (29) or past it
          DaysCount <= conv_std_logic_vector(10#1#, 4); --Days Count goes to 1 here
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --reset 10Days Count
        elsif (DaysCount = conv_std_logic_vector(10#9#, 4)) and --->= NO
              --using >= should be more robust, BUT caused PROBLEMS in several places!
              ((TenDaysCount = conv_std_logic_vector(10#0#, 4)) or
               (TenDaysCount = conv_std_logic_vector(10#1#, 4))) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= TenDaysCount + 1;
        elsif (DaysCount = conv_std_logic_vector(10#8#, 4)) and
              (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          DaysCount <= conv_std_logic_vector(10#9#, 4);
          TenDaysCount <= TenDaysCount;
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Days Hold and Set functions for the Days Count in the Date Mode
      --This code does not count the Days it just increments the Days count
      --for setting the count
      --Hold Leap Year - Days holding function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '1') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set Leap Year - Days setting function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '1') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '1') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) and
           (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#8#, 4)) then
          DaysCount <= conv_std_logic_vector(10#9#, 4);
          TenDaysCount <= TenDaysCount;
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#2#, 4);
        elsif ((DaysCount = conv_std_logic_vector(10#0#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) or --checks for
              ((DaysCount = conv_std_logic_vector(10#1#, 4)) and --illegal codes
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Ten Days Hold and Set functions for the Ten Days Count in the Date Mode
      --This code does not count the Ten Days it just increments the Ten Days
      --count for setting the count
      --Hold Leap Years - Ten Days holding function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '1') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set Leap Years - Ten Days setting function code
      elsif (r_TMR_1Hz = '1') and (LeapYearFlag_H = '1') and
            (MonthFebruary_H = '1') and (ThirtyDayMonths_H = '0') and
            (ThirtyOneDayMonths_H = '0') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '1') and (DebouncedSetHours_Days_H = '0') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
          DaysCount <= DaysCount;
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#2#, 4);
          DaysCount <= conv_std_logic_vector(10#0#, 4);
        --The code had a problem! Was told to do 2 different things when 10Days = 2!
        --Cannot generate a proper Carry Out when setting the Tens Days count!
        --Right now the setting procedure makes you set the Days last and
        --therefore this may not even be a problem because the CO gets set as
        --part of the ones of Days which has to get set last in the setting
        --procedure!
        --elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
        --(DaysCount = conv_std_logic_vector(10#9#, 4)) then --count is 29 here
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --TotalDaysCntrCO_H <= '1'; --CO generated in this pass
        --Tens count doesn't get incremented here! 10Days must 'increment' here!
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
          DaysCount <= conv_std_logic_vector(10#1#, 4); --can never be a 00 day
        elsif ((DaysCount = conv_std_logic_vector(10#0#, 4)) and
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) or --checks for
              ((DaysCount = conv_std_logic_vector(10#1#, 4)) and --illegal codes
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          TenDaysCount <= TenDaysCount;
          DaysCount <= DaysCount;
        end if;
      --***#3 THIS CODE IS FOR GENERATING THE DAYS COUNT IN MONTHS CONTAINING 30 DAYS***
      elsif (r_TMR_1HZ = '1') and (ThirtyDayMonths_H = '1') and
            (ThirtyOneDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '0') and
            (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
            (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
            (TenHrsCntrCO24HrMode_H = '1') then --updates on the 24 Hours Count
        if (TotalDaysCntrCO_H = '1') then --last day (30) or past it
          DaysCount <= conv_std_logic_vector(10#1#, 4); --Count goes to 1 here
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --reset 10Days Count
        elsif (DaysCount = conv_std_logic_vector(10#9#, 4)) and --->= NO
              --using >= should be more robust, BUT caused PROBLEMS in several places!
              ((TenDaysCount = conv_std_logic_vector(10#0#, 4)) or
               (TenDaysCount = conv_std_logic_vector(10#1#, 4))) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= TenDaysCount + 1;
        elsif (DaysCount = conv_std_logic_vector(10#9#, 4)) and
              (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#3#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Days Hold and Set functions for the Days Count in the Date Mode
      --This code does not count the Days it just increments the Days count
      --for setting the count
      --Hold 30 Day Month - Days holding function code
      elsif (r_TMR_1Hz = '1') and (ThirtyDayMonths_H = '1') and
            (ThirtyOneDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set 30 Day Month - Days setting function code
      elsif (r_TMR_1Hz = '1') and (ThirtyDayMonths_H = '1') and
            (ThirtyOneDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '1') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) and
           (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4); --can't have 00 day count
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#1#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#2#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) and
              (DaysCount = conv_std_logic_vector(10#0#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        elsif ((DaysCount = conv_std_logic_vector(10#1#, 4)) and --checks for
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then --illegal codes
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Ten Days Hold and Set functions for the Ten Days Count in the Date Mode
      --This code does not count the Ten Days it just increments the Ten Days
      --count for setting the count
      --Hold 30 Day Month - Ten Days holding function code
      elsif (r_TMR_1Hz = '1') and (ThirtyDayMonths_H = '1') and
            (ThirtyOneDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set 30 Day Month - Ten Days setting function code
      elsif (r_TMR_1Hz = '1') and (ThirtyDayMonths_H = '1') and
            (ThirtyOneDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '1') and (DebouncedSetHours_Days_H = '0') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
          DaysCount <= DaysCount; --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#2#, 4);
          DaysCount <= DaysCount; --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#3#, 4);
          DaysCount <= conv_std_logic_vector(10#0#, 4);
        --I think the above code will take care of the CarryOut signal in this case!
        --Right now the setting procedure makes you set the Ten Days last to even
        --get to the code needed for the CO. Therefore, the CO does/will not get set
        --in the ones setting code. This may not even be a problem because the CO gets
        --set as part of the tens of hours which has to get set last in the setting
        --procedure! To always get the tens count to advance & keep the ones count
        --from advancing it must work this way.
        --elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) and
        --(DaysCount = conv_std_logic_vector(10#0#, 4)) then --count is 30 here
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --TotalDaysCntrCO_H <= '1'; --CO generated in this pass
        --This code operation does not increment the 10s count!
        --elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
        --(DaysCount = conv_std_logic_vector(10#9#, 4)); then
        --TenDaysCount <= conv_std_logic_vector(10#3#, 4);
        --DaysCount <= conv_std_logic_vector(10#0#, 4);
        --TotalDaysCntrCO_H <= '1';
        --The operational code above accomplishes all that is needed.
        elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
          DaysCount <= conv_std_logic_vector(10#1#, 4); --can't have 00 day count
        elsif ((DaysCount = conv_std_logic_vector(10#1#, 4)) and --checks for
               (TenDaysCount = conv_std_logic_vector(10#3#, 4))) then --illegal codes
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount;
          TenDaysCount <= TenDaysCount;
        end if;
      --***#4 THIS CODE IS FOR GENERATING THE DAYS COUNT IN MONTHS CONTAINING 31 DAYS***
      elsif (r_TMR_1HZ = '1') and (ThirtyOneDayMonths_H = '1') and
            (ThirtyDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '0') and
            (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
            (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
            (TenHrsCntrCO24HrMode_H = '1') then --updates on the 24 Hours Count
        if (TotalDaysCntrCO_H = '1') then --last day (31)
          DaysCount <= conv_std_logic_vector(10#1#, 4); --Count goes to 1 here
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --reset 10Days Count
        elsif (DaysCount = conv_std_logic_vector(10#9#, 4)) and --->= NO
              --using >= should be more robust, BUT caused PROBLEMS in several places!
              ((TenDaysCount = conv_std_logic_vector(10#0#, 4)) or --saves elsif loop
               (TenDaysCount = conv_std_logic_vector(10#1#, 4)) or --saves elsif loop
               (TenDaysCount = conv_std_logic_vector(10#2#, 4))) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= TenDaysCount + 1;
        elsif (DaysCount = conv_std_logic_vector(10#0#, 4)) and
              (TenDaysCount = conv_std_logic_vector(10#3#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#3#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Days Hold and Set functions for the Days Count in the Date Mode
      --This code does not count the Days it just increments the Days count
      --for setting the count
      --Hold 31 Day Month - Days holding function code
      elsif (r_TMR_1Hz = '1') and (ThirtyOneDayMonths_H = '1') and
            (ThirtyDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set 31 Day Month - Days setting function code
      elsif (r_TMR_1Hz = '1') and (ThirtyOneDayMonths_H = '1') and
            (ThirtyDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '1') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) and
           (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#1#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) and
              (DaysCount = conv_std_logic_vector(10#9#, 4)) then
          DaysCount <= conv_std_logic_vector(10#0#, 4);
          TenDaysCount <= conv_std_logic_vector(10#2#, 4); --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) and
              (DaysCount = conv_std_logic_vector(10#0#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#3#, 4);
        elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) and
              (DaysCount = conv_std_logic_vector(10#1#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
          DaysCount <= conv_std_logic_vector(10#1#, 4);
        else
          DaysCount <= DaysCount + 1;
          TenDaysCount <= TenDaysCount;
        end if;
      --Ten Days Hold and Set functions for the Ten Days Count in the Date Mode
      --This code does not count the Ten Days it just increments the Ten Days
      --count for setting the count
      --Hold 31 Day Month - Ten Days holding function code
      elsif (r_TMR_1Hz = '1') and (ThirtyOneDayMonths_H = '1') and
            (ThirtyDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '0') and (DebouncedSetHours_Days_H = '0') then
        DaysCount <= DaysCount; --Hold DaysCount
        TenDaysCount <= TenDaysCount; --Hold TenDaysCount
      --Set 31 Day Month - Ten Days setting function code
      elsif (r_TMR_1Hz = '1') and (ThirtyOneDayMonths_H = '1') and
            (ThirtyDayMonths_H = '0') and (MonthFebruary_H = '0') and
            (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Hrs_Days_H = '1') and (DebouncedSetHours_Days_H = '0') then
        if (TenDaysCount = conv_std_logic_vector(10#0#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#1#, 4);
          DaysCount <= DaysCount; --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#1#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#2#, 4);
          DaysCount <= DaysCount; --should stay same
        elsif (TenDaysCount = conv_std_logic_vector(10#2#, 4)) then
          TenDaysCount <= conv_std_logic_vector(10#3#, 4);
          DaysCount <= conv_std_logic_vector(10#0#, 4);
        --The code had a problem! Was told to do 2 different things when 10Days = 2!
        --Right now the setting procedure makes you set the Days last and
        --therefore this may not even be a problem because the CO gets set as
        --part of the ones of Days which has to get set last in the setting
        --procedure!
        --elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) and
        --(DaysCount = conv_std_logic_vector(10#1#, 4)) then --count is 31 here
        --DaysCount <= DaysCount;
        --TenDaysCount <= TenDaysCount;
        --TotalDaysCntrCO_H <= '1'; --CO generated in this pass
        --Tens count doesn't get incremented here!
        elsif (TenDaysCount = conv_std_logic_vector(10#3#, 4)) then
          DaysCount <= conv_std_logic_vector(10#1#, 4);
          TenDaysCount <= conv_std_logic_vector(10#0#, 4);
        else
          DaysCount <= DaysCount;
          TenDaysCount <= TenDaysCount;
        end if;
      end if;
    end if;
  end process DaysCounter;

  --*******************************************************************

  --The process that generates the Months Date Count and incorporates the
  --DebouncedRunorHoldTime_H switch and the DebouncedTimeorDateMode_H switch and
  --the DebouncedSetMonths_H switch and the DebouncedSet10Months_H switch.
  MonthsCounter: process (SysClk, MasterReset_H) is --Process counts Months
  begin
    if (MasterReset_H = '1') then
      MonthsCount <= conv_std_logic_vector(10#1#, 4); --Sets cntr to 1 on Reset
      TenMonthsCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0 on Reset
      TotalMnthsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
         (TenHrsCntrCO24HrMode_H = '1') and (TotalDaysCntrCO_H = '1') then
        if (MonthsCount = conv_std_logic_vector(10#2#, 4)) and --->= NO
           (TenMonthsCount = conv_std_logic_vector(10#1#, 4)) then
          MonthsCount <= conv_std_logic_vector(10#1#, 4); --Count goes to 1 here
          TenMonthsCount <= conv_std_logic_vector(10#0#, 4); --reset 10Months Count
          TotalMnthsCntrCO_H <= '0';
        elsif (MonthsCount = conv_std_logic_vector(10#9#, 4)) and
              (TenMonthsCount = conv_std_logic_vector(10#0#, 4)) then
          MonthsCount <= conv_std_logic_vector(10#0#, 4);
          TenMonthsCount <= conv_std_logic_vector(10#1#, 4);
          TotalMnthsCntrCO_H <= '0';
        elsif (MonthsCount = conv_std_logic_vector(10#1#, 4)) and
              (TenMonthsCount = conv_std_logic_vector(10#1#, 4)) then
          MonthsCount <= conv_std_logic_vector(10#2#, 4);
          TenMonthsCount <= conv_std_logic_vector(10#1#, 4);
          TotalMnthsCntrCO_H <= '1'; --CO generated in this pass
        else
          MonthsCount <= MonthsCount + 1;
          TenMonthsCount <= TenMonthsCount;
          TotalMnthsCntrCO_H <= '0';
        end if;
      --Months Hold and Set functions for the Months Count in the Date Mode
      --This code does not count the Months it just increments the Months count
      --for setting the count
      --Hold Months counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSet10Mins_Mnths_H = '0') and
            (DebouncedSetMins_Mnths_H = '0') then
        MonthsCount <= MonthsCount; --Hold MonthsCount
        TenMonthsCount <= TenMonthsCount; --Hold TenMonthsCount
        TotalMnthsCntrCO_H <= TotalMnthsCntrCO_H; --Hold TotalMnthsCntrCO
      --Set Months count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSet10Mins_Mnths_H = '0') and
            (DebouncedSetMins_Mnths_H = '1') then
        if (TenMonthsCount = conv_std_logic_vector(10#0#, 4)) and
           (MonthsCount = conv_std_logic_vector(10#9#, 4)) then
          MonthsCount <= conv_std_logic_vector(10#1#, 4); --keeps offset of 1
          TenMonthsCount <= conv_std_logic_vector(10#0#, 4);
          TotalMnthsCntrCO_H <= '0';
        elsif (TenMonthsCount = conv_std_logic_vector(10#1#, 4)) and
              (MonthsCount = conv_std_logic_vector(10#2#, 4)) then
          MonthsCount <= conv_std_logic_vector(10#0#, 4);
          TenMonthsCount <= conv_std_logic_vector(10#1#, 4);
          TotalMnthsCntrCO_H <= '0';
        elsif (TenMonthsCount = conv_std_logic_vector(10#1#, 4)) and
              (MonthsCount = conv_std_logic_vector(10#1#, 4)) then
          TotalMnthsCntrCO_H <= '1'; --CO generated in this pass
          MonthsCount <= conv_std_logic_vector(10#2#, 4);
          TenMonthsCount <= TenMonthsCount;
        else
          MonthsCount <= MonthsCount + 1;
          TenMonthsCount <= TenMonthsCount;
          TotalMnthsCntrCO_H <= '0';
        end if;
      --Ten Months Hold and Set functions for the Ten Months Count in the Date Mode
      --This code does not count the Ten Months it just increments the Ten
      --Months count for setting the count
      --Hold Ten Months counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Mins_Mnths_H = '0') and (DebouncedSetMins_Mnths_H = '0') then
        MonthsCount <= MonthsCount; --Hold MonthsCount
        TenMonthsCount <= TenMonthsCount; --Hold TenMonthsCount
        TotalMnthsCntrCO_H <= TotalMnthsCntrCO_H; --Hold TotalMnthsCntrCO
      --Set Ten Months count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and
            (DebouncedSet10Mins_Mnths_H = '1') and (DebouncedSetMins_Mnths_H = '0') then
        if (TenMonthsCount = conv_std_logic_vector(10#0#, 4)) then
          TenMonthsCount <= conv_std_logic_vector(10#1#, 4);
          MonthsCount <= conv_std_logic_vector(10#0#, 4);
          TotalMnthsCntrCO_H <= '0';
        elsif (TenMonthsCount = conv_std_logic_vector(10#1#, 4)) then
          TenMonthsCount <= conv_std_logic_vector(10#0#, 4);
          MonthsCount <= conv_std_logic_vector(10#1#, 4);
          TotalMnthsCntrCO_H <= '0';
        else
          MonthsCount <= MonthsCount + 1;
          TenMonthsCount <= TenMonthsCount;
          TotalMnthsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process MonthsCounter;

  --*******************************************************************
  --I think this code is good.
  NeededMonthsSignalsforDaysCode: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      MonthFebruary_H <= '0';
      ThirtyDayMonths_H <= '0';
      ThirtyOneDayMonths_H <= '1';
    elsif (rising_edge(SysClk)) then
      if (TenMonthsCount = conv_std_logic_vector(10#0#, 4)) and
         (MonthsCount = conv_std_logic_vector(10#2#, 4)) then
        MonthFebruary_H <= '1';
        ThirtyDayMonths_H <= '0';
        ThirtyOneDayMonths_H <= '0';
      elsif
        --MonthFebruary_H <= '0';
        --ThirtyDayMonths_H <= '0'; --this and the next statement
        --ThirtyOneDayMonths_H <= '1'; --cannot both be true! NOT TRUE!
        --end if; --**Now trouble shoot this following section**
        ((TenMonthsCount = conv_std_logic_vector(10#1#, 4)) and
         (MonthsCount = conv_std_logic_vector(10#1#, 4))) or
        ((TenMonthsCount = conv_std_logic_vector(10#0#, 4)) and
         (MonthsCount = conv_std_logic_vector(10#4#, 4))) or
        ((TenMonthsCount = conv_std_logic_vector(10#0#, 4)) and
         (MonthsCount = conv_std_logic_vector(10#6#, 4))) or
        ((TenMonthsCount = conv_std_logic_vector(10#0#, 4)) and
         (MonthsCount = conv_std_logic_vector(10#9#, 4))) then
        ThirtyDayMonths_H <= '1'; --must be a 30 day month & it's not February
        ThirtyOneDayMonths_H <= '0';
        MonthFebruary_H <= '0';
      else
        ThirtyDayMonths_H <= '0';
        ThirtyOneDayMonths_H <= '1'; --default is a 31 day month & its not February
        MonthFebruary_H <= '0';
      end if;
    end if;
  end process NeededMonthsSignalsforDaysCode;

  --*******************************************************************

  --The new process that generates the Years Date Count and incorporates the
  --DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H switch and
  --the DebouncedSetSecs_Yrs_H switch
  YearsCounter: process (SysClk, MasterReset_H) is --Process counts Years
  begin
    if (MasterReset_H = '1') then
      YearsCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0 on Rst
      YearsCntrCO_H <= '0'; --Needed for count to initialize at 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
         (TenHrsCntrCO24HrMode_H = '1') and (TotalDaysCntrCO_H = '1') and
         (TotalMnthsCntrCO_H = '1') then
        if (YearsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          YearsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if 9
          YearsCntrCO_H <= '0';
        elsif (YearsCount = conv_std_logic_vector(10#8#, 4)) then
          YearsCount <= YearsCount + 1; --Counter gets incremented
          YearsCntrCO_H <= '1'; --generates the YearsCntrCO_H signal
        else
          YearsCount <= YearsCount + 1; --Counter gets incremented
          YearsCntrCO_H <= '0';
        end if;
      --Hold Years counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSetSecs_Yrs_H = '0') then
        YearsCount <= YearsCount; --Hold Mode
        YearsCntrCO_H <= YearsCntrCO_H;
      --Set Years count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSetSecs_Yrs_H = '1') then
        if (YearsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          YearsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
          YearsCntrCO_H <= '0';
        elsif (YearsCount = conv_std_logic_vector(10#8#, 4)) then
          YearsCount <= YearsCount + 1; --Counter gets incremented
          YearsCntrCO_H <= '1'; --Generates the YearsCntrCO_H signal
        else
          YearsCount <= YearsCount + 1; --Counter gets incremented
          YearsCntrCO_H <= '0';
        end if;
      end if;
    end if;
  end process YearsCounter;

  --The new process that generates the Ten Years Date Count and incorporates the
  --DebouncedRunorHold_H switch and the DebouncedSetTimeorDate_H switch and
  --the DebouncedSetSecs_Yrs_H switch
  TenYearsCounter: process (SysClk, MasterReset_H) is --Process cnts Ten Years
  begin
    if (MasterReset_H = '1') then
      TenYearsCount <= conv_std_logic_vector(10#0#, 4); --Sets cntr to 0
    elsif (rising_edge(SysClk)) then
      if (r_TMR_1HZ = '1') and (DebouncedRunorHoldTime_H = '0') and
         (TenMinsCntrCO_H = '1') and (MinsCntrCO_H = '1') and
         (TenSecsCntrCO_H = '1') and (SecsCntrCO_H = '1') and
         (TenHrsCntrCO24HrMode_H = '1') and (TotalDaysCntrCO_H = '1') and
         (TotalMnthsCntrCO_H = '1') and (YearsCntrCO_H = '1') then
        if (TenYearsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          TenYearsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
        else
          TenYearsCount <= TenYearsCount + 1; --Counter gets incremented
        end if;
      --Hold Ten Years counting function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSet10Secs_Yrs_H = '0') then
        TenYearsCount <= TenYearsCount; --Hold Mode
      --Set Ten Years count function code
      elsif (r_TMR_1Hz = '1') and (DebouncedRunorHoldTime_H = '1') and
            (DebouncedTimeorDateMode_H = '1') and (DebouncedSet10Secs_Yrs_H = '1') then
        if (TenYearsCount = conv_std_logic_vector(10#9#, 4)) then --->= NO
          TenYearsCount <= conv_std_logic_vector(10#0#, 4); --Set to 0 if was 9
        else
          TenYearsCount <= TenYearsCount + 1; --Counter gets incremented
        end if;
      end if;
    end if;
  end process TenYearsCounter;

  --*******************************************************************
  --This code needs checking for syntax and logic
  LeapYearDeterminationforMonthsCode: process (SysClk, MasterReset_H) is
  begin
    if (MasterReset_H = '1') then
      EvenDecade_H <= '0';
      LeapYearFlag_H <= '0';
    elsif (rising_edge(SysClk)) then
      if (TenYearsCount = conv_std_logic_vector(10#0#, 4)) or
         (TenYearsCount = conv_std_logic_vector(10#2#, 4)) or
         (TenYearsCount = conv_std_logic_vector(10#4#, 4)) or
         (TenYearsCount = conv_std_logic_vector(10#6#, 4)) or
         (TenYearsCount = conv_std_logic_vector(10#8#, 4)) then
        EvenDecade_H <= '1';
      else
        EvenDecade_H <= '0';
      end if;
      if ((YearsCount = conv_std_logic_vector(10#0#, 4)) and
          (EvenDecade_H = '1')) or
         ((YearsCount = conv_std_logic_vector(10#4#, 4)) and
          (EvenDecade_H = '1')) or
         ((YearsCount = conv_std_logic_vector(10#8#, 4)) and
          (EvenDecade_H = '1')) then
        LeapYearFlag_H <= '1';
      elsif ((YearsCount = conv_std_logic_vector(10#2#, 4)) and
             (EvenDecade_H = '0')) or
            ((YearsCount = conv_std_logic_vector(10#6#, 4)) and
             (EvenDecade_H = '0')) then
        LeapYearFlag_H <= '1';
      else
        LeapYearFlag_H <= '0';
      end if;
    end if;
  end process LeapYearDeterminationforMonthsCode;

  --*******************************************************************
  --For testing the Multiplexers
  --YearsCount <= conv_std_logic_vector(10#9#, 4); --Sets display to 9 years
  --TenYearsCount <= conv_std_logic_vector(10#9#, 4); --Sets display to 90 years
  --MonthsCount <= conv_std_logic_vector(10#2#, 4); --Sets display to 2 months
  --TenMonthsCount <= conv_std_logic_vector(10#1#, 4); --Sets display to 10 months
  --DaysCount <= conv_std_logic_vector(10#1#, 4); --Sets display to 1 day
  --TenDaysCount <= conv_std_logic_vector(10#3#, 4); --Sets display to 30 days

  --This is the process for implementing the Muxed 12TenHrsCnt or 24TenHrsCnt signal
  --Multiplexer - No.1
  --Using the 'process' method of implementation as James Cook suggested.
  Mode12or24TenHrSelect: process (SysClk) is --Selects 12 or 24 TenHrours
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedMode12or24Hour_H = '1')
        then MuxedTenHrsCnt <= TenHrsCnt_24HrMode;
        else MuxedTenHrsCnt <= TenHrsCnt_12HrMode;
      end if;
    end if;
  end process Mode12or24TenHrSelect;

  --This is the process for implementing the Muxed 12HourCnt or 24HourCnt signal
  --Multiplexer - No.2
  --Using the 'process' method of implementation as James Cook suggested.
  Mode12or24HrSelect: process (SysClk) is --Selects 12 Hours or 24 Hours
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedMode12or24Hour_H = '1')
        then MuxedHrsCnt <= HrsCnt_24HrMode;
        else MuxedHrsCnt <= HrsCnt_12HrMode;
      end if;
    end if;
  end process Mode12or24HrSelect;

  --This is the process for implementing the Muxed_Muxed 10HrsCnt or 10DaysCnt signal
  --Multiplexer - No.3
  --Using the 'process' method of implementation as James Cook suggested.
  Muxed_Muxed10Hrsor10DaysSelect: process (SysClk) is --Selects 10 Hours or 10 Days
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then Muxed_Muxed10Hrsor10DaysCnt <= TenDaysCount;
        else Muxed_Muxed10Hrsor10DaysCnt <= MuxedTenHrsCnt;
      end if;
    end if;
  end process Muxed_Muxed10Hrsor10DaysSelect;

  --This is the process for implementing the Muxed_Muxed HoursCnt or DaysCnt
  --Multiplexer - No.4
  --Using the 'process' method of implementation as James Cook suggested.
  Muxed_MuxedHoursorDaysSelect: process (SysClk) is --Selects Hours or Days
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then Muxed_MuxedHrsorDaysCnt <= DaysCount;
        else Muxed_MuxedHrsorDaysCnt <= MuxedHrsCnt;
      end if;
    end if;
  end process Muxed_MuxedHoursorDaysSelect;

  --This is the process for implementing the Muxed 10MinsCnt or 10MnthsCnt signal
  --Multiplexer - No.5
  --Using the 'process' method of implementation as James Cook suggested.
  Muxed10Minsor10MnthsSelect: process (SysClk) is --Selects 10 Mins or 10 Months
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then Muxed10Minsor10MnthsCnt <= TenMonthsCount;
        else Muxed10Minsor10MnthsCnt <= TenMinutesCount;
      end if;
    end if;
  end process Muxed10Minsor10MnthsSelect;

  --This is the process for implementing the Muxed MinsCnt or MnthsCnt signal
  --Multiplexer - No.6
  --Using the 'process' method of implementation as James Cook suggested.
  MuxedMinsorMnthsSelect: process (SysClk) is --Selects Minutes or Months
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then MuxedMinsorMnthsCnt <= MonthsCount;
        else MuxedMinsorMnthsCnt <= MinutesCount;
      end if;
    end if;
  end process MuxedMinsorMnthsSelect;

  --This is the process for implementing the Muxed 10SecsCnt or 10YearsCnt signal
  --Multiplexer - No.7
  --Using the 'process' method of implementation as James Cook suggested.
  Muxed10Secsor10YearsSelect: process (SysClk) is --Selects 10Secs or 10 Years
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then Muxed10Secsor10YrsCnt <= TenYearsCount;
        else Muxed10Secsor10YrsCnt <= TenSecondsCount;
      end if;
    end if;
  end process Muxed10Secsor10YearsSelect;

  --This is the process for implementing the Muxed SecsCnt or YearsCount
  --Multiplexer - No.8
  --Using the 'process' method of implementation as James Cook suggested.
  MuxedSecsorYearsSelect: process (SysClk) is --Selects Seconds or Years
  begin
    if (rising_edge(SysClk)) then
      if (DebouncedTimeorDateMode_H = '1')
        then MuxedSecsorYrsCnt <= YearsCount;
        else MuxedSecsorYrsCnt <= SecondsCount;
      end if;
    end if;
  end process MuxedSecsorYearsSelect;

  --This process is what decodes the Muxed 10Secs or 10Years Cnt for turning on
  --the proper display tube digit in the 10Seconds or 10Years display tube.
  --Decoder #5 for Tube #5.
  Muxed10Secsor10YrsCnt10BitDecoder: process (SysClk) is --Tube #5 Decoder
  begin
    if (rising_edge(SysClk)) then
      case Muxed10Secsor10YrsCnt is
        when "0000" => Muxed10Secsor10YrsCntDecodedCnt <= "0000000001"; --Tube 5, Digit 0
        when "0001" => Muxed10Secsor10YrsCntDecodedCnt <= "0000000010"; --Tube 5, Digit 1
        when "0010" => Muxed10Secsor10YrsCntDecodedCnt <= "0000000100"; --Tube 5, Digit 2
        when "0011" => Muxed10Secsor10YrsCntDecodedCnt <= "0000001000"; --Tube 5, Digit 3
        when "0100" => Muxed10Secsor10YrsCntDecodedCnt <= "0000010000"; --Tube 5, Digit 4
        when "0101" => Muxed10Secsor10YrsCntDecodedCnt <= "0000100000"; --Tube 5, Digit 5
        when "0110" => Muxed10Secsor10YrsCntDecodedCnt <= "0001000000"; --Tube 5, Digit 6
        when "0111" => Muxed10Secsor10YrsCntDecodedCnt <= "0010000000"; --Tube 5, Digit 7
        when "1000" => Muxed10Secsor10YrsCntDecodedCnt <= "0100000000"; --Tube 5, Digit 8
        when "1001" => Muxed10Secsor10YrsCntDecodedCnt <= "1000000000"; --Tube 5, Digit 9
        when others => Muxed10Secsor10YrsCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process Muxed10Secsor10YrsCnt10BitDecoder;

  Tube5Digit0 <= Muxed10Secsor10YrsCntDecodedCnt(0);
  Tube5Digit1 <= Muxed10Secsor10YrsCntDecodedCnt(1);
  Tube5Digit2 <= Muxed10Secsor10YrsCntDecodedCnt(2);
  Tube5Digit3 <= Muxed10Secsor10YrsCntDecodedCnt(3);
  Tube5Digit4 <= Muxed10Secsor10YrsCntDecodedCnt(4);
  Tube5Digit5 <= Muxed10Secsor10YrsCntDecodedCnt(5);
  Tube5Digit6 <= Muxed10Secsor10YrsCntDecodedCnt(6);
  Tube5Digit7 <= Muxed10Secsor10YrsCntDecodedCnt(7);
  Tube5Digit8 <= Muxed10Secsor10YrsCntDecodedCnt(8);
  Tube5Digit9 <= Muxed10Secsor10YrsCntDecodedCnt(9);

  --This process is what decodes the Muxed Secs or Years Cnt for turning on
  --the proper display tube digit in the Seconds or Years display tube.
  --Decoder #6 for Tube #6.
  MuxedSecsorYrsCnt10BitDecoder: process (SysClk) is --Tube #6 Decoder
  begin
    if (rising_edge(SysClk)) then
      case MuxedSecsorYrsCnt is
        when "0000" => MuxedSecsorYrsCntDecodedCnt <= "0000000001"; --Tube 6, Digit 0
        when "0001" => MuxedSecsorYrsCntDecodedCnt <= "0000000010"; --Tube 6, Digit 1
        when "0010" => MuxedSecsorYrsCntDecodedCnt <= "0000000100"; --Tube 6, Digit 2
        when "0011" => MuxedSecsorYrsCntDecodedCnt <= "0000001000"; --Tube 6, Digit 3
        when "0100" => MuxedSecsorYrsCntDecodedCnt <= "0000010000"; --Tube 6, Digit 4
        when "0101" => MuxedSecsorYrsCntDecodedCnt <= "0000100000"; --Tube 6, Digit 5
        when "0110" => MuxedSecsorYrsCntDecodedCnt <= "0001000000"; --Tube 6, Digit 6
        when "0111" => MuxedSecsorYrsCntDecodedCnt <= "0010000000"; --Tube 6, Digit 7
        when "1000" => MuxedSecsorYrsCntDecodedCnt <= "0100000000"; --Tube 6, Digit 8
        when "1001" => MuxedSecsorYrsCntDecodedCnt <= "1000000000"; --Tube 6, Digit 9
        when others => MuxedSecsorYrsCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process MuxedSecsorYrsCnt10BitDecoder;

  Tube6Digit0 <= MuxedSecsorYrsCntDecodedCnt(0);
  Tube6Digit1 <= MuxedSecsorYrsCntDecodedCnt(1);
  Tube6Digit2 <= MuxedSecsorYrsCntDecodedCnt(2);
  Tube6Digit3 <= MuxedSecsorYrsCntDecodedCnt(3);
  Tube6Digit4 <= MuxedSecsorYrsCntDecodedCnt(4);
  Tube6Digit5 <= MuxedSecsorYrsCntDecodedCnt(5);
  Tube6Digit6 <= MuxedSecsorYrsCntDecodedCnt(6);
  Tube6Digit7 <= MuxedSecsorYrsCntDecodedCnt(7);
  Tube6Digit8 <= MuxedSecsorYrsCntDecodedCnt(8);
  Tube6Digit9 <= MuxedSecsorYrsCntDecodedCnt(9);

  --This process is what decodes the Muxed 10Mins or 10Months Cnt for turning on
  --the proper display tube digit in the TenMinutes or TenMonths display tube.
  --Decoder #3 for Tube #3.
  Muxed10Minsor10MnthsCnt10BitDecoder: process (SysClk) is --Tube #3 Decoder
  begin
    if (rising_edge(SysClk)) then
      case Muxed10Minsor10MnthsCnt is
        when "0000" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000000001"; --Tube 3, Digit 0
        when "0001" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000000010"; --Tube 3, Digit 1
        when "0010" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000000100"; --Tube 3, Digit 2
        when "0011" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000001000"; --Tube 3, Digit 3
        when "0100" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000010000"; --Tube 3, Digit 4
        when "0101" => Muxed10Minsor10MnthsCntDecodedCnt <= "0000100000"; --Tube 3, Digit 5
        when others => Muxed10Minsor10MnthsCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process Muxed10Minsor10MnthsCnt10BitDecoder;

  Tube3Digit0 <= Muxed10Minsor10MnthsCntDecodedCnt(0);
  Tube3Digit1 <= Muxed10Minsor10MnthsCntDecodedCnt(1);
  Tube3Digit2 <= Muxed10Minsor10MnthsCntDecodedCnt(2);
  Tube3Digit3 <= Muxed10Minsor10MnthsCntDecodedCnt(3);
  Tube3Digit4 <= Muxed10Minsor10MnthsCntDecodedCnt(4);
  Tube3Digit5 <= Muxed10Minsor10MnthsCntDecodedCnt(5);

  --This process is what decodes the Muxed Minutes or Months Cnt for turning on
  --the proper display tube digit in the Minutes or Months display tube.
  --Decoder #4 for Tube #4.
  MuxedMinsorMnthsCnt10BitDecoder: process (SysClk) is --Tube #4 Decoder
  begin
    if (rising_edge(SysClk)) then
      case MuxedMinsorMnthsCnt is
        when "0000" => MuxedMinsorMnthsCntDecodedCnt <= "0000000001"; --Tube 4, Digit 0
        when "0001" => MuxedMinsorMnthsCntDecodedCnt <= "0000000010"; --Tube 4, Digit 1
        when "0010" => MuxedMinsorMnthsCntDecodedCnt <= "0000000100"; --Tube 4, Digit 2
        when "0011" => MuxedMinsorMnthsCntDecodedCnt <= "0000001000"; --Tube 4, Digit 3
        when "0100" => MuxedMinsorMnthsCntDecodedCnt <= "0000010000"; --Tube 4, Digit 4
        when "0101" => MuxedMinsorMnthsCntDecodedCnt <= "0000100000"; --Tube 4, Digit 5
        when "0110" => MuxedMinsorMnthsCntDecodedCnt <= "0001000000"; --Tube 4, Digit 6
        when "0111" => MuxedMinsorMnthsCntDecodedCnt <= "0010000000"; --Tube 4, Digit 7
        when "1000" => MuxedMinsorMnthsCntDecodedCnt <= "0100000000"; --Tube 4, Digit 8
        when "1001" => MuxedMinsorMnthsCntDecodedCnt <= "1000000000"; --Tube 4, Digit 9
        when others => MuxedMinsorMnthsCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process MuxedMinsorMnthsCnt10BitDecoder;

  Tube4Digit0 <= MuxedMinsorMnthsCntDecodedCnt(0);
  Tube4Digit1 <= MuxedMinsorMnthsCntDecodedCnt(1);
  Tube4Digit2 <= MuxedMinsorMnthsCntDecodedCnt(2);
  Tube4Digit3 <= MuxedMinsorMnthsCntDecodedCnt(3);
  Tube4Digit4 <= MuxedMinsorMnthsCntDecodedCnt(4);
  Tube4Digit5 <= MuxedMinsorMnthsCntDecodedCnt(5);
  Tube4Digit6 <= MuxedMinsorMnthsCntDecodedCnt(6);
  Tube4Digit7 <= MuxedMinsorMnthsCntDecodedCnt(7);
  Tube4Digit8 <= MuxedMinsorMnthsCntDecodedCnt(8);
  Tube4Digit9 <= MuxedMinsorMnthsCntDecodedCnt(9);

  --This process is what decodes the Muxed_Muxed 10Hrs or 10Days Cnt for turning
  --on the proper display tube digit in the 10Hours or 10Days display tube.
  --Decoder #1 for Tube #1.
  Muxed_Muxed10Hrsor10DaysCnt10BitDecoder: process (SysClk) is --Tube #1 Decoder
  begin
    if (rising_edge(SysClk)) then
      case Muxed_Muxed10Hrsor10DaysCnt is
        when "0000" => Muxed_Muxed10Hrsor10DaysCntDecodedCnt <= "0000000001"; --Tube1, Digit0
        when "0001" => Muxed_Muxed10Hrsor10DaysCntDecodedCnt <= "0000000010"; --Tube1, Digit1
        when "0010" => Muxed_Muxed10Hrsor10DaysCntDecodedCnt <= "0000000100"; --Tube1, Digit2
        when "0011" => Muxed_Muxed10Hrsor10DaysCntDecodedCnt <= "0000001000"; --Tube1, Digit3
        when others => Muxed_Muxed10Hrsor10DaysCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process Muxed_Muxed10Hrsor10DaysCnt10BitDecoder;

  Tube1Digit0 <= Muxed_Muxed10Hrsor10DaysCntDecodedCnt(0);
  Tube1Digit1 <= Muxed_Muxed10Hrsor10DaysCntDecodedCnt(1);
  Tube1Digit2 <= Muxed_Muxed10Hrsor10DaysCntDecodedCnt(2);
  Tube1Digit3 <= Muxed_Muxed10Hrsor10DaysCntDecodedCnt(3);

  --This process is what decodes the Muxed_Muxed Hrs or Days Cnt for turning on
  --the proper display tube digit in the Hours or Days display tube.
  --Decoder #2 for Tube #2.
  Muxed_MuxedHrsorDaysCnt10BitDecoder: process (SysClk) is --Tube #2 Decoder
  begin
    if (rising_edge(SysClk)) then
      case Muxed_MuxedHrsorDaysCnt is
        when "0000" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000000001"; --Tube 2, Digit 0
        when "0001" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000000010"; --Tube 2, Digit 1
        when "0010" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000000100"; --Tube 2, Digit 2
        when "0011" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000001000"; --Tube 2, Digit 3
        when "0100" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000010000"; --Tube 2, Digit 4
        when "0101" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000100000"; --Tube 2, Digit 5
        when "0110" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0001000000"; --Tube 2, Digit 6
        when "0111" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0010000000"; --Tube 2, Digit 7
        when "1000" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0100000000"; --Tube 2, Digit 8
        when "1001" => Muxed_MuxedHrsorDaysCntDecodedCnt <= "1000000000"; --Tube 2, Digit 9
        when others => Muxed_MuxedHrsorDaysCntDecodedCnt <= "0000000000";
      end case;
    end if;
  end process Muxed_MuxedHrsorDaysCnt10BitDecoder;

  Tube2Digit0 <= Muxed_MuxedHrsorDaysCntDecodedCnt(0);
  Tube2Digit1 <= Muxed_MuxedHrsorDaysCntDecodedCnt(1);
  Tube2Digit2 <= Muxed_MuxedHrsorDaysCntDecodedCnt(2);
  Tube2Digit3 <= Muxed_MuxedHrsorDaysCntDecodedCnt(3);
  Tube2Digit4 <= Muxed_MuxedHrsorDaysCntDecodedCnt(4);
  Tube2Digit5 <= Muxed_MuxedHrsorDaysCntDecodedCnt(5);
  Tube2Digit6 <= Muxed_MuxedHrsorDaysCntDecodedCnt(6);
  Tube2Digit7 <= Muxed_MuxedHrsorDaysCntDecodedCnt(7);
  Tube2Digit8 <= Muxed_MuxedHrsorDaysCntDecodedCnt(8);
  Tube2Digit9 <= Muxed_MuxedHrsorDaysCntDecodedCnt(9);

  --This is the test I have been using most - it loads the Debounced signal manually
  --to either a 1 or a 0 without the debouncer circuit working - with whatever it
  --happens to catch (the signal being "unbounced"). Then it outputs it.
  --Test: process (SysClk) is
  --begin
  --  if (rising_edge(SysClk)) then
  --    if (r_TMR_500HZ = '1') then
  --      if (SetHours_Days_H = '1') then
  --        DebouncedSetHours_Days_H <= '1';
  --        out_DebouncedTestSw <= DebouncedSetHours_Days_H;
  --      elsif (SetHours_Days_H = '0') then
  --        DebouncedSetHours_Days_H <= '0';
  --        out_DebouncedTestSw <= DebouncedSetHours_Days_H;
  --      else
  --        DebouncedSetHours_Days_H <= DebouncedSetHours_Days_H;
  --      end if;
  --    end if;
  --  end if;
  --end process Test;

  --This test loads the Debounced signal and then outputs it.
  --NewTest: process (SysClk) is
  --begin
  --  if (rising_edge(SysClk)) then
  --    if (r_TMR_500HZ = '1') then
  --      out_DebouncedTestSw <= DebouncedSetHours_Days_H;
  --    else
  --      out_DebouncedTestSw <= DebouncedSetHours_Days_H;
  --    end if;
  --  end if;
  --end process NewTest;

  out_r_TMR_500HZ <= r_TMR_500HZ;     --These timers don't go out
  --out_r_TMR_10HZ <= r_TMR_10HZ;     --are these statements needed? NO!
  --out_r_TMR_4HZ  <= r_TMR_4HZ;
  out_r_TMR_1HZ   <= r_TMR_1HZ;       --Same??
  --out_r_TMR_Half_HZ <= r_TMR_Half_HZ;
  out_led_drive   <= r_Blink_1HZ;
  out_DebouncedTestSw <= DebouncedSetHours_Days_H; --moved out of the debouncer
  --out_DebouncedTestSw <= DebouncedMode12or24Hour_H;
  --out_DebouncedTestSw <= r_TMR_500HZ;

end rtl;
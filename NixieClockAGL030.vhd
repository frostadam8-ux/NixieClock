-- Top level for the older clock that uses an AGL030V5-VQG100 (768 tiles).
--
-- The clock itself is NixieClockFPGA250Code.vhd, unchanged. This wrapper only
-- leaves out the three test-point outputs (out_r_TMR_500Hz, out_r_TMR_1HZ,
-- out_DebouncedTestSw): the old board has no test points for them, and an
-- unconstrained output would be placed on a pin of Libero's choosing.
-- Synthesis then removes the logic that drove them.
--
-- Pin assignments: NixieClock_AGL030_io.pdc (traced in AGL030_pin_trace.md).

library ieee;
use ieee.std_logic_1164.all;

entity NixieClockAGL030 is
  port (
    SysClk            : in  std_logic;
    PowerUpReset_L    : in  std_logic;
    ManualReset_H     : in  std_logic;
    RunorHoldTime_H   : in  std_logic;
    TimeorDateMode_H  : in  std_logic;
    Mode12or24Hour_H  : in  std_logic;
    SetSecs_Yrs_H     : in  std_logic;
    Set10Secs_Yrs_H   : in  std_logic;
    SetMins_Mnths_H   : in  std_logic;
    Set10Mins_Mnths_H : in  std_logic;
    SetHours_Days_H   : in  std_logic;
    Set10Hrs_Days_H   : in  std_logic;
    out_led_drive     : out std_logic;
    Tube1Digit0       : out std_logic;
    Tube1Digit1       : out std_logic;
    Tube1Digit2       : out std_logic;
    Tube1Digit3       : out std_logic;
    Tube2Digit0       : out std_logic;
    Tube2Digit1       : out std_logic;
    Tube2Digit2       : out std_logic;
    Tube2Digit3       : out std_logic;
    Tube2Digit4       : out std_logic;
    Tube2Digit5       : out std_logic;
    Tube2Digit6       : out std_logic;
    Tube2Digit7       : out std_logic;
    Tube2Digit8       : out std_logic;
    Tube2Digit9       : out std_logic;
    Tube3Digit0       : out std_logic;
    Tube3Digit1       : out std_logic;
    Tube3Digit2       : out std_logic;
    Tube3Digit3       : out std_logic;
    Tube3Digit4       : out std_logic;
    Tube3Digit5       : out std_logic;
    Tube4Digit0       : out std_logic;
    Tube4Digit1       : out std_logic;
    Tube4Digit2       : out std_logic;
    Tube4Digit3       : out std_logic;
    Tube4Digit4       : out std_logic;
    Tube4Digit5       : out std_logic;
    Tube4Digit6       : out std_logic;
    Tube4Digit7       : out std_logic;
    Tube4Digit8       : out std_logic;
    Tube4Digit9       : out std_logic;
    Tube5Digit0       : out std_logic;
    Tube5Digit1       : out std_logic;
    Tube5Digit2       : out std_logic;
    Tube5Digit3       : out std_logic;
    Tube5Digit4       : out std_logic;
    Tube5Digit5       : out std_logic;
    Tube5Digit6       : out std_logic;
    Tube5Digit7       : out std_logic;
    Tube5Digit8       : out std_logic;
    Tube5Digit9       : out std_logic;
    Tube6Digit0       : out std_logic;
    Tube6Digit1       : out std_logic;
    Tube6Digit2       : out std_logic;
    Tube6Digit3       : out std_logic;
    Tube6Digit4       : out std_logic;
    Tube6Digit5       : out std_logic;
    Tube6Digit6       : out std_logic;
    Tube6Digit7       : out std_logic;
    Tube6Digit8       : out std_logic;
    Tube6Digit9       : out std_logic
  );
end NixieClockAGL030;

architecture rtl of NixieClockAGL030 is
begin

  u_clock : entity work.NixieClockFPGA250Code
    port map (
      SysClk            => SysClk,
      PowerUpReset_L    => PowerUpReset_L,
      ManualReset_H     => ManualReset_H,
      RunorHoldTime_H   => RunorHoldTime_H,
      TimeorDateMode_H  => TimeorDateMode_H,
      Mode12or24Hour_H  => Mode12or24Hour_H,
      SetSecs_Yrs_H     => SetSecs_Yrs_H,
      Set10Secs_Yrs_H   => Set10Secs_Yrs_H,
      SetMins_Mnths_H   => SetMins_Mnths_H,
      Set10Mins_Mnths_H => Set10Mins_Mnths_H,
      SetHours_Days_H   => SetHours_Days_H,
      Set10Hrs_Days_H   => Set10Hrs_Days_H,
      out_r_TMR_500Hz   => open,
      out_r_TMR_1HZ     => open,
      out_led_drive     => out_led_drive,
      out_DebouncedTestSw => open,
      Tube1Digit0       => Tube1Digit0,
      Tube1Digit1       => Tube1Digit1,
      Tube1Digit2       => Tube1Digit2,
      Tube1Digit3       => Tube1Digit3,
      Tube2Digit0       => Tube2Digit0,
      Tube2Digit1       => Tube2Digit1,
      Tube2Digit2       => Tube2Digit2,
      Tube2Digit3       => Tube2Digit3,
      Tube2Digit4       => Tube2Digit4,
      Tube2Digit5       => Tube2Digit5,
      Tube2Digit6       => Tube2Digit6,
      Tube2Digit7       => Tube2Digit7,
      Tube2Digit8       => Tube2Digit8,
      Tube2Digit9       => Tube2Digit9,
      Tube3Digit0       => Tube3Digit0,
      Tube3Digit1       => Tube3Digit1,
      Tube3Digit2       => Tube3Digit2,
      Tube3Digit3       => Tube3Digit3,
      Tube3Digit4       => Tube3Digit4,
      Tube3Digit5       => Tube3Digit5,
      Tube4Digit0       => Tube4Digit0,
      Tube4Digit1       => Tube4Digit1,
      Tube4Digit2       => Tube4Digit2,
      Tube4Digit3       => Tube4Digit3,
      Tube4Digit4       => Tube4Digit4,
      Tube4Digit5       => Tube4Digit5,
      Tube4Digit6       => Tube4Digit6,
      Tube4Digit7       => Tube4Digit7,
      Tube4Digit8       => Tube4Digit8,
      Tube4Digit9       => Tube4Digit9,
      Tube5Digit0       => Tube5Digit0,
      Tube5Digit1       => Tube5Digit1,
      Tube5Digit2       => Tube5Digit2,
      Tube5Digit3       => Tube5Digit3,
      Tube5Digit4       => Tube5Digit4,
      Tube5Digit5       => Tube5Digit5,
      Tube5Digit6       => Tube5Digit6,
      Tube5Digit7       => Tube5Digit7,
      Tube5Digit8       => Tube5Digit8,
      Tube5Digit9       => Tube5Digit9,
      Tube6Digit0       => Tube6Digit0,
      Tube6Digit1       => Tube6Digit1,
      Tube6Digit2       => Tube6Digit2,
      Tube6Digit3       => Tube6Digit3,
      Tube6Digit4       => Tube6Digit4,
      Tube6Digit5       => Tube6Digit5,
      Tube6Digit6       => Tube6Digit6,
      Tube6Digit7       => Tube6Digit7,
      Tube6Digit8       => Tube6Digit8,
      Tube6Digit9       => Tube6Digit9
    );

end rtl;

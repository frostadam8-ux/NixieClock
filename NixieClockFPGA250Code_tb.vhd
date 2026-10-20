--------------------------------------------------------------------------------
-- Self-checking testbench for NixieClockFPGA250Code
--
-- The design's timer constants are generics, so this testbench shrinks them
-- (a "second" is 64 clocks) instead of needing a separate simulation copy of
-- the source. The FPGA build uses the generic defaults (the real 10 MHz values).
--
-- Every check reads the six nixie tube outputs (exactly what a person would
-- see) and compares them with the expected time/date. Any mismatch is
-- reported with "FAIL:" and the run ends with a PASSED / FAILED summary.
--
-- Tube layout:   Tube1 Tube2 : Tube3 Tube4 : Tube5 Tube6
--   time mode:    hours (tens/ones) : minutes : seconds
--   date mode:    day of month      : month   : year (2 digits)
--
-- Run with GHDL (see run_sim.sh):
--   ghdl -a --std=08 -fsynopsys NixieClockFPGA250Code.vhd NixieClockFPGA250Code_tb.vhd
--   ghdl -e --std=08 -fsynopsys NixieClockFPGA250Code_tb
--   ghdl -r --std=08 -fsynopsys NixieClockFPGA250Code_tb
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity NixieClockFPGA250Code_tb is
end entity NixieClockFPGA250Code_tb;

architecture sim of NixieClockFPGA250Code_tb is

    constant CLK_PERIOD : time    := 100 ns;  -- 10 MHz, same as the board
    constant TICK_CLKS  : natural := 64;      -- clocks per simulated "second"
    -- After a 1 Hz tick the counters, the mux and the decoder each add one
    -- register stage, so wait a few clocks before reading the tubes.
    constant SETTLE     : time    := 5 * CLK_PERIOD;

    signal SysClk            : std_logic := '0';
    signal PowerUpReset_L    : std_logic := '0';
    signal ManualReset_H     : std_logic := '0';
    signal RunorHoldTime_H   : std_logic := '0';
    signal TimeorDateMode_H  : std_logic := '0';
    signal Mode12or24Hour_H  : std_logic := '1';
    signal SetSecs_Yrs_H     : std_logic := '0';
    signal Set10Secs_Yrs_H   : std_logic := '0';
    signal SetMins_Mnths_H   : std_logic := '0';
    signal Set10Mins_Mnths_H : std_logic := '0';
    signal SetHours_Days_H   : std_logic := '0';
    signal Set10Hrs_Days_H   : std_logic := '0';

    signal out_r_TMR_500Hz, out_r_TMR_1HZ, out_led_drive, out_DebouncedTestSw : std_logic;

    -- Tube outputs bundled into vectors. Bit N = "digit N lit" (one-hot).
    signal Tube1 : std_logic_vector(3 downto 0);   -- digits 0-3 only
    signal Tube2 : std_logic_vector(9 downto 0);
    signal Tube3 : std_logic_vector(5 downto 0);   -- digits 0-5 only
    signal Tube4 : std_logic_vector(9 downto 0);
    signal Tube5 : std_logic_vector(9 downto 0);
    signal Tube6 : std_logic_vector(9 downto 0);

    signal sim_done   : boolean := false;
    signal error_count : natural := 0;

    -- Which digit a tube shows: 0-9, or -1 if it is blank / shows more than one.
    function tube_digit(v : std_logic_vector) return integer is
        variable d : integer := -1;
    begin
        for i in v'range loop
            if v(i) = '1' then
                if d /= -1 then
                    return -1;
                end if;
                d := i - v'low;
            elsif v(i) /= '0' then
                return -1;
            end if;
        end loop;
        return d;
    end function;

    -- Two tubes as a 2-digit number, or -1 if either tube is not a clean digit.
    function pair(tens, ones : integer) return integer is
    begin
        if tens < 0 or ones < 0 then
            return -1;
        end if;
        return tens * 10 + ones;
    end function;

    function two(n : integer) return string is
    begin
        if n < 0 then
            return "??";
        elsif n < 10 then
            return "0" & integer'image(n);
        else
            return integer'image(n);
        end if;
    end function;

begin

    clk_gen: process
    begin
        while not sim_done loop
            SysClk <= '0';
            wait for CLK_PERIOD / 2;
            SysClk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process clk_gen;

    uut: entity work.NixieClockFPGA250Code
        generic map (
            g_CNT_500Hz => 4,
            g_CNT_1HZ   => TICK_CLKS,
            g_LED_1HZ   => TICK_CLKS
        )
        port map (
            SysClk              => SysClk,
            PowerUpReset_L      => PowerUpReset_L,
            ManualReset_H       => ManualReset_H,
            RunorHoldTime_H     => RunorHoldTime_H,
            TimeorDateMode_H    => TimeorDateMode_H,
            Mode12or24Hour_H    => Mode12or24Hour_H,
            SetSecs_Yrs_H       => SetSecs_Yrs_H,
            Set10Secs_Yrs_H     => Set10Secs_Yrs_H,
            SetMins_Mnths_H     => SetMins_Mnths_H,
            Set10Mins_Mnths_H   => Set10Mins_Mnths_H,
            SetHours_Days_H     => SetHours_Days_H,
            Set10Hrs_Days_H     => Set10Hrs_Days_H,
            out_r_TMR_500Hz     => out_r_TMR_500Hz,
            out_r_TMR_1HZ       => out_r_TMR_1HZ,
            out_led_drive       => out_led_drive,
            out_DebouncedTestSw => out_DebouncedTestSw,
            Tube1Digit0 => Tube1(0), Tube1Digit1 => Tube1(1), Tube1Digit2 => Tube1(2), Tube1Digit3 => Tube1(3),
            Tube2Digit0 => Tube2(0), Tube2Digit1 => Tube2(1), Tube2Digit2 => Tube2(2), Tube2Digit3 => Tube2(3),
            Tube2Digit4 => Tube2(4), Tube2Digit5 => Tube2(5), Tube2Digit6 => Tube2(6), Tube2Digit7 => Tube2(7),
            Tube2Digit8 => Tube2(8), Tube2Digit9 => Tube2(9),
            Tube3Digit0 => Tube3(0), Tube3Digit1 => Tube3(1), Tube3Digit2 => Tube3(2),
            Tube3Digit3 => Tube3(3), Tube3Digit4 => Tube3(4), Tube3Digit5 => Tube3(5),
            Tube4Digit0 => Tube4(0), Tube4Digit1 => Tube4(1), Tube4Digit2 => Tube4(2), Tube4Digit3 => Tube4(3),
            Tube4Digit4 => Tube4(4), Tube4Digit5 => Tube4(5), Tube4Digit6 => Tube4(6), Tube4Digit7 => Tube4(7),
            Tube4Digit8 => Tube4(8), Tube4Digit9 => Tube4(9),
            Tube5Digit0 => Tube5(0), Tube5Digit1 => Tube5(1), Tube5Digit2 => Tube5(2), Tube5Digit3 => Tube5(3),
            Tube5Digit4 => Tube5(4), Tube5Digit5 => Tube5(5), Tube5Digit6 => Tube5(6), Tube5Digit7 => Tube5(7),
            Tube5Digit8 => Tube5(8), Tube5Digit9 => Tube5(9),
            Tube6Digit0 => Tube6(0), Tube6Digit1 => Tube6(1), Tube6Digit2 => Tube6(2), Tube6Digit3 => Tube6(3),
            Tube6Digit4 => Tube6(4), Tube6Digit5 => Tube6(5), Tube6Digit6 => Tube6(6), Tube6Digit7 => Tube6(7),
            Tube6Digit8 => Tube6(8), Tube6Digit9 => Tube6(9)
        );

    stim: process

        -- The three 2-digit numbers currently on the tubes (left, middle, right)
        variable l, m, r : integer;

        procedure read_tubes is
        begin
            l := pair(tube_digit(Tube1), tube_digit(Tube2));
            m := pair(tube_digit(Tube3), tube_digit(Tube4));
            r := pair(tube_digit(Tube5), tube_digit(Tube6));
        end procedure;

        procedure check(el, em, er : integer; what : string) is
        begin
            read_tubes;
            if l /= el or m /= em or r /= er then
                report "FAIL: " & what & ": tubes show " & two(l) & " " & two(m) & " " & two(r)
                     & ", expected " & two(el) & " " & two(em) & " " & two(er)
                    severity error;
                error_count <= error_count + 1;
                wait for 0 ns;
            end if;
        end procedure;

        -- Wait for n 1 Hz ticks, then let the display pipeline settle.
        procedure tick(n : natural) is
        begin
            for i in 1 to n loop
                wait until rising_edge(out_r_TMR_1HZ);
            end loop;
            wait for SETTLE;
        end procedure;

        -- Reset is released just after a 1 Hz tick (the 1 Hz timer itself is
        -- not reset), so the debouncers have time to pick up the switches
        -- again before the next tick.
        procedure do_reset is
        begin
            PowerUpReset_L <= '0';
            wait until rising_edge(out_r_TMR_1HZ);
            wait for 2 * CLK_PERIOD;
            PowerUpReset_L <= '1';
            wait for 20 * CLK_PERIOD;
        end procedure;

        -- Change a mode switch and give the debouncer and mux time to follow.
        procedure set_switch(signal sw : out std_logic; value : std_logic) is
        begin
            sw <= value;
            tick(1);
        end procedure;

        -- Hold a "set" button for exactly n ticks. In Hold mode the design
        -- steps the selected digit once per 1 Hz tick while the button is
        -- held, so this advances that digit n times. The button goes down
        -- just after a tick (the debouncer needs ~12 clocks, well under a
        -- tick) and comes up just after the n-th tick.
        procedure press(signal sw : out std_logic; n : natural) is
        begin
            if n = 0 then
                return;
            end if;
            sw <= '1';
            tick(n);
            sw <= '0';
            tick(1);  -- release, and prove the digit stops moving
        end procedure;

        -- From a freshly reset clock (00:00:00, 01-01-00), in Hold, set the
        -- time with the set buttons. Ten-digits first: setting a tens digit
        -- can clear the ones digit.
        procedure set_time(hh, mm, ss : natural) is
        begin
            set_switch(TimeorDateMode_H, '0');
            press(Set10Hrs_Days_H, hh / 10);
            press(SetHours_Days_H, hh mod 10);
            press(Set10Mins_Mnths_H, mm / 10);
            press(SetMins_Mnths_H, mm mod 10);
            press(Set10Secs_Yrs_H, ss / 10);
            press(SetSecs_Yrs_H, ss mod 10);
            check(hh, mm, ss, "time after setting");
        end procedure;

        -- From a freshly reset clock (01-01-00), in Hold, set the date.
        -- Year first (leap year flag), then month (month length), then day.
        procedure set_date(dd, mo, yy : natural) is
        begin
            set_switch(TimeorDateMode_H, '1');
            press(Set10Secs_Yrs_H, yy / 10);
            press(SetSecs_Yrs_H, yy mod 10);
            if mo >= 10 then
                press(Set10Mins_Mnths_H, 1);      -- 01 -> 10
                press(SetMins_Mnths_H, mo - 10);
            else
                press(SetMins_Mnths_H, mo - 1);   -- from 01
            end if;
            -- Days: step the ones digit 01 -> 0x first, then the tens digit.
            -- (Ten-day steps keep the ones digit, except 1->2 in February and
            -- 2->3, which go to x0; fix up the ones digit after if needed.)
            if dd mod 10 /= 0 then
                press(SetHours_Days_H, (dd mod 10) - 1);
            else
                press(SetHours_Days_H, 8);        -- 01 -> 09
            end if;
            read_tubes;
            for i in 1 to 4 loop
                exit when l / 10 = dd / 10;
                press(Set10Hrs_Days_H, 1);
                read_tubes;
            end loop;
            for i in 1 to 10 loop
                exit when l = dd;
                press(SetHours_Days_H, 1);
                read_tubes;
            end loop;
            check(dd, mo, yy, "date after setting");
        end procedure;

        -- Set a full time and date from reset, then switch to Run.
        procedure start_at(hh, mm, ss, dd, mo, yy : natural; show_date : std_logic) is
        begin
            RunorHoldTime_H <= '1';
            do_reset;
            tick(1);
            set_time(hh, mm, ss);
            set_date(dd, mo, yy);
            TimeorDateMode_H <= show_date;
            -- Release Hold right after a tick, so the first counted second is
            -- the next tick.
            RunorHoldTime_H <= '0';
            wait for 20 * CLK_PERIOD;   -- debouncer settles before next tick
        end procedure;

        -- Starting at hh:mm:ss on dd-mo-yy, let it run across midnight and
        -- check the date changes on exactly the right tick.
        procedure midnight(dd, mo, yy, ndd, nmo, nyy : natural; what : string) is
        begin
            start_at(23, 59, 57, dd, mo, yy, '1');
            tick(2);
            check(dd, mo, yy, what & ": date at 23:59:59");
            tick(1);
            check(ndd, nmo, nyy, what & ": date after midnight");
            set_switch(TimeorDateMode_H, '0');
            check(0, 0, 1, what & ": time after midnight");
        end procedure;

        variable secs : natural;

    begin
        ------------------------------------------------------------------
        -- 1) Reset values
        ------------------------------------------------------------------
        report "TEST 1: reset values";
        RunorHoldTime_H  <= '1';
        TimeorDateMode_H <= '0';
        Mode12or24Hour_H <= '1';
        do_reset;
        tick(1);
        check(0, 0, 0, "24 hour time after reset");
        set_switch(Mode12or24Hour_H, '0');
        check(12, 0, 0, "12 hour time after reset (midnight is 12)");
        set_switch(Mode12or24Hour_H, '1');
        set_switch(TimeorDateMode_H, '1');
        check(1, 1, 0, "date after reset");
        set_switch(TimeorDateMode_H, '0');

        ------------------------------------------------------------------
        -- 2) A whole day in Run mode, checking the display every second,
        --    then the date has moved on by exactly one day.
        ------------------------------------------------------------------
        report "TEST 2: run a full 24 hours, checking every second";
        do_reset;
        RunorHoldTime_H <= '0';   -- the next tick is the first second
        secs := 0;
        for i in 1 to 86400 loop
            tick(1);
            secs := (secs + 1) mod 86400;
            read_tubes;
            if l /= secs / 3600 or m /= (secs / 60) mod 60 or r /= secs mod 60 then
                check(secs / 3600, (secs / 60) mod 60, secs mod 60,
                      "running time at second " & integer'image(i));
                exit;   -- one report is enough
            end if;
        end loop;
        check(0, 0, 0, "time after 24 hours");
        set_switch(TimeorDateMode_H, '1');
        check(2, 1, 0, "date after 24 hours");
        set_switch(TimeorDateMode_H, '0');

        ------------------------------------------------------------------
        -- 3) Hold freezes the time
        ------------------------------------------------------------------
        report "TEST 3: hold";
        RunorHoldTime_H <= '1';
        tick(1);
        read_tubes;
        tick(5);
        check(l, m, r, "time should not move in Hold");

        ------------------------------------------------------------------
        -- 4) Setting the 24 hour clock (the author flagged "Told to do 2
        --    different things when 10Hours = 2!"). Tens of hours steps
        --    0 -> 1 -> 2 -> 0 and clears the ones digit; ones of hours steps
        --    20 -> 21 -> 22 -> 23 -> 00. No illegal hour (24..29) is ever shown.
        ------------------------------------------------------------------
        report "TEST 4: setting hours in 24 hour mode";
        do_reset;
        tick(1);
        press(Set10Hrs_Days_H, 2);
        check(20, 0, 0, "tens of hours pressed twice");
        press(SetHours_Days_H, 3);
        check(23, 0, 0, "then ones of hours pressed three times");
        press(SetHours_Days_H, 1);
        check(0, 0, 0, "ones of hours pressed again at 23 wraps to 00");
        press(Set10Hrs_Days_H, 3);
        check(0, 0, 0, "tens of hours wraps 2 -> 0");
        -- And the carry into the date still works after setting 23:xx
        midnight(1, 1, 0, 2, 1, 0, "set to 23:59:57 then run");

        ------------------------------------------------------------------
        -- 5) Month ends
        ------------------------------------------------------------------
        report "TEST 5: end of each kind of month";
        midnight(31, 1, 23, 1, 2, 23, "Jan 31");
        midnight(28, 2, 23, 1, 3, 23, "Feb 28, 2023 (not a leap year)");
        midnight(28, 2, 24, 29, 2, 24, "Feb 28, 2024 (leap year)");
        midnight(29, 2, 24, 1, 3, 24, "Feb 29, 2024 (leap year)");
        midnight(29, 2, 0, 1, 3, 0, "Feb 29, 2000 (leap year)");
        midnight(28, 2, 96, 29, 2, 96, "Feb 28, 2096 (leap year, odd decade)");
        midnight(28, 2, 90, 1, 3, 90, "Feb 28, 2090 (not a leap year)");
        midnight(30, 4, 23, 1, 5, 23, "Apr 30");
        midnight(29, 4, 23, 30, 4, 23, "Apr 29");
        midnight(30, 11, 23, 1, 12, 23, "Nov 30");
        midnight(30, 12, 23, 31, 12, 23, "Dec 30");
        midnight(31, 12, 23, 1, 1, 24, "Dec 31 -> new year");
        midnight(31, 12, 99, 1, 1, 0, "Dec 31, 2099 -> 2000");
        midnight(31, 12, 9, 1, 1, 10, "Dec 31, 2009 -> 2010");

        ------------------------------------------------------------------
        -- 6) The day carry flagged by the author: "Cannot generate a proper
        --    Carry Out when setting the Tens Days count!"
        ------------------------------------------------------------------
        report "TEST 6: day carry when the day is set before the month";
        -- Set Jan 30 (not the last day of January), then change the month to
        -- April, which makes the 30th the last day. The old code kept the
        -- stale "not last day" carry, so April 30 rolled over to April 1.
        RunorHoldTime_H <= '1';
        do_reset;
        tick(1);
        set_time(23, 59, 57);
        set_switch(TimeorDateMode_H, '1');
        press(Set10Hrs_Days_H, 3);
        check(30, 1, 0, "Jan 30 set with the tens of days button");
        press(SetMins_Mnths_H, 3);
        check(30, 4, 0, "then the month set to April");
        RunorHoldTime_H <= '0';
        wait for 20 * CLK_PERIOD;
        tick(3);
        check(1, 5, 0, "Apr 30 (day set before month) -> May 1");

        -- Same idea with an impossible day left over: Jan 31, then set the
        -- month to February. The old code counted on to day "32" (a blank
        -- tube). Now the clock moves on to March 1 at midnight.
        RunorHoldTime_H <= '1';
        do_reset;
        tick(1);
        set_time(23, 59, 57);
        set_switch(TimeorDateMode_H, '1');
        press(Set10Hrs_Days_H, 3);
        press(SetHours_Days_H, 1);
        check(31, 1, 0, "Jan 31 set");
        press(SetMins_Mnths_H, 1);
        check(31, 2, 0, "then the month set to February");
        RunorHoldTime_H <= '0';
        wait for 20 * CLK_PERIOD;
        tick(3);
        check(1, 3, 0, "Feb 31 (left over from setting) -> Mar 1");

        report "TEST 6b: setting the tens of days in February";
        -- Non leap year February: 19 then tens-of-days used to give an illegal
        -- Feb 29. It now goes to 20, like the leap year code already did.
        RunorHoldTime_H <= '1';
        do_reset;
        tick(1);
        set_switch(TimeorDateMode_H, '1');
        press(SetSecs_Yrs_H, 3);
        press(SetMins_Mnths_H, 1);
        press(SetHours_Days_H, 8);
        press(Set10Hrs_Days_H, 1);
        check(19, 2, 3, "Feb 19, 2003");
        press(Set10Hrs_Days_H, 1);
        check(20, 2, 3, "tens of days from Feb 19 (not 29 in a non leap year)");
        press(SetHours_Days_H, 8);
        check(28, 2, 3, "Feb 28 by the ones of days button");
        press(SetHours_Days_H, 1);
        check(1, 2, 3, "ones of days past Feb 28 wraps to 01");

        ------------------------------------------------------------------
        -- 7) 12 hour mode shows the same time as 24 hour mode, and setting
        --    the time in either mode sets the one real time.
        ------------------------------------------------------------------
        report "TEST 7: 12 hour mode";
        RunorHoldTime_H <= '1';
        TimeorDateMode_H <= '0';
        do_reset;
        tick(1);
        press(Set10Hrs_Days_H, 1);
        press(SetHours_Days_H, 5);
        check(15, 0, 0, "15:00 set in 24 hour mode");
        set_switch(Mode12or24Hour_H, '0');
        check(3, 0, 0, "15:00 shown in 12 hour mode");
        press(SetHours_Days_H, 2);
        check(5, 0, 0, "ones of hours pressed twice in 12 hour mode");
        set_switch(Mode12or24Hour_H, '1');
        check(17, 0, 0, "the time set in 12 hour mode, shown in 24 hour mode");
        set_switch(Mode12or24Hour_H, '0');
        -- 12 hour display through a whole day, every hour change
        do_reset;
        RunorHoldTime_H <= '0';
        for hr in 0 to 23 loop
            if hr mod 12 = 0 then
                check(12, 0, 0, "12 hour display at hour " & integer'image(hr));
            else
                check(hr mod 12, 0, 0, "12 hour display at hour " & integer'image(hr));
            end if;
            tick(3600);
        end loop;
        set_switch(Mode12or24Hour_H, '1');

        ------------------------------------------------------------------
        -- 8) Manual reset button and the LED / debug outputs
        ------------------------------------------------------------------
        report "TEST 8: manual reset button";
        -- Clock running, button held for several seconds: the time must
        -- stay at zero the whole time, then start counting from zero.
        RunorHoldTime_H <= '0';
        tick(10);
        ManualReset_H <= '1';
        for i in 1 to 3 loop
            tick(1);
            -- (while in reset the switch debouncers read '0', so the display
            -- is in 12 hour mode, where midnight shows as 12)
            check(12, 0, 0, "time while the manual reset button is held");
        end loop;
        ManualReset_H <= '0';
        wait for 20 * CLK_PERIOD;
        check(0, 0, 0, "time after the manual reset button");
        tick(1);
        check(0, 0, 1, "clock runs again after the manual reset button");
        RunorHoldTime_H <= '1';
        tick(1);
        SetHours_Days_H <= '1';
        wait for 20 * CLK_PERIOD;
        if out_DebouncedTestSw /= '1' then
            report "FAIL: out_DebouncedTestSw does not go high with the SetHours button" severity error;
            error_count <= error_count + 1;
        end if;
        SetHours_Days_H <= '0';
        wait for 20 * CLK_PERIOD;
        if out_DebouncedTestSw /= '0' then
            report "FAIL: out_DebouncedTestSw does not go low with the SetHours button" severity error;
            error_count <= error_count + 1;
        end if;
        -- The LED blinks: it changes every TICK_CLKS clocks
        if out_led_drive'last_event > TICK_CLKS * CLK_PERIOD then
            report "FAIL: out_led_drive is not blinking" severity error;
            error_count <= error_count + 1;
        end if;

        ------------------------------------------------------------------
        if error_count = 0 then
            report "TESTBENCH PASSED" severity note;
        else
            report "TESTBENCH FAILED: " & integer'image(error_count) & " check(s) failed" severity error;
        end if;
        sim_done <= true;
        wait;
    end process stim;

end architecture sim;

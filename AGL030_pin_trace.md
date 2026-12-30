# AGL030 (old clock) pin trace sheet

The old main board uses the same headers as the Rev 4.0 board (J1/J2 to the
tube board, P3/P4 to the switch board), so each signal still leaves the main
board on the same header pin. Only the route from that header pin to the
FPGA may differ. Fill in the **Old pin** column.

## How to measure

- Power **off**, meter on ohms.
- One probe on the header pin, the other on the FPGA lead (or on the FPGA-side
  pad of that signal's series resistor, which is easier than a 0.5 mm lead).
- A correct match reads about the value in the **Expect** column (the series
  resistor). Anything open (OL) is not the right pin.
- FPGA pin 1 is at the dot on the chip; pins count counter-clockwise,
  25 per side (1-25 left, 26-50 bottom, 51-75 right, 76-100 top, with the
  chip oriented so pin 1 is top-left).
- The old board is **not** routed the same as Rev 4.0 (the reset moved from
  pin 6 to pin 12, which is a ground pin on the AGL250 board), so trace every
  row.

## Inputs and clock

| Signal | Leaves main board at | Expect | Rev 4.0 pin | Old pin |
|---|---|---|---|---|
| SysClk | X1 oscillator pad 3 (output) | 249 Ω (old board: 0 Ω, no resistor) | 13 | 13 |
| PowerUpReset_L | U5 (MCP809) pin 2 | 4.99 kΩ | 6 | 12 |
| TimeorDateMode_H | P3 pin 26 | 4.99 kΩ | 63 | |
| Tube1Digit1 | J1 pin 15 | 4.99 kΩ | 76 | |
| Tube6Digit9 | J2 pin 12 | 4.99 kΩ | 44 | |
| ManualReset_H | P3 pin 22 | 4.99 kΩ | 61 | |
| RunorHoldTime_H | P3 pin 24 | 4.99 kΩ | 62 | |
| Mode12or24Hour_H | P3 pin 28 | 4.99 kΩ | 64 | |
| SetSecs_Yrs_H | P3 pin 30 | 4.99 kΩ | 65 | |
| Set10Secs_Yrs_H | P3 pin 32 | 4.99 kΩ | 69 | |
| SetMins_Mnths_H | P3 pin 34 | 4.99 kΩ | 70 | |
| Set10Mins_Mnths_H | P3 pin 36 | 4.99 kΩ | 71 | |
| SetHours_Days_H | P3 pin 38 | 4.99 kΩ | 72 | |
| Set10Hrs_Days_H | P3 pin 40 | 4.99 kΩ | 73 | |
| out_led_drive (1 s LED) | P4 pin 30 | 1 kΩ | 45 | |

## J1 (left tube header, odd pins)

| Signal | J1 pin | Rev 4.0 pin | Old pin |
|---|---|---|---|
| Tube1Digit1 | 15 | 76 | (above) |
| Tube1Digit0 | 17 | 77 | |
| Tube1Digit2 | 19 | 78 | |
| Tube1Digit3 | 21 | 79 | |
| Tube2Digit8 | 23 | 80 | |
| Tube2Digit1 | 25 | 81 | |
| Tube2Digit4 | 27 | 82 | |
| Tube2Digit0 | 29 | 83 | |
| Tube2Digit2 | 31 | 84 | |
| Tube2Digit6 | 33 | 85 | |
| Tube2Digit9 | 35 | 86 | |
| Tube2Digit3 | 37 | 90 | |
| Tube2Digit7 | 39 | 91 | |
| Tube2Digit5 | 41 | 92 | |
| Tube3Digit4 | 43 | 93 | |
| Tube3Digit0 | 45 | 94 | |
| Tube3Digit2 | 47 | 95 | |
| Tube3Digit3 | 49 | 96 | |
| Tube3Digit5 | 51 | 97 | |
| Tube3Digit1 | 53 | 98 | |
| Tube4Digit0 | 55 | 2 | |
| Tube4Digit2 | 57 | 3 | |
| Tube4Digit6 | 59 | 4 | |
| Tube4Digit9 | 61 | 5 | |

## J2 (right tube header, even pins)

| Signal | J2 pin | Rev 4.0 pin | Old pin |
|---|---|---|---|
| Tube6Digit9 | 12 | 44 | (above) |
| Tube6Digit6 | 14 | 43 | |
| Tube6Digit2 | 16 | 42 | |
| Tube6Digit0 | 18 | 41 | |
| Tube6Digit4 | 20 | 40 | |
| Tube6Digit1 | 22 | 36 | |
| Tube6Digit8 | 24 | 35 | |
| Tube6Digit5 | 26 | 34 | |
| Tube6Digit7 | 28 | 33 | |
| Tube6Digit3 | 30 | 32 | |
| Tube5Digit0 | 32 | 31 | |
| Tube5Digit4 | 34 | 30 | |
| Tube5Digit1 | 36 | 29 | |
| Tube5Digit8 | 38 | 28 | |
| Tube5Digit5 | 40 | 27 | |
| Tube5Digit7 | 42 | 26 | |
| Tube5Digit3 | 44 | 23 | |
| Tube5Digit9 | 46 | 22 | |
| Tube5Digit6 | 48 | 21 | |
| Tube5Digit2 | 50 | 20 | |
| Tube4Digit4 | 52 | 16 | |
| Tube4Digit1 | 54 | 15 | |
| Tube4Digit8 | 56 | 11 | |
| Tube4Digit5 | 58 | 10 | |
| Tube4Digit7 | 60 | 8 | |
| Tube4Digit3 | 62 | 7 | |

## Not needed

The three test outputs (out_r_TMR_500Hz, out_r_TMR_1HZ, out_DebouncedTestSw,
pins 57-59 on Rev 4.0) only go to unused test points. The AGL030 version can
drop them, so they don't need tracing.

## How it works

This design implements a synchronous 7-state Finite State Machine (FSM) traffic light controller for a two-road intersection (Main Road and Side Road) with a dedicated pedestrian crossing, emergency override, night caution mode, and selectable tick prescaler.

### FSM States and Timing

| State | Code (`uio[2:0]`) | Main Road | Side Road | Pedestrian | Output (`uo_out`) | Duration (ticks) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `S_MAIN_GREEN` | `000` | Green | Red | Red | `0x8C` | 6 (10 if `ext_main=1`) |
| `S_MAIN_YELLOW` | `001` | Yellow | Red | Red | `0x8A` | 2 |
| `S_ALL_RED_1` | `010` | Red | Red | Red | `0x89` | 1 |
| `S_SIDE_GREEN` | `011` | Red | Green | Red | `0xA1` | 4 |
| `S_SIDE_YELLOW` | `100` | Red | Yellow | Red | `0x91` | 2 |
| `S_ALL_RED_2` | `101` | Red | Red | Red | `0x89` | 1 |
| `S_PED_WALK` | `110` | Red | Red | Green | `0x49` | 4 (when `ped_req` latched) |

### Operating Modes

- **Normal Operation:** Cycles automatically through Main Road and Side Road phases with 1-tick All-Red safety intervals (`S_ALL_RED_1`, `S_ALL_RED_2`) between transitions. Setting `ext_main` (`ui[5]`) extends `S_MAIN_GREEN` from 6 to 10 ticks.
- **Pedestrian Crossing (`ui[0]`):** Any high pulse on `ped_req` is latched into `ped_latched` (`uio[3]`). After `S_ALL_RED_2`, the controller enters `S_PED_WALK` for 4 ticks and clears the latch.
- **Emergency Override (`ui[1]`):** Highest priority. Immediately forces all lights to Red (`uo_out = 0x89`), clears `ped_latched`, and holds the FSM in `S_ALL_RED_2` for safe recovery once released.
- **Night Mode (`ui[2]`):** Flashes both Yellow lights (`0x12` / `0x00`) at the selected tick rate while holding the FSM in `S_ALL_RED_2`.
- **Tick Prescaler (`ui[4:3]`):** Selects clock division per tick:
  - `00`: 1 clock cycle (fast simulation/testing)
  - `01`: 8 clock cycles
  - `10`: 65,536 clock cycles (~6.5 ms at 10 MHz)
  - `11`: 8,388,608 clock cycles (~0.84 s at 10 MHz)

## How to test

1. Apply a 10 MHz clock to `clk` and assert active-low reset (`rst_n = 0` for at least 2 clock cycles, then `rst_n = 1`).
2. Set `ui[4:3] = 2'b11` for real-time visual testing (~0.84 s per tick) or `2'b00` for logic analyzer verification.
3. Monitor `uo[2:0]` (Main Red, Yellow, Green), `uo[5:3]` (Side Red, Yellow, Green), `uo[7:6]` (Pedestrian Red, Green), and `uio[3:0]` (`ped_latched` and FSM `state[2:0]`).
4. Pulse `ui[0]` (`ped_req`) high and confirm `uio[3]` latches high and `uo[6]` (`ped_green`) activates for 4 ticks after `S_ALL_RED_2`.
5. Set `ui[5]` (`ext_main`) high and confirm `S_MAIN_GREEN` lasts 10 ticks instead of 6.
6. Assert `ui[1]` (`emergency`) to verify immediate All-Red (`uo_out = 0x89`).
7. Assert `ui[2]` (`night_mode`) with `ui[1] = 0` to verify alternating flashing yellow (`0x12` and `0x00`).

## External hardware

Optional LEDs (e.g., an 8-LED PMOD bar) or a logic analyzer connected to `uo[7:0]` to observe the traffic lights and `uio[3:0]` to inspect the internal FSM state and pedestrian latch.

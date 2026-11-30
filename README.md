![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# Traffic Light Controller (`tt_um_traffic_light`)

- [Read the full project documentation](docs/info.md)

## Overview

This repository contains a **Traffic Light Controller** ASIC design developed for **Tiny Tapeout** (1×1 tile, SKY130A PDK). The core logic is implemented in Verilog (`src/project.v`) as a synchronous **7-state Moore Finite State Machine (FSM)** running at **10 MHz**, controlling a two-road intersection (Main Road and Side Road) with an integrated pedestrian crossing.

## Key Features

- **7-State Synchronous Moore FSM** with dedicated all-red safety clearance phases between conflicting traffic flows.
- **Pedestrian Crossing Support** with request latching (`ped_req` / `ped_latched`), ensuring pedestrian requests are remembered and served safely during the cycle.
- **Emergency Override (`emergency`)** to immediately handle emergency conditions safely.
- **Night Mode (`night_mode`)** for low-traffic / nighttime intersection operation.
- **Main Road Extension (`ext_main`)** to extend the green phase on the main road when needed.
- **Configurable Timing Prescaler (`speed_sel`)** allowing adjustable tick rates for both simulation and hardware demonstration.
- **Real-Time Debug Outputs** exposing the current FSM state and latched pedestrian request status via the bidirectional pins.

## FSM States

The controller transitions synchronously across seven states:

1. `S_MAIN_GREEN` – Main road green, side road and pedestrian red.
2. `S_MAIN_YELLOW` – Main road yellow warning phase.
3. `S_ALL_RED_1` – Safety clearance phase (all lights red) before switching to the side road.
4. `S_SIDE_GREEN` – Side road green, main road and pedestrian red.
5. `S_SIDE_YELLOW` – Side road yellow warning phase.
6. `S_ALL_RED_2` – Safety clearance phase (all lights red) before returning to main or serving pedestrians.
7. `S_PED_WALK` – Pedestrian crossing green phase (all vehicle lights red).

## Pinout

| Pin | Direction | Signal | Description |
| :--- | :---: | :--- | :--- |
| `ui_in[0]` | Input | `ped_req` | Pedestrian crossing request |
| `ui_in[1]` | Input | `emergency` | Emergency override |
| `ui_in[2]` | Input | `night_mode` | Night mode enable |
| `ui_in[4:3]` | Input | `speed_sel[1:0]` | Configurable tick prescaler selection |
| `ui_in[5]` | Input | `ext_main` | Extend main road green phase |
| `ui_in[7:6]` | Input | — | Unused |
| `uo_out[0]` | Output | `main_red` | Main road Red LED |
| `uo_out[1]` | Output | `main_yellow` | Main road Yellow LED |
| `uo_out[2]` | Output | `main_green` | Main road Green LED |
| `uo_out[3]` | Output | `side_red` | Side road Red LED |
| `uo_out[4]` | Output | `side_yellow` | Side road Yellow LED |
| `uo_out[5]` | Output | `side_green` | Side road Green LED |
| `uo_out[6]` | Output | `ped_green` | Pedestrian Walk (Green) LED |
| `uo_out[7]` | Output | `ped_red` | Pedestrian Don't Walk (Red) LED |
| `uio[2:0]` | Bidir (Out) | `state[2:0]` | Current FSM state (debug output) |
| `uio[3]` | Bidir (Out) | `ped_latched` | Latched pedestrian request indicator |
| `uio[7:4]` | Bidir | — | Unused |

## Verification & ASIC Flow

- **Functional Verification:** Verified using a **Cocotb** testbench (`test/`) covering four key scenarios: system reset behavior, pedestrian request latching and walk cycle, emergency override handling, and tick prescaler timing for both RTL and gate-level simulations.
- **Automated Build:** GitHub Actions automatically runs RTL/gate-level tests, documentation checks, and ASIC GDSII hardening via the Tiny Tapeout / LibreLane flow.

## Repository Structure

- `src/project.v` – Top-level Verilog module (`tt_um_traffic_light`) and FSM implementation.
- `info.yaml` – Tiny Tapeout project metadata and pinout configuration.
- `docs/info.md` – Detailed design specification and testing guide.
- `test/` – Cocotb verification testbench and simulation setup.

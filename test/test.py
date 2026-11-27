# SPDX-FileCopyrightText: © 2026 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, Timer

MAIN_GREEN  = 0x8C  # 1000_1100
MAIN_YELLOW = 0x8A  # 1000_1010
ALL_RED     = 0x89  # 1000_1001
SIDE_GREEN  = 0xA1  # 1010_0001
SIDE_YELLOW = 0x91  # 1001_0001
PED_WALK    = 0x49  # 0100_1001
NIGHT_ON    = 0x12  # 0001_0010
NIGHT_OFF   = 0x00  # 0000_0000


async def step(dut, n=1):
    """Advance n clock cycles and settle on FallingEdge (50 ns after posedge)."""
    await ClockCycles(dut.clk, n)
    await FallingEdge(dut.clk)


async def reset_dut(dut, ui_val=0):
    dut.ena.value = 1
    dut.ui_in.value = ui_val
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await step(dut, 5)
    dut.rst_n.value = 1
    await Timer(10, unit="ns")


@cocotb.test()
async def test_normal_cycle(dut):
    """Verify full normal traffic light cycle without pedestrian request."""
    clock = Clock(dut.clk, 100, unit="ns")  # 10 MHz
    cocotb.start_soon(clock.start())

    await reset_dut(dut, ui_val=0)
    assert int(dut.uio_oe.value) == 0x0F

    # S_MAIN_GREEN: 6 ticks
    assert int(dut.uo_out.value) == MAIN_GREEN
    await step(dut, 5)
    assert int(dut.uo_out.value) == MAIN_GREEN

    # S_MAIN_YELLOW: 2 ticks
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_YELLOW
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_YELLOW

    # S_ALL_RED_1: 1 tick
    await step(dut, 1)
    assert int(dut.uo_out.value) == ALL_RED

    # S_SIDE_GREEN: 4 ticks
    await step(dut, 1)
    assert int(dut.uo_out.value) == SIDE_GREEN
    await step(dut, 3)
    assert int(dut.uo_out.value) == SIDE_GREEN

    # S_SIDE_YELLOW: 2 ticks
    await step(dut, 1)
    assert int(dut.uo_out.value) == SIDE_YELLOW
    await step(dut, 1)
    assert int(dut.uo_out.value) == SIDE_YELLOW

    # S_ALL_RED_2: 1 tick -> back to S_MAIN_GREEN
    await step(dut, 1)
    assert int(dut.uo_out.value) == ALL_RED
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_GREEN


@cocotb.test()
async def test_pedestrian_and_extension(dut):
    """Verify pedestrian request latching and main road green extension."""
    clock = Clock(dut.clk, 100, unit="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut, ui_val=0)

    # Pulse ped_req (ui_in[0]) for 1 clock cycle during S_MAIN_GREEN
    dut.ui_in.value = 0b0000_0001
    await step(dut, 1)
    dut.ui_in.value = 0
    assert ((int(dut.uio_out.value) >> 3) & 1) == 1  # ped_latched == 1

    # Advance remaining ticks to S_ALL_RED_2: 5 + 2 + 1 + 4 + 2 = 14 ticks
    await step(dut, 14)
    assert int(dut.uo_out.value) == ALL_RED

    # Next tick enters S_PED_WALK for 4 ticks and clears ped_latched
    await step(dut, 1)
    assert int(dut.uo_out.value) == PED_WALK
    assert ((int(dut.uio_out.value) >> 3) & 1) == 0

    await step(dut, 3)
    assert int(dut.uo_out.value) == PED_WALK

    # Enable ext_main (ui_in[5]) -> next S_MAIN_GREEN lasts 10 ticks
    dut.ui_in.value = 0b0010_0000
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_GREEN

    await step(dut, 9)
    assert int(dut.uo_out.value) == MAIN_GREEN

    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_YELLOW


@cocotb.test()
async def test_emergency_and_night_mode(dut):
    """Verify emergency All-Red override and Night flashing yellow mode."""
    clock = Clock(dut.clk, 100, unit="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut, ui_val=0)

    # Assert emergency (ui_in[1]) -> immediate All-Red
    dut.ui_in.value = 0b0000_0010
    await Timer(20, unit="ns")
    assert int(dut.uo_out.value) == ALL_RED
    await step(dut, 3)
    assert int(dut.uo_out.value) == ALL_RED

    # Release emergency -> stays in S_ALL_RED_2 until next tick, then S_MAIN_GREEN
    dut.ui_in.value = 0
    await Timer(20, unit="ns")
    assert int(dut.uo_out.value) == ALL_RED
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_GREEN

    # Assert night_mode (ui_in[2]) -> toggles between NIGHT_ON and NIGHT_OFF
    dut.ui_in.value = 0b0000_0100
    await Timer(20, unit="ns")
    first = int(dut.uo_out.value)
    assert first in (NIGHT_ON, NIGHT_OFF)

    await step(dut, 1)
    second = int(dut.uo_out.value)
    assert second == (NIGHT_OFF if first == NIGHT_ON else NIGHT_ON)

    # Release night_mode -> returns safely via S_ALL_RED_2 to S_MAIN_GREEN
    dut.ui_in.value = 0
    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_GREEN


@cocotb.test()
async def test_prescaler_mode(dut):
    """Verify speed_sel=01 divides clock by 8 (6 ticks = 48 clock cycles)."""
    clock = Clock(dut.clk, 100, unit="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut, ui_val=0b0000_1000)  # speed_sel = 2'b01
    assert int(dut.uo_out.value) == MAIN_GREEN

    await step(dut, 47)
    assert int(dut.uo_out.value) == MAIN_GREEN

    await step(dut, 1)
    assert int(dut.uo_out.value) == MAIN_YELLOW

# Smart 4-Floor Elevator Control & Monitoring System (VHDL-2008)

**طراحی و شبیه‌سازی سیستم کنترل و پایش هوشمند آسانسور چهار طبقه به زبان VHDL-2008**

- **Student:** Parham Amirpour (`404522169`) — پرهام امیرپور
- **Instructors:** Dr. Hosseini Monazzah & Dr. Kashi (دکتر حسینی منزه و دکتر کاشی)
- **Designer:** Mohammadreza Hasani (محمدرضا حسنی)
- **Standard:** IEEE Std 1076-2008 (`VHDL-2008`)

---

## Architecture Overview

The top-level entity [`elevator_top`](src/elevator_top.vhd) is purely **structural** (`port map` / `generic map`) and connects nine modular sub-units driven by a single synchronous clock (`clk`), synchronous active-high reset (`rst`), and a 1 Hz Clock Enable (`tick_1s`):

| File | Type | Responsibility |
| :--- | :--- | :--- |
| `src/elevator_pkg.vhd` | Package | Direction constants (`DIR_IDLE/UP/DOWN`), floor bounds (`1..4`), `MAX_STOPS = 99` |
| `src/clock_divider.vhd` | Sequential (CE) | Generates 1-cycle `tick_1s` pulse from `CLK_FREQ_HZ`; pauses cleanly on Emergency |
| `src/safety_controller.vhd` | Sequential + Comb | Emergency pass-through & latched Fire Mode (`fire_detect` locked until `fire_clear` with `fire_detect='0'`) |
| `src/request_manager.vhd` | Sequential + Comb | Latches 10 requests (`cab_req`, `hall_up_req`, `hall_dn_req`), selective clear, combinational `req_count` |
| `src/scan_scheduler.vhd` | Combinational | Full SCAN algorithm, mid-travel request updates, UP priority on tie, idle same-floor serve |
| `src/door_controller.vhd` | FSM | 5s open timer, 1s close timer, instant obstacle reopen/restart, Fire Mode hold at F1 |
| `src/motion_controller.vhd` | FSM | Floor register (`1..4`), 2s travel timer, hardware motor safety interlocks, stop pulse |
| `src/stop_counter.vhd` | Sequential | Counts successful stops from `0` with saturation at `99` |
| `src/eta_calculator.vhd` | Combinational | Computes remaining ETA (seconds) across moving, door-open, and Fire Mode states |
| `src/bin_to_bcd.vhd` | Combinational | Double-Dabble 14-bit binary to 4-digit BCD converter (`0000..9999`) |
| `src/seven_seg_decoder.vhd` | Combinational | Independent 4-bit BCD to 7-segment (`a..g`) decoder |
| `src/display_controller.vhd` | Structural + MUX | Pure combinational `with view_sel select` (`00..11`) + 4x `seven_seg_decoder` instances |
| `src/elevator_top.vhd` | Structural Top | Top-level structural integration with configurable generics |

---

## Verification & Simulation (GHDL VHDL-2008)

All 14 mandatory test scenarios (including a continuous clock-edge safety monitor with 3,657 checks and 0 violations, 101-stop saturation check, and sub-clock combinational `view_sel` switching) are verified in [`tb/tb_elevator_top.vhd`](tb/tb_elevator_top.vhd) using `assert ... severity failure`.

### Run Simulation (PowerShell + GHDL)

```powershell
.\scripts\run_sim.ps1
```

This analyzes all files in `src/` and `tb/tb_elevator_top.vhd` with `--std=08`, elaborates `tb_elevator_top`, runs the simulation, and writes `sim/sim.log` and `sim/sim.vcd`.

Full Persian documentation and extracted simulation waveforms are included in [`Project_404522169.pdf`](Project_404522169.pdf).

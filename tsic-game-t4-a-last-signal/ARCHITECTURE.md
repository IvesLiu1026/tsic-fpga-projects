# Architecture

## RTL-first boundary

There is no Browser implementation. SDL is only a clock, keyboard, framebuffer, and
virtual-board shell around Verilated production RTL.

```text
keyboard / virtual buttons
  -> active-low virtual pins (full-spec mode)
  -> synchronizer + shared debounce
  -> frame-safe input mapper
  -> last_signal_state
  -> shared depth projector
  -> streaming renderer
  -> RGB / DE / HSYNC / VSYNC
  -> SDL framebuffer
```

Fast mode keeps the same state, projection, renderer, and future ROM modules while
rendering one representative pixel per logical 2x2 block. Full-spec mode runs exact
800x525 timing and the production input front-end.

The interactive SDL shell snapshots queued events and held-key state once per completed
frame instead of once per simulated RTL clock. Two-frame tap latches preserve quick
keyboard and mouse clicks; a 12-clock reset latch preserves a queued R down/up pair,
and event polling continues while reset is held so release/quit cannot deadlock behind
a suppressed frame. Fast mode presents without swap-based VSync and uses an absolute
16.667 ms software deadline, avoiding the half-refresh cliff while keeping game time at
the hardware 60 Hz rate. Headless and full-spec contract paths do not sleep, and none of
these host-shell choices change production Verilog.

## Streaming 2.5D

The world is six narrow rows, not a framebuffer. Each row stores valid, fixed-point
depth, three obstacle bits, three pickup bits, kind, and switch state. One DSP-backed
projector converts depth to screen Y, lane spread, and discrete scale. Horizontal
blanking scans the rows and selects only the nearest row touching the next scanline.

Collision, reward, and despawn work also scan the six rows sequentially between frame
boundaries. The accumulated result commits on the following `frame_tick`, so visible
game state stays frame-atomic while avoiding a six-way combinational score/collision
tree. The projected-row chorus is consumed by the renderer, keeping the shared square
datapath implemented as one real DSP rather than optimized away.

The renderer uses 320x240 logical coordinates and nearest-neighbor 2x output. It does
not implement polygons, a Z-buffer, arbitrary rotation, alpha blending, or general
runtime scaling.

## Asset gate

Graybox P&R came first and the procedural production RTL now clears the strict 30 MHz
timing target. GPT Image 2 source sheets and deterministic 4bpp candidates exist, but
they remain staged rather than being silently added after that measurement. A future
indexed-art experiment is budgeted as follows:

- up to eight 32x32x4bpp character frames: about 2 BSRAM;
- compact 16x16 object atlas: about 1 BSRAM;

All sprites share one 16-color palette and index 0 is transparent. Track, tunnel,
warning lights, switch pulse, and speed texture remain procedural. Runtime scaling is
limited to power-of-two nearest-neighbor steps.

The staged candidates total 3 BSRAM (2 player + 1 objects). `make asset-check` proves
source hashes, frame order, palette conversion, word counts, and output freshness; it
does not claim that the current bitstream consumes those ROMs.

## Final graybox implementation evidence

The official Gowin build uses top `top`, device `GW1NSR-LV4CQN48PC6/I5`, synthesis
target 30 MHz, place option 2, route option 1, and the checked-in three-button CST/SDC.
The 2026-08-01 strict P&R result is:

| Resource / check | Result |
|---|---:|
| Logic | 2827 / 4608 (62%) |
| CLS | 1706 / 2304 (75%) |
| Register | 860 / 3573 (25%) |
| BSRAM | 0 / 10 |
| DSP | 1 / 16 |
| Pixel Fmax | 35.455 MHz |
| Setup / hold violations | 0 / 0 |
| Minimum TNS | 0.000 ns |
| Recovery / removal slack | 0.881 ns / 1.984 ns |

These figures describe the procedural production bitstream only. Integrating either
staged atlas requires a new RTL-frame, BSRAM, timing, and physical-HDMI verification
cycle; the 3-BSRAM estimate is not presented as measured utilization.

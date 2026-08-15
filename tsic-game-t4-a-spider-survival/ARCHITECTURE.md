# Architecture

## Production data flow

```text
active-low buttons
  -> per-pin synchronizer
  -> shared three-button debounce
  -> spider_survival_state (60 Hz, four object slots)
  -> spider_renderer (three-stage 320x240 scene/text/sprite pipeline)
  -> video_timing_640x480
  -> TMDS encoder / OSER10 / HDMI
```

Each clock domain releases reset through its own synchronizer. Gameplay changes only
on `frame_tick`; rendering is a read-only snapshot for the complete following frame.

## State interface

`spider_survival_state` owns title/play/result, Peter/Spider mode, movement, swing,
score, health/shield, combo, hormone, difficulty, and four independent object slots.
Object buses export `valid`, 3-bit kind, 9-bit logical X, and 8-bit logical Y. Kinds are:

```text
0 web pickup   1 spider emblem   2 car
3 shuriken     4 falling billboard   5 rooftop hazard
```

Only one collision result is committed per class per frame. Hazard has priority over
pickup; the lowest slot wins within a class. Removal is per-slot, not a shift queue.

## Spider motion

The four aim steps and four charge radii index fixed anchor/offset tables. An attached
web increments a 6-bit phase. A folded triangle phase drives signed X displacement and
a coarse arch table drives Y displacement. This produces readable pendulum motion with
adds, compares, and LUT constants rather than multiply/divide/trigonometry.

## Renderer and assets

The renderer consumes 640x480 timing coordinates but evaluates one 320x240 logical
pixel for each 2x2 output block. Skyline, street, rain, windows, E.V. bars, web line,
hit outline, and small text are procedural. Character and object sheets are converted
deterministically to 4bpp indexed `.mem`; index zero is transparent. The placed design
uses four BSRAM blocks for these ROMs.

The renderer has three registered boundaries: scene/layer snapshot, shared text and
sprite-ROM resolution, then final RGB/video-metadata output. A single registered glyph
descriptor feeds one shared 5x7 decoder for title, HUD, control hints, and result text.
Pixel coordinates, background, hit flags, `de`, and sync travel through matching delay
stages, so synchronous ROM latency cannot shift sprites or video timing.

Score, time, combo, and obstacle digits also share one sequential shift/add-3 BCD
datapath. It takes an atomic frame snapshot and finishes all four fields well inside
the next 60 Hz boundary; there are no parallel display dividers in the pixel path.

No framebuffer, arbitrary rotation, alpha blending, polygon rasterizer, or runtime
sprite scaling is used.

## Verification boundary

The fast SDL target evaluates representative logical pixels while using the production
state and renderer. The full video compile/frame dump covers exact video timing. The
official accepted build reports 3,391/4,608 Logic (74%), 1,881/2,304 CLS (82%),
4/10 BSRAM, 0 DSP, and 30.078 MHz pixel Fmax. The Gowin build and strict report parser
remain the only authority for final resources and timing.

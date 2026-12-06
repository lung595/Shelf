# Perf results

Before/after numbers of each perf step, taken as in [baseline.md](baseline.md) with [`scripts/dev/perf-measure.sh`](../../scripts/dev/perf-measure.sh), offscreen. The machine was busy with other work during these runs, so the CPU column is a rough guide; frames per second are the telling figure.

## The idle glow (2.1.0)

The glow behind the preview (`ui/Preview.qml`) breathed for as long as the face was shown, with a `FrameAnimation`. It now breathes twice after each row (14.4 s) and rests. Before: `e119092`, `WARM=5 WINDOW=15`; after: `0cc5b14`, `WARM=18 WINDOW=15` (sampled once the two breaths are over).

| Phase | Before: CPU % / wake-ups/s / frames/s | After: CPU % / wake-ups/s / frames/s |
| --- | --- | --- |
| hidden (daemon, no face) | 0.1 / 20 / 0 | 0.1 / 20 / 0 |
| shown (face idle) | 2.3 / 464 / 62.5 | 0.1 / 32 / 2.0 |
| video (720p30 H.264 playing) | 3.7 / 1083 / 73.4 | 3.5 / 1066 / 31.8 |
| video (720p30 VP9 playing) | 3.3 / 1020 / 72.0 | 2.6 / 857 / 29.8 |
| open (build to first frame) | cold 159 ms, warm median 44 ms | cold 243 ms, warm median 46 ms |

A playing video now draws its own 30 frames/s, no more.

## The foot's motion (2.1.0)

Ticking two rows (the stack's bar grows the foot) and removing them (the undo's hint shrinks it), counted by `tests/qml/wide-motion.test.qml`: before, the body took 33 sizes and the list and the pane 2652 size changes after the first frame (2388 for the removal); now the body takes one size and nothing in the list or the pane changes size after the first frame.

## The surface (2.1.0)

The surface the current row and the pane share was one `Shape` whose SVG outline (`Actions.outline`) was built and traced again on the GUI thread at each change of the pane's edge, the tab or the height. It is now rectangles and two small inner corners (`ui/Fillet.qml`) that the motion only moves, sizes and scales. They are drawn opaque and overlapping in one layer, faded as a whole: each at its own alpha, they showed a lighter or darker hairline where they met off the pixel grid (a real-GPU grab at half-pixel positions: up to half the tint again, or missing, on one pixel row and column). Outline traces counted by `tests/qml/wide-motion.test.qml` over 56 frames (0.9 s):

| Motion | Before | After |
| --- | --- | --- |
| Space opens the wide preview | 42 | 0 |
| Space closes it | 123 | 0 |
| A tab switch | 32 | 0 |

The tab following the pointer (its spring) moved the same outline at each step, and moves the same pieces now.

At rest, offscreen renders at 500 × 480 and 860 × 860, both themes, match the old outline within 6 levels of 255 on a few edge pixels (±1 elsewhere, the fill's rounding).

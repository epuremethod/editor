# Ink lab

`@epure/pen` is an ink surface for the iPad: the pen writes, one finger
selects and drags, two fingers pan and zoom, and a palm is ignored. The lab
replays real handwriting, recorded on the iPad, through several ways to
draw the ink, side by side.

## Why a lab

A line that trembles while you write is very disturbing. A line that is too
smooth loses what you wrote. The right math is found on real handwriting,
not on synthetic noise. So the pad records what the pencil sends, and the
lab replays it.

[**Open the ink lab**](./lab/lab.html) on a page of its own, or use it here:

<iframe class="lab-frame" src="./lab/lab.html" title="ink lab" loading="lazy"></iframe>

## The recordings

The playground's **+** sign starts a recording on a blank page, and the
square stops it. A recording keeps every raw pointer event that Safari
sends: down, move, up and cancel, with the pointer, the position, the
pressure and the time. The cases are kept in `packages/pen/cases/`, in git:
they are the test data of the ink.

## What the lab shows

- **play** replays a case at its real speed, or at 0.1× or 0.25×, so the
  line is seen while it is written. **end** shows the result at once.
- Two panes compare two ways on the same case.
- **points** shows what each way keeps: the raw points, or the curves'
  anchors in pink and their control points in cyan, with a count under the
  pane.

| Way | While the pen writes | When the pen lifts |
| --- | --- | --- |
| exact | the raw points, through their midpoints | the same |
| window | a window of points behind the pen is fitted, then frozen | the tail is fitted |
| lift | exact | one fit of the whole stroke |
| filter | the 1€ filter (Casiez et al. 2012) | the same |

## What we learned

**Safari repeats points.** Safari sends the pencil's points in batches,
and each batch repeats the last three or four points of the batch before
it: half of all the moves were repeats. Drawn as they come, they make the
line step back and forward: a tremor, hooks and blobs. The pad keeps a
move only if it is newer than the last one of its pointer.

**The winner is window, with tolerance 1 and window 12.** Behind the pen,
each window of 12 raw points is fitted with cubic Béziers (Schneider)
within 1 pad unit, then frozen: the start of a stroke never moves. Each
window starts with the end tangent of the window before it, so the stroke
is one long smooth curve. The pencil gives about 240 points a second, so a
window is about 50 ms of writing.

**A drawing is small.** Safari gives positions to half a pixel. One minute
of drawing, kept as raw points with their time, in deltas and brotli,
takes about 8 KB; as curves, about 3 KB. A minute of spoken voice takes
about 180 KB. So a clip can keep the raw points and replay the drawing
exactly.

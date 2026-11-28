<div align="center">

<img src="docs/media/hero-v2.png" alt="The headline Lyrics on your desktop, with the line Every word lights up as it is sung. One colour per singer. On the left, the widget straight on a wallpaper of a beach seen from a cave, with no card behind it: a singer chip reading Ada Vale above the sung line Salt and silver written in the sand, filling word by word in orange, the lines before and after smaller and dimmer, and a column of previous, pause, next and switch-source buttons" width="100%">

**Synced lyrics on your [DMS](https://github.com/duxlabs-dev/dux-shell) desktop.**

The DMS lyrics view as a desktop widget: word-by-word fill, one colour per singer, lines that
shrink as they move away.

[What it looks like](#what-it-looks-like) · [Before and after](#before-and-after) · [About](#about) · [Why it is light](#why-it-is-light) · [Settings](#settings) · [Requirements](#requirements)

</div>

## What it looks like

<img src="docs/media/scroll.gif" alt="Lyrics scroll up: the sung line grows into the middle and fills word by word, the lines before and after shrink and fade with distance" width="100%">

*The sung line fills word by word. Lines further from it get smaller.*

| One colour per singer | Player buttons on hover |
| --- | --- |
| <img src="docs/media/singers.gif" alt="A duet: each singer's lines take their own theme colour and side, and a small chip names the singer when the voice changes" width="100%"> | <img src="docs/media/controls.gif" alt="Previous, pause and next buttons fade in under the sung line, then fade out" width="100%"> |

| Alignment follows the widget's side | Same song, four looks |
| --- | --- |
| <img src="docs/media/align.gif" alt="The widget moves from the left of the screen to the centre then to the right, and the lyrics align left, centre, then right with it" width="100%"> | <img src="docs/media/variants.png" alt="Four views of the same line: the default look, centred with a background, one line only, and flat text with no glow, blur or pyramid" width="100%"> |

*Top row: default, centred with background. Bottom row: one line, flat.*

### Before and after

<img src="docs/media/before-after.png" alt="Left: the upstream widget shows three small lines of plain text with the sung line in orange. Right: this fork shows the same line large and bold, filling word by word, with the lines around it smaller and dimmer" width="100%">

*Left: upstream pureLyrics at its defaults. Right: this fork. Same song, same moment.*

The demo song, its lyrics and its singers are made up for these captures.

## About

A floating desktop widget that shows DMS's own synced lyrics view: word-by-word fill, spring
scrolling, lines that grow into the centre, fill in the DMS theme colour.

Fork of [lildengzi/pureLyrics](https://github.com/lildengzi/pureLyrics). Version 2 drops the
plugin's own fetching and rendering. `lyrics/` holds a copy of DMS 2.1.2's `LyricsOverlay`,
`LyricsLine` and `LyricsModel.js` (MIT, see `lyrics/LICENSE-DMS`), changed for the options below.
The sung fill takes the DMS theme colour (`Theme.primary`) instead of the cover-art accent.

## Why it is light

- Lyrics come from DMS's shared `LyricsService`. The dash and this widget use one controller,
  so a song is fetched once.
- The controller wakes on word and line cues, not on a fixed poll.
- With **Smooth sweep** off (default), the fill only redraws on cues, estimated words included.
  Turn it on for the gliding fill of the dash; it redraws every frame while a line is sung.
- **Low power** (on by default) turns off floating words, depth blur, text shadow and glow, and
  steps a smooth sweep at 30 fps. Turn it off to use those effects.
- DMS only corrects lyrics that drift more than 1 s from the player. The widget checks the
  player's position every 2 s while playing and corrects a drift past 0.2 s seen twice in a row.
- The widget hides when no player is playing, and then drops its lyrics subscription.
- While playback is paused the widget stays on screen as a still frame: clocks, glow and drift
  checks stop, so it does not redraw. With Feishin paused, the whole DMS shell measured 1.4 % CPU.

## Settings

DMS Settings → Desktop Widgets → Pure Lyrics. Search with Ctrl+F (Esc clears). Options that do
nothing in the current setup stay hidden: player options while the buttons are off, the other
lines' options in one-line mode. **Reset to defaults** sits at the bottom (click twice).

<img src="docs/media/settings.png" alt="The plugin's settings page twice: the Text tab with the Font, Layout and Other lines groups, and the Player tab with the Buttons and Seek groups" width="100%">

- **Text**
  - *Font*: font (any installed family, or the DMS font), sung line size, sung line weight
  - *Layout*: alignment (auto, left, centre, right, or follow the widget's side of the screen),
    duet sides (first singer left, second right, when not on Auto), one line
  - *Other lines*: size, weight, shrink with distance (pyramid), fade with distance, spacing
- **Player**
  - *Buttons*: previous / play-pause (1.5× along the row or column) / next, plus a smaller,
    darker switch-source button when several players are open (it hands the lyrics to the next
    player; hidden while a pinned player plays), shown on hover or always, position (a row under
    the sung line: centre, left, right or the lyrics' side; or a column beside it, left or right,
    with the play button level with the sung line), cover side (the column's cover overhangs toward
    the lyrics, by default, or the edge), keep room on hover (a hover column keeps the lyrics clear
    of it too), column gap (for a column with room: the lines beside it step aside), opacity (below
    100% they blur what is behind them when DMS blur is on)
  - *Seek*: click a line to seek
- **Style**
  - *Motion*: low power (on by default, hides the effect settings), floating words, smooth sweep
    (redraws every frame while a line is sung)
  - *Depth*: depth blur on the lines around the sung one, text shadow (on by default), glow
    (animates every frame)
  - *Card*: background and border opacity
- **Info**
  - *Labels*: singer name chip (when the singer changes, while they sing, on hover, off; the artist
    and featured artists when the lyrics have one singer; with several singers, unnamed voices take
    the credited artists in order, skipping names the lyrics already give; group voices stay
    unnamed), cover and title until the first line (on the lyrics' side when aligned left or
    right), lyrics source credit under the lyrics

Lyrics synced per line only (no word timings from the provider) get word timings estimated from
word length, so they still fill word by word.

With several singers (lyrics that name voices, e.g. TTML), each singer takes a theme colour:
primary, tertiary, then secondary; group parts take secondary.

Instrumental breaks show DMS's wavy ring filling up until the next line.

After updating the plugin, restart DMS (`dms restart`): Quickshell keeps the old `lyrics/` types
cached across a plugin reload.

Lyrics providers, sync and the followed player come from DMS Settings → Media.

The widget follows the player that started playing last; Firefox's YouTube hover previews are
ignored, and a pinned player wins while it plays. Following or switching moves DMS's own
active player too (bar and dash).

## Requirements

- DMS >= 2.1.2 with the lyrics backend (`dms` server capability `lyrics`)

## Plugin id

The id is `pureLyricsPlus`, not `pureLyrics`. DMS's registry already lists `pureLyrics` (the
upstream plugin), so with that id DMS showed the registry's metadata and checked this fork's
git remote for updates.

## License

MIT, see `LICENSE`. The files copied from DMS in `lyrics/` keep their own MIT notice
(`lyrics/LICENSE-DMS`).

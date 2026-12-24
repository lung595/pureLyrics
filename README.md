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

<img src="docs/media/before-after.png" alt="Left: the lildengzi/pureLyrics widget shows three small lines of plain text with the sung line in orange. Right: Pure Lyrics+ shows the same line large and bold, filling word by word, with the lines around it smaller and dimmer" width="100%">

*Left: lildengzi/pureLyrics at its defaults. Right: Pure Lyrics+. Same song, same moment.*

The demo song, its lyrics and its singers are made up for these captures.

## About

A floating desktop widget that shows DMS's own synced lyrics view: word-by-word fill, spring
scrolling, lines that grow into the centre, fill in the DMS theme colour.

Inspired by [lildengzi/pureLyrics](https://github.com/lildengzi/pureLyrics). It has no fetching
or rendering of its own. `lyrics/` holds a copy of DMS 2.1.2's `LyricsOverlay`,
`LyricsLine` and `LyricsModel.js` (MIT, see `lyrics/LICENSE-DMS`), changed for the options below.
The sung fill takes the DMS theme colour (`Theme.primary`) instead of the cover-art accent.

## Why it is light

- Lyrics come from DMS's shared `LyricsService`. The dash and this widget use one controller,
  so a song is fetched once.
- The controller wakes on word and line cues, not on a fixed poll.
- With **Smooth sweep** off (default), the fill only redraws on cues, estimated words included.
  Turn it on for the gliding fill of the dash; it redraws 30 times a second while a line is sung,
  whatever the screen's rate. Moving to the next line stays at the full rate for about a second.
- On niri, lyrics behind a window stop: no redraw, no clock, no subscription. A tiled window narrower
  than the screen may not count, since niri does not report where it stands.
- **Low power** (on by default) turns off floating words, depth blur, text shadow and glow.
  Turn it off to use those effects.
- The widget hides when no player is playing, and then drops its lyrics subscription.
- Romanization runs one short Python process per song (about 0.05 s), only for lyrics in a script
  the DMS language does not read, and keeps its answer for as long as the song is shown.
- While playback is paused the widget stays on screen as a still frame: clocks and glow stop, so it does not redraw. With Feishin paused, the whole DMS shell measured 1.4 % CPU.

## Settings

DMS Settings → Desktop Widgets → Pure Lyrics. Search with Ctrl+F (Esc clears). Options that do
nothing in the current setup stay hidden: player options while the buttons are off, the other
lines' options in one-line mode. **Reset to defaults** sits at the bottom (click twice).

<img src="docs/media/settings.png" alt="The plugin's settings page twice: the Text tab with the Font, Layout and Other lines groups, and the Player tab with the Buttons and Seek groups" width="100%">

- **Text**
  - *Font*: font (any installed family, or the DMS font), sung line size, sung line weight
  - *Layout*: alignment (auto, left, centre, right, or follow the widget's side of the screen),
    duet sides (first singer left, second right, when not on Auto), one line
  - *Romanization*: romaji in place of the line (default), below it, or off; see
    [Romanization](#romanization)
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
  - *Source*: follow the newest player (off by default; also moves DMS's active player)
  - *Seek*: click a line to seek
- **Style**
  - *Motion*: low power (on by default, hides the effect settings), floating words, smooth sweep
    (redraws 30 times a second while a line is sung)
  - *Depth*: depth blur on the lines around the sung one, text shadow (on by default), glow
    (breathes with the smooth sweep, steady without it)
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

The widget shows DMS's active player. With *Follow the newest player* on (off by default), the
player that started last takes the lyrics; Firefox's YouTube hover previews are ignored, and a
pinned player wins while it plays. Following or switching moves DMS's own active player too
(bar and dash).

## Romanization

Lyrics in a script your DMS language (Settings → Locale, or the system locale) does not read show
in Latin letters: how they sound, not a translation. Japanese is read as modified Hepburn romaji
(kanji read by the [Sudachi](https://github.com/WorksApplications/sudachi.rs) morphological
analyser, particles as *wa*, *e*, *wo*), Chinese as pinyin with tone marks
([pypinyin](https://github.com/mozillazg/python-pinyin)), Korean as Revised Romanization (built
in). Japanese is left as it is for a Japanese DMS, Chinese characters for Chinese, Hangul for
Korean. Synced lyrics keep their word timings; *Below the line* sings the romaji with the line,
at the size of background vocals.

Japanese and Chinese need two Python packages, in a venv the plugin looks for first:

```sh
python3 -m venv ~/.local/share/pureLyricsPlus/venv
~/.local/share/pureLyricsPlus/venv/bin/pip install sudachipy sudachidict_core pypinyin
```

Without them those lines stay as they are, and the DMS log names the missing packages. Korean
needs nothing. Delete `~/.local/share/pureLyricsPlus` to remove them.

## Requirements

- DMS >= 2.1.2 with the lyrics backend (`dms` server capability `lyrics`)
- For romanization of Japanese and Chinese: Python 3 with `sudachipy`, `sudachidict_core` and
  `pypinyin` (see [Romanization](#romanization))

## Plugin id

The id is `pureLyricsPlus`, not `pureLyrics`. DMS's registry already lists `pureLyrics`
(lildengzi's plugin), so with that id DMS showed the registry's metadata for it.

## License

MIT, see `LICENSE`. The files copied from DMS in `lyrics/` keep their own MIT notice
(`lyrics/LICENSE-DMS`).

# Porting Next Player Live onto newer upstream Next Player

**Audience:** AI agents and humans rebasing Live features onto a newer
[`anilbeesetti/nextplayer`](https://github.com/anilbeesetti/nextplayer) release.

**Helper:** [`scripts/port-from-upstream.sh`](../scripts/port-from-upstream.sh)

Related deep-dives (keep in sync when behavior changes):

- [`docs/live-subtitles.md`](live-subtitles.md)
- [`docs/play-while-downloading.md`](play-while-downloading.md)

---

## Purpose

**Next Player Live** is a fork of Next Player with:

1. **Live subtitles panel** — landscape side panel listing cues for the selected text track
2. **Play while downloading** — play local files that are still being written
3. **Seek on incomplete MKVs** — EBML cluster index so scrubbing works before cues exist at EOF
4. **Rebrand** — distinct app identity so it can sit beside stock Next Player

Side-by-side install is intentional: Live uses a different `applicationId` so it does **not**
overwrite the original Next Player package.

Baseline: Live **v1.3.0** is based on upstream **v0.22.0** (Media3 `1.12.0-rc01`, nextlib
`1.12.0-rc01-0.20.0`). Live **v1.2.1** (and **v1.2.0**) is based on upstream **v0.21.0**. Live **v1.1.0** through **v1.1.4**
were based on upstream **v0.19.0**. Live **v1.0.9** was based on upstream
**v0.18.0**. Earlier Live releases through **v1.0.8** were based around the upstream **~v0.17.5**
lineage (the tree just before upstream’s 0.18.0 version bump). Origin tag
`v1.0.0` is the first Live release; **v1.0.1** adds finished-download settled-complete handoff;
**v1.0.2** adds the same for **Open with / share-sheet `content://` URIs**;
**v1.0.3** ships live-subtitles false-unsupported + VTT panel fix + overlay-with-panel + vertical position;
**v1.0.4** adds panel persistence across pause/lock/recreate and no auto-follow while paused;
**v1.0.5** adds expanding-window progressive cue fill + hardened final-only cue cache;
**v1.0.6** adds SYSTEM+high-contrast defaults, all-files sidecar discovery with rescan/auto-select
and decoded labels;
**v1.0.7** snaps the live panel to the new playhead’s cue zone on media change;
**v1.0.8** made Previous switch to the previous playlist item instead of restarting the current video
(reverted to stock Previous in **v1.2.1**, with a resume-position catch);
**v1.0.9** re-applies those Live features onto upstream **v0.18.0** (decoder choices survive adding
local subtitles, nextlib `1.11.1-0.16.0`, Media3 `1.11.1`);
**v1.1.0** re-applies them onto upstream **v0.19.0** (Koin instead of Hilt, chapters, external/local
audio, NEW badges, watch-history settings, tunneled playback, PiP/SMB fixes);
**v1.1.1** cycles the landscape panel off → right → left → off, closes it from the rotate
button, and keeps on-video subtitles independent of the panel (prefer `v1.1.1` once tagged, else latest Live tag / `origin/main`);
**v1.1.2** remembers pinch zoom globally, the same way brightness is remembered;
**v1.1.3** kept the 50ms cue-tracking path; **v1.1.4** stops that path from reallocating regexes
and normalized cue text on every tick;
**v1.2.0** re-applies the Live features onto upstream **v0.21.0** (FFmpeg/libass subtitles for
settled files, drag-to-reposition via `subtitleOffsetY`, settings import/export, URI read-grant
handoff, narrow-player chapters).
**v1.2.1** drops the Live-only subtitle vertical-position slider (`subtitleVerticalPosition`)
so positioning is stock drag-to-reposition (`subtitleOffsetY`) plus stock **Reset subtitle
position**. Live’s preferred default is `subtitleOffsetY = -0.12` (`DEFAULT_SUBTITLE_OFFSET_Y`).
Media3 `SubtitleView.DEFAULT_BOTTOM_PADDING_FRACTION` is **0.08** in `media3-ui:1.11.1` and
still **0.08** in `media3-ui:1.12.0-rc01`. Stock does not change it, so `-0.12` places cues
about **20% from the bottom** (0.08 + 0.12).
**Reset subtitle position** stays stock (`subtitleOffsetY = 0`, about 8% from the bottom).
**v1.3.0** re-applies the same Live features onto upstream **v0.22.0**. No Live feature was
removed in favor of stock: HW+, the HDR badge and SDR switch, Info-panel playback statistics,
search multi-select, remove-from-history, the adaptive More menu, automatic decoder fallback,
Dolby Vision Profile 7 HEVC fallback, Embedded styles as the single advanced-subtitle setting,
picture-in-picture while paused, and the v0.22 file/thumbnail/M3U/SMB fixes are stock behavior.
The live-subtitles button is one more top action in that More menu (it overflows after
playlist, audio, and subtitle). Growing files skip HW+ and FFmpeg subtitle extraction.
Prefer tag `v1.3.0` as the Live source once it exists, else `v1.2.1` / latest Live tag /
`origin/main`.

---

## Remotes

| Remote   | URL                                                        |
|----------|------------------------------------------------------------|
| upstream | `https://github.com/anilbeesetti/nextplayer.git`           |
| origin   | `https://github.com/SahilKashid/nextplayer-live.git`       |

```bash
git remote add upstream https://github.com/anilbeesetti/nextplayer.git   # if missing
git remote add origin https://github.com/SahilKashid/nextplayer-live.git # if missing
git fetch upstream --tags
git fetch origin --tags
```

---

## Recommended workflow

1. `git fetch upstream --tags` (and `git fetch origin --tags`).
2. Checkout a **new** branch from the target upstream ref:
   - Prefer a release tag: `upstream/vX.Y.Z`
   - Or tip: `upstream/main`
3. Re-apply **branding** (see [Branding](#branding-must-keep)).
4. Bring Live-only source trees from origin tag `v1.3.0` (or `v1.2.1` / latest Live tag / `main`), then
   **re-wire touchpoints** in shared upstream files.
5. Prefer history when clean:
   - Cherry-pick / merge Live feature commits if they apply cleanly.
   - Else: `git checkout <live-ref> -- <paths>` for Live-only files + **manual merge** of
     touchpoint files (do not blind-overwrite upstream player UI / service files).
6. Run unit tests for growing/media + player seek/subtitle suites (see [Tests](#tests-to-port)).
7. Build: `assembleRelease-with-debug-signing` (or debug). Bump Live `versionName` /
   `versionCode` **independently** of upstream.
8. Push to origin, create GitHub Release `v1.x` with the universal APK.
9. Shortcut for steps 1–5 scaffolding: `./scripts/port-from-upstream.sh <upstream-ref> [live-ref]`

Do **not** force-push `main` unless explicitly requested. Prefer a branch like
`live/port-v0-21-0`, validate, then PR or fast-forward merge.

---

## Branding (must keep)

| Location | Rule |
|----------|------|
| `app/build.gradle.kts` | `applicationId = "dev.sahilkashid.nextplayer"` |
| `app/build.gradle.kts` | `namespace` **may** stay `dev.anilbeesetti.nextplayer` |
| `core/ui/.../strings.xml` | `app_name` = `Next Player Live` |
| Same strings / manifests | Permission / player activity labels that say **Next Player Live** |
| Version line | Live’s own: `v1.0.0` / `100`, … `v1.2.0` / `120`, `v1.2.1` / `121`, `v1.3.0` / `130`, … — **not** upstream’s |

If upstream bumped versions in `app/build.gradle.kts`, keep Live’s numbers (or continue the Live
sequence). Never publish Live under upstream’s `applicationId`.

---

## Feature A — Live subtitles panel

### Files to carry (copy from Live tree)

```
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/LiveSubtitlesPanel.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/LiveSubtitlesSplit.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesState.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitleCueMatcher.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesPanelPlacement.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesFollowController.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/LiveSubtitleCueCache.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/SubtitleCueLoader.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/SubtitleCueParser.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/EmbeddedSubtitleCueExtractor.kt
core/ui/src/main/res/drawable/ic_live_subtitles.xml
```

**Strings** (in `core/ui/src/main/res/values/strings.xml` and locales as needed):

- `live_subtitles`
- `show_live_subtitles` / `hide_live_subtitles`
- `live_subtitles_on_right` / `live_subtitles_on_left`
- `jump_to_current_cue`
- `live_subtitles_empty`
- `live_subtitles_unsupported`

Also keep `docs/live-subtitles.md` when present.

### Wire into (manual merge)

| File | What to restore |
|------|-----------------|
| `feature/player/.../MediaPlayerScreen.kt` | In `MediaPlayerContent`: `rememberLiveSubtitlesState` (`initialPanelOnLeft`, `onPanelPlacementChanged`); `LiveSubtitlesSplit` around the stock player slot (panel fraction **0.35**, video the rest, physical left or right). Keep stock 0.21 subtitle drag (`rememberCuesState`, `rememberSubtitlePositionState`, haptic), `api` video visibility / aspect ratio, and `suppressErrorMessage`. `showOverlaySubtitles = shouldShowOnVideoSubtitles()`; `cyclePanel()` on the button; `closePanel()` in `onBeforeRotate`. `useRememberedZoom` + restore pinch zoom on `ON_START` |
| `feature/player/.../PlayerContentFrame.kt` | Keep stock zoom `graphicsLayer`, shutter, and subtitle scrim. Add `showOverlaySubtitles` and skip `SubtitleView` when it is false. Pass `cuesState` and `subtitlePositionState` through |
| `feature/player/.../ui/SubtitleView.kt` | Keep stock 0.21 cue delivery (`setCues(displayedCues)`), drag highlight, and bitmap placement. Do not reintroduce `SubtitleVerticalPosition` or `SubtitleConfiguration.verticalPosition` |
| `feature/player/.../ui/controls/ControlsBottomView.kt` | `onBeforeRotate` on **both** `RotateButton` sites (regular and compact / narrow player) |
| `feature/player/.../ui/controls/ControlsTopView.kt` | Live subtitles is `PlayerTopAction.LIVE_SUBTITLES` (overlay null). `playerTopActions(showLiveSubtitlesToggle)` drops it in portrait and on TV, then the inline row takes the first `inlineActionCount` and the adaptive More sheet takes the rest. Order stays playlist, audio, subtitle, then live subtitles, so the Live button overflows first. Mirror `ic_live_subtitles` when on the left. Content description follows the cycle state |
| `feature/player/.../buttons/RotateButton.kt` | `onBeforeRotate()` then `rotationState.rotate()`. Only this button closes the panel; `PlayerOrientationEffect` must not |
| `feature/player/.../ui/SubtitleSelectorView.kt` | Track row: set `showOnVideoSubtitles` true and `switchTrack(index)`. **Off**: set the flag false and do **not** `switchTrack(-1)` |
| `feature/player/.../PlayerViewModel.kt` | `SetLiveSubtitlesPanelOpen(open, onLeft)` persists both flags. `SetShowOnVideoSubtitles` persists `showOnVideoSubtitles`. `VideoZoomEvent.ZoomChanged` still writes per-video `videoScale`; when `rememberPlayerZoom` is on it also writes the global pinch scale and pan fractions |
| `core/model/.../PlayerPreferences.kt` | `liveSubtitlesPanelOpen`, `liveSubtitlesPanelOnLeft`, `showOnVideoSubtitles`. Keep `showOverlaySubtitlesWithLivePanel` so old JSON decodes; do not wire it back to the overlay. `rememberPlayerZoom` / `playerZoom` / `playerZoomPanX` / `playerZoomPanY` (default remember **on**, zoom **1**, pan **0**). Leave stock `playerVideoZoom` (resize mode) always saved. Keep stock `subtitleOffsetY` (drag-to-reposition) with Live default **`-0.12`** (`DEFAULT_SUBTITLE_OFFSET_Y` = 0.08 − 0.20). Media3's default bottom padding is 0.08 (`MEDIA3_SUBTITLE_BOTTOM_PADDING_FRACTION`, `media3-ui:1.11.1`); stock does not change it, so the effective position is about 20% from the bottom. Do not bring back `subtitleVerticalPosition` as a live field; `PlayerPreferences.decodeStored` converts that leftover key with `offsetFromLegacySubtitleVerticalPosition` when the saved offset is still 0, then the next write drops it |
| `feature/settings/.../subtitle/SubtitlePreferencesScreen.kt` | Settings switch reads/writes `showOnVideoSubtitles`. **Reset subtitle position** stays stock: writes `subtitleOffsetY = 0` (about 8% from the bottom) and is enabled when the offset is not 0. Do not restore the Live vertical-position slider |

### Hard-won behavior (do not “simplify” away)

- **Threading:** `MediaController` / player APIs **only on Main**; demux and file I/O on
  `Dispatchers.IO`.
- **Highlight:** primary from `EVENT_CUES` / `currentCues`; ~**50ms** fallback tick while panel
  open; **early-lead (~380ms adaptive)** for both scroll **and** highlight via `scrollTargetKey`;
  sticky-forward lead; **stable cue identity keys**; **snap colors** (no flicker animations on
  rapid cue changes).
- **Load path:** expanding-window progressive embedded demux (seed near playhead, grow earlier/later) + hardened final-only disk/memory cue cache (stable keys, no flaky mtime) (v1.0.5).
- **UX:** no top “Live subtitles” header; **center** the active cue; image subs (PGS / VobSub /
  DVB) unsupported → empty unsupported state. Empty **text** tracks must **not** show the
  image-based unsupported string (v1.0.3).
- **Empty cache:** never cache empty cue lists; ASS/SSA may need a raw-sample retry demux (v1.0.3).
- **WebVTT panel:** resolve sideloaded `.vtt` via MEDIA3_CUES / codecs → external file (v1.0.3).
- **Overlay + panel (v1.0.3, changed in v1.1.1):** on-video text and the panel are independent. `showOnVideoSubtitles` default **on**. Picker Off hides only `SubtitleView` and keeps the text track selected so the panel still loads cues. Do not restore `switchTrack(-1)` on Off, and do not hide the overlay just because the panel is open (`showOverlaySubtitlesWithLivePanel` is legacy JSON only).
- **Vertical position (removed v1.2.1):** the Live overlay slider + bottom-anchored VTT lift shipped in v1.0.3. Do not restore it. Stock drag-to-reposition (`subtitleOffsetY`) is the only position control. Live’s preferred default is `-0.12` (about 20% from the bottom after Media3's 0.08 padding).
- **Panel persist:** `liveSubtitlesPanelOpen` across pause / lock / recreate; portrait hides only via predicate (v1.0.4).
- **Panel cycle (v1.1.1):** button cycles off → right → left → off (`LiveSubtitlesPanelPlacement`). A closed panel’s next open is always the right. `liveSubtitlesPanelOnLeft` restores only while the panel is still open.
- **Rotate closes the panel (v1.1.1):** `RotateButton` `onBeforeRotate` calls `closePanel()` before changing orientation. Automatic / video-size orientation does not.
- **Shared dock layout (v1.1.1):** `LiveSubtitlesSplit` places the 35% panel on the physical left or right and measures the video to the remainder so the two panes do not overlap. Window insets are unchanged.
- **Pause auto-follow:** cue scroll auto-follow resumes only while playing; jump-to-current always works (v1.0.4).
- **Expanding-window fill:** seed near playhead then grow earlier/later bands with frequent partials (v1.0.5).
- **Hardened cue cache:** final-only put, stable keys (no flaky mtime), larger LRU, fsync+rename, corrupt delete (v1.0.5).
- **Defaults:** theme SYSTEM + high-contrast dark; remember brightness; double-tap play/pause; long-press 2x; preferred subtitle language English (v1.0.6). Subtitle position default is stock `subtitleOffsetY = -0.12` (about 20% from the bottom = Media3 0.08 padding + 0.12 lift; v1.2.1). Full **Reset settings** returns to this Live default. **Reset subtitle position** stays stock (`subtitleOffsetY = 0`, about 8% from the bottom).
- **Remember zoom (v1.1.2):** `rememberPlayerZoom` defaults **on**, next to remember brightness. Saved value is global (`playerZoom` default **1**, `playerZoomPanX` / `playerZoomPanY` default **0**), restored on `ON_START`, and written when the pinch changes. Resize mode stays stock `playerVideoZoom` and is always saved. Per-video `videoScale` stays for when the toggle is off. Pan is a fraction of the player-slot range, applied on `PlayerSurface` inside the live-subtitles player slot, not on the split layout. On **v0.21.0** the surface zoom still lives in `PlayerContentFrame`’s `graphicsLayer`; `useRememberedZoom` must skip the metadata listener so a content-scale change does not fight the global pinch. Touchpoints: `PlayerPreferences`, `MediaPlayerScreen`, `PlayerViewModel`, `VideoZoomAndContentScaleState`, `PlayerGestures`, `PlayerPreferencesScreen` / `PlayerPreferencesViewModel`, `strings.xml` (`remember_zoom_level`).
- **Stock subtitle drag (v0.21.0, Live v1.2.1):** keep `subtitleOffsetY`, `SubtitlePositionState`, and drag gestures as stock. Units are a fraction of the player height, negative = up, from the default cue spot, so the same value works on every screen size and orientation. The default cue spot already includes Media3 `SubtitleView.DEFAULT_BOTTOM_PADDING_FRACTION` (**0.08f** in `media3-ui:1.11.1`; stock does not call `setBottomPaddingFraction`). Live's default is therefore `DEFAULT_SUBTITLE_OFFSET_Y = -0.12` (0.08 − 0.20), about 20% from the bottom — not `-0.2`, which would land at about 28%. **Reset subtitle position** stays stock (`subtitleOffsetY = 0`, about 8% from the bottom). Do not reintroduce `subtitleVerticalPosition`, `SubtitleVerticalPosition.kt`, or a vertical-position slider. On upgrade from 1.2.0, `decodeStored` reads the leftover slider key (a bottom-padding fraction `s`): if `subtitleOffsetY` is still 0 (never dragged), it becomes `offsetFromLegacySubtitleVerticalPosition(s)` = `-(s − 0.08)` when `s > 0.08`, or stock 0 when `s` is 0 (Bottom) or otherwise ≤ 0.08. The old slider default 0.2 therefore becomes `-0.12`. A non-zero saved drag is kept. The leftover key is dropped on the next write.
- **Sidecar discovery:** all-files access + path probe for `.vtt/.srt/.ass/.ssa/.ttml`; rescan every open; auto-select when tracks exist (prefer eng); never leave Disable; decode `%20` in labels (v1.0.6).
- **Media-change snap:** on next/prev, drop previous-video list offset (`listResetKey`) and re-anchor to playhead nearest-cue immediately, even with empty currentCues (v1.0.7).
- **Cue-matching allocation (OOM fix, v1.1.4):** highlight matching must go through `LiveSubtitleCueMatcher` — regexes compiled once, normalized timeline cached once per cue-list instance in `LiveSubtitlesState`. Never re-normalize / re-compile regexes for every cue on the ~50 ms tick; that allocation storm OOM'd the main thread in 1.1.3 (retraced: `normalizeCueText:605 -> matchCuesToIndex`). The 50 ms tick / `EVENT_CUES` fast tracking (rapid cues <1 s apart, from `e44d2557` + rapid-burst fixes) is unchanged — only regex compilation and normalization caching changed. Unit tests: `LiveSubtitleCueMatcherTest` (incl. rapid-cue order), `LiveSubtitlesTrackChangeTest`.

See `docs/live-subtitles.md`.

---

## Player controls — Previous (stock as of v1.2.1)

- Revert the v1.0.8 “always previous item” behavior. Previous is stock `seekToPrevious()` again: the in-app button uses `rememberPreviousButtonState` / `state.onClick()`, `Key.MediaPrevious` and PiP Previous call `player.seekToPrevious()`, and `ExoPlayer.Builder` does **not** set `setMaxSeekToPreviousPositionMs(Long.MAX_VALUE)` (stock default is Media3’s 3000 ms). The first press after ~3s restarts the current video; a second press inside that window goes to the previous item. D-pad down-to-previous-item (`seekToPreviousMediaItem()` when controls are hidden) stays stock.
- Catch: if that second press leaves the current video, persist the **pre-restart** position, not ~0, so Next later resumes where the user was. `PreviousRestartResumeStore` records the position in `MediaSession.Callback.onPlayerCommandRequest` for `COMMAND_SEEK_TO_PREVIOUS` (covers the in-app button, media keys, PiP, and notification/session, all of which go through `seekToPrevious()`). The SEEK leave path in `onPositionDiscontinuity` uses `consumeLeavePosition`. A normal in-item seek (`COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM` and the other in-item seek commands) clears the memory so scrubs are saved as-is.
- Carry `feature/player/.../service/PreviousRestartResumeStore.kt` and `PreviousRestartResumeStoreTest.kt`.

---

## Feature B — Play while downloading

### Files to carry

```
core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingFileDataSource.kt
core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingContentDataSource.kt
core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/IncompleteLocalMedia.kt
core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/SparseAwareFileLength.kt
core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/ReadableTipTracker.kt
```

### Modify / wire (manual merge)

| File | What to restore |
|------|-----------------|
| `.../datasource/NextDataSourceFactory.kt` | Keep Koin `@Single`. Route local `file` / resolvable `content` → Growing* **only** while `shouldPlayAsGrowing`; **settled-complete → DefaultDataSource**; keep network / http paths |
| `feature/player/.../service/GrowingAwareExtractorsFactory.kt` | Live-only — copy whole file |
| `feature/player/.../service/GrowingFileLoadErrorHandlingPolicy.kt` | Live-only — copy whole file |
| `feature/player/.../service/ApiMediaSourceFactory.kt` | **v0.22 touchpoint.** Keep per-item API headers, Embedded styles (`applyEmbeddedStyles`), and HW+ (`FfmpegMediaSourceFactory` when `usesFfmpegExtractor`). When `GrowingAwareExtractorsFactory.isLikelyGrowing` is true, skip HW+ and `withFfmpegSubtitles` and use `GrowingAwareExtractorsFactory` instead. Settled files keep the stock HW+ / `FfmpegSubtitleExtractorsFactory` path. `setLoadErrorHandlingPolicy(GrowingFileLoadErrorHandlingPolicy)` on the `DefaultMediaSourceFactory` returned to `createMediaSource` (the HW+ factory builds the `MediaSource` itself) |
| `feature/player/.../service/PlayerService.kt` | Pass `ApiMediaSourceFactory` into `ExternalAudioMediaSourceFactory` (do not replace it with a bare `DefaultMediaSourceFactory`). Do **not** set `setMaxSeekToPreviousPositionMs(Long.MAX_VALUE)`. Keep `PreviousRestartResumeStore` (command-request record + SEEK leave consume). Keep external-audio pending selection, `ADD_AUDIO_TRACK`, tunneled playback, decoder restore, and URI grant retention. Subtitle remember goes through `applySubtitleSelection` (do not persist Disable `-1`). Sidecar path is a real file path, never `content://` |

**Media3 1.12 note:** extractors still go through the **`DefaultMediaSourceFactory` constructor**,
not `setExtractorsFactory`. On **v0.22.0** that call lives inside `ApiMediaSourceFactory.createMediaSource`.
HW+ (`usesFfmpegExtractor`) uses `FfmpegMediaSourceFactory` instead. Growing files must not take
that path. `MediaSession.Callback.onPlayerCommandRequest` is deprecated in Media3 1.12 and is still
invoked; `PreviousRestartResumeStore` stays on that callback. Stock decoder fallback
(`DecoderRecoveryManager`) is unchanged. `updatedMediaItemsWithMetadata` still copies
`videoDecoderMode` / `ffmpegExtraction`, and it keeps the v0.22 dedupe of subtitle configurations
so a zoom change with a saved subtitle does not reload HW+ playback.

Also keep `docs/play-while-downloading.md` when present.

### Hard-won pitfalls

- Incomplete detection is **content-based only** (partial suffix / `SEEK_HOLE` / zero-tail
  last-non-zero / short growth poll). **NEVER** special-case folder names like `1DM` / `Download`.
- Preallocated downloads: `File.length()` **lies**. You need `SEEK_HOLE` +
  `zeroPaddedReadableEnd` or Matroska reads zeros → `No valid varint length mask`.
- Incomplete MKV: set `FLAG_DISABLE_SEEK_FOR_CUES` or Media3 seeks EOF cues and fails
  ([ExoPlayer#8935](https://github.com/google/ExoPlayer/issues/8935)).
- Do **not** declare EOF on short write pauses (~**30s** stable tip before treating as complete
  for retry/EOF policy — follow Live code).
- Far seeks past tip must **fail fast**.
- **Settled-complete handoff (must port):** `IncompleteLocalMedia.shouldPlayAsGrowing`,
  `SparseAwareFileLength` (ignore stale far `SEEK_HOLE` once tail has real bytes),
  `NextDataSourceFactory` (DefaultDataSource when settled-complete), Growing* open/EOF behavior,
  and `GrowingAwareExtractorsFactory` (wrap / disable cue-seek **only** while incomplete).
  Always routing finished files through Growing* (`LENGTH_UNSET`) + leftover `SEEK_HOLE` ⇒
  **blank loading screen forever**. Fixed at `11c919b2` (**v1.0.1**) for path-resolvable URIs;
  Open-with / share-sheet `content://` finished files fixed at `0e968022` (**v1.0.2**) via AFD inspection.
  Do **not** reintroduce always-Growing for finished files or path heuristics.

See `docs/play-while-downloading.md`.

---

## Feature C — Seek on incomplete MKVs

### Files to carry

```
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/EbmlProbe.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/MatroskaClusterIndexer.kt
feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/IncompleteMatroskaSeekExtractor.kt
```

`GrowingAwareExtractorsFactory` wraps Matroska with `IncompleteMatroskaSeekExtractor` when the
local file is incomplete.

### Hard-won pitfalls

- **`ApproximateByteSeekMap` + byte-scan for `1F43B675` failed** (Invalid integer size / varint).
  **DO NOT reintroduce** that approach or `MatroskaClusterFinder`.
- Use **EBML-validated Cluster + Timecode → `IndexSeekMap`**; require **≥ 2** clusters; keep a
  **safety margin** before tip; **rebuild** when tip grows **> 8 MiB**.
- Tip tracker keys: both path and `file://` forms (and content keys as implemented in Live).

---

## Tests to port

Copy (or restore) at least:

```
core/media/src/test/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingFileDataSourceTest.kt
core/media/src/test/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/ReadableTipTrackerTest.kt
feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/EbmlProbeTest.kt
feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/MatroskaClusterIndexerTest.kt
feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/IncompleteMatroskaSeekExtractorTest.kt
feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/LiveSubtitleCueCacheTest.kt
feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitleCueMatcherTest.kt
```

Also port if present on the Live ref:

- `IncompleteLocalMedia` / `SparseAware*` tests
- `EmbeddedSubtitleCueExtractorTest` / `SubtitleCueParserTest`

Suggested run:

```bash
./gradlew :core:media:testDebugUnitTest :feature:player:testDebugUnitTest
```

---

## Release checklist

1. Bump Live `versionCode` / `versionName` in `app/build.gradle.kts` (Live line, not upstream).
2. Build universal APK — prefer `assembleRelease-with-debug-signing` (or project’s equivalent).
3. Commit; tag `vX.Y.Z`; `gh release create` with the APK attached.
4. **Avoid committing `.github/workflows` changes** if the GitHub OAuth token lacks the
   `workflow` scope (known push failure). Leave workflow edits for a token that has that scope.

---

## Do NOT port

| Item | Why |
|------|-----|
| Temporary PlaybackFailure “Copy log” diagnostics | Removed on purpose |
| `DownloadPathHeuristic` / path / folder-name special cases | Incomplete detection must stay content-based |
| `ApproximateByteSeekMap` / `MatroskaClusterFinder` | Failed approach; causes varint / invalid integer size errors |

---

## Verification matrix (short)

| Check | Expect |
|-------|--------|
| Finished MKV seek | Works (cue-based; not wrapped as incomplete) |
| After download completes, open file | Plays immediately (not blank loading screen); DefaultDataSource path |
| Mid-download MKV open | Starts without waiting for full file |
| Mid-download scrub | Seeks to indexed downloaded clusters |
| Live subtitles panel | Shared left/right split (`LiveSubtitlesSplit`, 35% panel); cycle right then left then off; rotate button closes the panel; on-video subtitles follow `showOnVideoSubtitles` and stay independent of the panel |
| Open with / share sheet | Finished local video via ACTION_VIEW / `content://` plays (not blank loader) |
| Side-by-side install | Original Next Player package **not** overwritten (`dev.sahilkashid.nextplayer`) |

---

## Agent-efficient checklist

When porting, work in this order:

1. Remotes + fetch + branch from upstream ref (`./scripts/port-from-upstream.sh` helps).
2. Branding (`applicationId`, `app_name`, Live version).
3. Checkout Live-only paths from `v1.3.0` / `v1.2.1` / latest Live tag / Live main (includes
   `LiveSubtitlesPanelPlacement`, `LiveSubtitlesFollowController`, and `LiveSubtitleCueMatcher`).
4. Manually merge touchpoints: `NextDataSourceFactory`, `ApiMediaSourceFactory`, `PlayerService`,
   `MediaPlayerScreen`, `PlayerContentFrame`, `SubtitleView`, `ControlsTopView`,
   `ControlsBottomView`, `RotateButton`, `MoreOptionsView`, `OverlayShowView`, `PlayerControls`,
   `MediaPlayerControls`, `SubtitleSelectorView`, `PlayerViewModel`,
   `VideoZoomAndContentScaleState`, `PlayerGestures`, player and subtitle settings screens,
   `PlayerPreferences`, strings, `app/build.gradle.kts`. On **v0.22.0**, keep Koin, HW+,
   Embedded styles, HDR / SDR, playback statistics, the adaptive More menu, decoder fallback,
   subtitle drag, settings import/export, URI grant retention, chapters, external audio, NEW
   badges, watch-history settings, tunneled playback, and PiP/SMB fixes, and re-apply Live on
   top. Do not drop `applicationIdSuffix` removal: Live APKs must stay
   `dev.sahilkashid.nextplayer` (no `.debug` / `.release` suffix). Keep upstream
   `gradle/libs.versions.toml`.

### Live-only features on v1.3.0

These are not provided by stock v0.22.0. Keep them.

- Live subtitles panel (cycle, left/right split, independent on-video text, cue cache and matcher, sidecar discovery, All-files access)
- Play while downloading, including settled-complete handoff
- Seek on incomplete MKVs
- Rebrand (`dev.sahilkashid.nextplayer`, "Next Player Live")
- `PreviousRestartResumeStore` (Previous itself is stock `seekToPrevious`)
- Remembered pinch zoom (`rememberPlayerZoom`, default on)
- Live default `subtitleOffsetY = -0.12` on stock drag-to-reposition
- Show-on-screen subtitles switch (`showOnVideoSubtitles`)
- Fresh-install defaults: system theme, high-contrast dark, remember brightness, double-tap play/pause, long-press 2x, preferred subtitle language English

v0.22.0 did not replace any of these. Do not remove one unless a later stock release truly does the same job.
5. Tests → assemble → smoke verification matrix → release.

If something “looks simpler” but contradicts a **Hard-won** bullet above, keep Live behavior.

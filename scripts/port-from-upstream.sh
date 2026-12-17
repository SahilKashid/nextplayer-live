#!/usr/bin/env bash
# Scaffold a Next Player Live port onto a newer upstream Next Player ref.
# Safe: creates a branch, prints checklists, does not force-push.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

UPSTREAM_URL="https://github.com/anilbeesetti/nextplayer.git"
ORIGIN_URL="https://github.com/SahilKashid/nextplayer-live.git"

usage() {
  cat <<'USAGE'
Usage: ./scripts/port-from-upstream.sh [upstream-ref] [live-source-ref]

  upstream-ref     Tag or branch on upstream (default: prompt, or upstream/main)
                   Examples: v0.18.0  upstream/v0.18.0  upstream/main
  live-source-ref  Live tree to copy features from (default: v1.3.0 if tagged,
                   else v1.2.1, else v1.2.0, else latest Live tag, else origin/main)

Creates branch live/port-<sanitized-ref> from the upstream ref, ensures remotes,
fetches tags, prints branding + copy paths + touchpoints + next commands.

Does NOT force-push. Does NOT auto-merge touchpoint files.

See docs/porting-from-upstream.md
USAGE
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

ensure_remote() {
  local name="$1" url="$2"
  if git remote get-url "$name" >/dev/null 2>&1; then
    echo "Remote '$name' OK: $(git remote get-url "$name")"
  else
    echo "Adding remote '$name' -> $url"
    git remote add "$name" "$url"
  fi
}

sanitize_ref() {
  # v0.18.0 / upstream/main -> v0-18-0 / main
  local r="$1"
  r="${r#upstream/}"
  r="${r#origin/}"
  r="${r#refs/tags/}"
  r="${r#refs/heads/}"
  echo "$r" | tr '/.' '-' | tr -cd 'A-Za-z0-9._-' | sed 's/^-*//;s/-*$//'
}

resolve_upstream_ref() {
  local raw="$1"
  if git rev-parse --verify -q "$raw" >/dev/null 2>&1; then
    echo "$raw"
    return
  fi
  if git rev-parse --verify -q "upstream/$raw" >/dev/null 2>&1; then
    echo "upstream/$raw"
    return
  fi
  if git rev-parse --verify -q "refs/tags/$raw" >/dev/null 2>&1; then
    echo "$raw"
    return
  fi
  echo "ERROR: cannot resolve upstream ref: $raw" >&2
  echo "Tried: $raw, upstream/$raw" >&2
  exit 1
}

resolve_live_ref() {
  local raw="$1"
  if git rev-parse --verify -q "$raw" >/dev/null 2>&1; then
    echo "$raw"
    return
  fi
  if git rev-parse --verify -q "origin/$raw" >/dev/null 2>&1; then
    echo "origin/$raw"
    return
  fi
  if git rev-parse --verify -q "refs/tags/$raw" >/dev/null 2>&1; then
    echo "$raw"
    return
  fi
  echo "ERROR: cannot resolve Live source ref: $raw" >&2
  exit 1
}

# --- remotes ---
ensure_remote upstream "$UPSTREAM_URL"
ensure_remote origin "$ORIGIN_URL"

echo ""
echo "==> Fetching upstream + origin (with tags)..."
git fetch upstream --tags
git fetch origin --tags

# --- args ---
UPSTREAM_ARG="${1:-}"
LIVE_ARG="${2:-}"

if [[ -z "$UPSTREAM_ARG" ]]; then
  if [[ -t 0 ]]; then
    read -r -p "Upstream ref [upstream/main]: " UPSTREAM_ARG
  fi
  UPSTREAM_ARG="${UPSTREAM_ARG:-upstream/main}"
fi

if [[ -z "$LIVE_ARG" ]]; then
  # Prefer v1.3.0 (upstream v0.22.0), else v1.2.1, else v1.2.0, else newest v* tag.
  if git rev-parse --verify -q "v1.3.0" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.3.0" >/dev/null 2>&1; then
    LIVE_ARG="v1.3.0"
  elif git rev-parse --verify -q "v1.2.1" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.2.1" >/dev/null 2>&1; then
    LIVE_ARG="v1.2.1"
  elif git rev-parse --verify -q "v1.2.0" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.2.0" >/dev/null 2>&1; then
    LIVE_ARG="v1.2.0"
  elif git rev-parse --verify -q "v1.1.4" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.1.4" >/dev/null 2>&1; then
    LIVE_ARG="v1.1.4"
  elif git rev-parse --verify -q "v1.1.1" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.1.1" >/dev/null 2>&1; then
    LIVE_ARG="v1.1.1"
  elif git rev-parse --verify -q "v1.1.0" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.1.0" >/dev/null 2>&1; then
    LIVE_ARG="v1.1.0"
  elif git rev-parse --verify -q "v1.0.9" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.0.9" >/dev/null 2>&1; then
    LIVE_ARG="v1.0.9"
  elif git rev-parse --verify -q "v1.0.8" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.0.8" >/dev/null 2>&1; then
    LIVE_ARG="v1.0.8"
  elif git rev-parse --verify -q "v1.0.7" >/dev/null 2>&1 || \
     git rev-parse --verify -q "refs/tags/v1.0.7" >/dev/null 2>&1; then
    LIVE_ARG="v1.0.7"
  else
    latest="$(git tag -l 'v*' --sort=-v:refname 2>/dev/null | head -n1 || true)"
    if [[ -n "${latest:-}" ]]; then
      LIVE_ARG="$latest"
    else
      LIVE_ARG="origin/main"
    fi
  fi
fi

UPSTREAM_REF="$(resolve_upstream_ref "$UPSTREAM_ARG")"
LIVE_REF="$(resolve_live_ref "$LIVE_ARG")"
BRANCH="live/port-$(sanitize_ref "$UPSTREAM_REF")"

echo ""
echo "Upstream ref : $UPSTREAM_REF ($(git rev-parse --short "$UPSTREAM_REF"))"
echo "Live source  : $LIVE_REF ($(git rev-parse --short "$LIVE_REF"))"
echo "New branch   : $BRANCH"

if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
  echo ""
  echo "Branch '$BRANCH' already exists."
  echo "  Checkout:  git checkout $BRANCH"
  echo "  Or delete: git branch -D $BRANCH  then re-run this script"
  echo "Not switching or resetting (idempotent / safe)."
else
  echo ""
  echo "==> Creating branch $BRANCH from $UPSTREAM_REF"
  git checkout -b "$BRANCH" "$UPSTREAM_REF"
fi

# --- Live-only paths (safe to checkout from Live ref) ---
LIVE_ONLY_PATHS=(
  # Feature A — Live subtitles
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/LiveSubtitlesPanel.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/LiveSubtitlesSplit.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesState.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitleCueMatcher.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesPanelPlacement.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesFollowController.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/LiveSubtitleCueCache.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/SubtitleCueLoader.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/SubtitleCueParser.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/EmbeddedSubtitleCueExtractor.kt"
  "core/ui/src/main/res/drawable/ic_live_subtitles.xml"
  # Feature B — growing datasources + factories
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingFileDataSource.kt"
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingContentDataSource.kt"
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/IncompleteLocalMedia.kt"
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/SparseAwareFileLength.kt"
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/ReadableTipTracker.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/GrowingAwareExtractorsFactory.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/GrowingFileLoadErrorHandlingPolicy.kt"
  # Feature C — incomplete MKV seek
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/EbmlProbe.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/MatroskaClusterIndexer.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/IncompleteMatroskaSeekExtractor.kt"
  # Docs
  "docs/live-subtitles.md"
  "docs/play-while-downloading.md"
  "docs/porting-from-upstream.md"
  "scripts/port-from-upstream.sh"
  # Tests
  "core/media/src/test/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/GrowingFileDataSourceTest.kt"
  "core/media/src/test/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/ReadableTipTrackerTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/EbmlProbeTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/MatroskaClusterIndexerTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/IncompleteMatroskaSeekExtractorTest.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/PreviousRestartResumeStore.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/service/PreviousRestartResumeStoreTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/LiveSubtitleCueCacheTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/EmbeddedSubtitleCueExtractorTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/utils/subtitle/SubtitleCueParserTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesPanelPlacementTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitleCueMatcherTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/ui/LiveSubtitlesSplitTest.kt"
  "feature/player/src/test/java/dev/anilbeesetti/nextplayer/feature/player/state/LiveSubtitlesStatePlacementTest.kt"
)

TOUCHPOINTS=(
  "app/build.gradle.kts"
  "core/ui/src/main/res/values/strings.xml"
  "core/media/src/main/java/dev/anilbeesetti/nextplayer/core/media/network/datasource/NextDataSourceFactory.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/PlayerService.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/service/ApiMediaSourceFactory.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/MediaPlayerScreen.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/PlayerContentFrame.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/PlayerActivity.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/SubtitleView.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/controls/ControlsTopView.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/controls/ControlsBottomView.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/buttons/RotateButton.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/SubtitleSelectorView.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/PlayerViewModel.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/state/VideoZoomAndContentScaleState.kt"
  "feature/player/src/main/java/dev/anilbeesetti/nextplayer/feature/player/ui/PlayerGestures.kt"
  "feature/settings/src/main/java/dev/anilbeesetti/nextplayer/settings/screens/player/PlayerPreferencesScreen.kt"
  "feature/settings/src/main/java/dev/anilbeesetti/nextplayer/settings/screens/player/PlayerPreferencesViewModel.kt"
  "core/model/src/main/java/dev/anilbeesetti/nextplayer/core/model/PlayerPreferences.kt"
  "README.md"
)

echo ""
echo "========================================"
echo " BRANDING CHECKLIST (must keep)"
echo "========================================"
cat <<'BRAND'
  [ ] app/build.gradle.kts: applicationId = "dev.sahilkashid.nextplayer"
  [ ] namespace may stay "dev.anilbeesetti.nextplayer"
  [ ] core/ui/.../strings.xml: app_name = "Next Player Live"
  [ ] Permission / player activity strings say Next Player Live
  [ ] versionName / versionCode are Live's line (v1.3.0 / 130, then v1.x / 1xx), not upstream's
BRAND

echo ""
echo "========================================"
echo " COPY Live-only paths from $LIVE_REF"
echo "========================================"
echo "Review the list, then run (skips missing paths on Live ref):"
echo ""
echo "  LIVE_REF=$LIVE_REF"
echo "  paths=("
for p in "${LIVE_ONLY_PATHS[@]}"; do
  echo "    $p"
done
echo "  )"
echo "  existing=()"
echo "  for p in \"\${paths[@]}\"; do"
echo "    if git cat-file -e \"\$LIVE_REF:\$p\" 2>/dev/null; then existing+=(\"\$p\"); fi"
echo "  done"
echo "  git checkout \"\$LIVE_REF\" -- \"\${existing[@]}\""
echo ""

# Offer to run copy if interactive and on the new branch
if [[ -t 0 ]] && [[ "$(git branch --show-current 2>/dev/null || true)" == "$BRANCH" ]]; then
  read -r -p "Copy Live-only paths from $LIVE_REF now? [y/N] " ans || true
  if [[ "${ans:-}" =~ ^[Yy]$ ]]; then
    existing=()
    for p in "${LIVE_ONLY_PATHS[@]}"; do
      if git cat-file -e "$LIVE_REF:$p" 2>/dev/null; then
        existing+=("$p")
      else
        echo "  (skip missing on Live ref) $p"
      fi
    done
    if ((${#existing[@]})); then
      git checkout "$LIVE_REF" -- "${existing[@]}"
      echo "Checked out ${#existing[@]} path(s) from $LIVE_REF (staged)."
    else
      echo "No Live-only paths found on $LIVE_REF."
    fi
  else
    echo "Skipped copy. Use the command block above when ready."
  fi
fi

echo ""
echo "========================================"
echo " TOUCHPOINTS — merge manually (do NOT blind-overwrite)"
echo "========================================"
for p in "${TOUCHPOINTS[@]}"; do
  echo "  - $p"
done
cat <<'TOUCH'
  MediaPlayerScreen: rememberLiveSubtitlesState, ~0.65/0.35 landscape, panel left or right, cyclePanel, closePanel before rotate
  ControlsTopView: PlayerTopAction.LIVE_SUBTITLES in the adaptive More menu (portrait/TV hidden);
                    onLiveSubtitlesClick / isLiveSubtitlesVisible / isLiveSubtitlesOnLeft / showLiveSubtitlesToggle
  RotateButton: onBeforeRotate then rotate (does not run for PlayerOrientationEffect)
  SubtitleSelectorView: Off sets showOnVideoSubtitles false and does not switchTrack(-1)
  PlayerPreferences: liveSubtitlesPanelOnLeft, showOnVideoSubtitles (showOverlaySubtitlesWithLivePanel is legacy JSON only);
                    rememberPlayerZoom, playerZoom, playerZoomPanX, playerZoomPanY (v1.1.2; leave stock playerVideoZoom);
                    subtitleOffsetY default -0.12 (v1.2.1; 20% from bottom after Media3 0.08 padding)
  NextDataSourceFactory: Growing* ONLY while shouldPlayAsGrowing; settled-complete -> DefaultDataSource
  Finished-download handoff: IncompleteLocalMedia / SparseAwareFileLength / Growing* /
                             GrowingAwareExtractorsFactory — DefaultDataSource when settled-complete
                             (never always-Growing; finished + Open-with content:// handoff: v1.0.1 / 11c919b2, v1.0.2 / 0e968022;
                             live-subtitles false-unsupported + VTT panel + overlay-with-panel + vertical position: v1.0.3;
                             panel persist + no auto-follow while paused: v1.0.4;
                             expanding-window progressive fill + hardened final-only cue cache: v1.0.5;
                             defaults SYSTEM+high-contrast, sidecar all-files/rescan/auto-select/%20 labels: v1.0.6;
                             media-change panel snap to playhead zone (listResetKey + nearest-cue): v1.0.7;
                             Previous was seekToPreviousMediaItem + maxSeek MAX in v1.0.8;
                             v1.2.1 reverts Previous to stock seekToPrevious (default 3s restart)
                             but PreviousRestartResumeStore keeps the pre-restart position;
                             v1.0.9 keeps the above on upstream v0.18.0.
                             v1.1.0 keeps them on upstream v0.19.0: stay on Koin (do not restore Hilt);
                             v1.1.1: panel cycle off→right→left→off; rotate button closes the panel;
                             on-video subtitles independent via showOnVideoSubtitles.
                             v1.1.2: remember pinch zoom globally (rememberPlayerZoom, default on),
                             same pattern as remember brightness. Resize mode stays playerVideoZoom.
                             Pan is a fraction of the player slot beside the live-subtitles panel.
                             v1.1.4: cue match via LiveSubtitleCueMatcher (no per-tick regex compile).
                             v1.2.0 on upstream v0.21.0: put GrowingAwareExtractorsFactory inside
                             ApiMediaSourceFactory only while shouldPlayAsGrowing; settled files keep
                             FfmpegSubtitleExtractorsFactory + withFfmpegSubtitles. Pass that factory
                             to ExternalAudioMediaSourceFactory. Keep stock subtitle drag
                             (subtitleOffsetY) only; Live default is -0.12 (20% from the bottom
                             after Media3's 0.08 padding). Reset subtitle position stays stock
                             (offset 0, about 8% from the bottom). Do not restore the Live
                             vertical-position slider (removed in v1.2.1). decodeStored maps a
                             leftover subtitleVerticalPosition s to -(s-0.08) when s>0.08, or 0
                             at or below 0.08, when offset is still 0.
                             onBeforeRotate on both RotateButtons
                             (regular and compact). Keep settings import/export, URI grant retention,
                             chapters, external audio, NEW badges, watch history, tunneled playback.
                             v1.3.0 on upstream v0.22.0: growing files skip HW+
                             (FfmpegMediaSourceFactory) and withFfmpegSubtitles. Settled files keep
                             HW+, Embedded styles, and the subtitle-config dedupe that stops a zoom
                             change from reloading playback. Live subtitles is PlayerTopAction
                             LIVE_SUBTITLES in the adaptive More menu (hidden in portrait and on TV).
                             onPlayerCommandRequest is deprecated in Media3 1.12 and still invoked.
                             No Live feature was dropped for v0.22.0.)
  PlayerService: ExternalAudioMediaSourceFactory(ApiMediaSourceFactory);
                 Previous is stock seekToPrevious (no maxSeek MAX). Keep PreviousRestartResumeStore.
  ApiMediaSourceFactory: Growing* extractors + GrowingFileLoadErrorHandlingPolicy while incomplete;
                         FfmpegSubtitleExtractorsFactory + withFfmpegSubtitles when settled
  PlayerContentFrame / SubtitleView: showOverlaySubtitles; keep stock setCues / subtitle drag (no SubtitleVerticalPosition)
  ControlsBottomView: onBeforeRotate for both RotateButton call sites
  strings.xml: live_subtitles* + jump_to_current_cue + remember_zoom_level (+ app_name)
  Player preferences screen: Remember zoom switch immediately after Remember brightness
TOUCH

echo ""
echo "========================================"
echo " DO NOT PORT"
echo "========================================"
cat <<'NOPORT'
  - PlaybackFailure Copy-log diagnostics
  - DownloadPathHeuristic / folder-name special cases
  - ApproximateByteSeekMap / MatroskaClusterFinder
  - Always-Growing routing for settled-complete / finished files
NOPORT

echo ""
echo "========================================"
echo " NEXT COMMANDS"
echo "========================================"
cat <<'NEXT'
  # Tests
  ./gradlew :core:media:testDebugUnitTest :feature:player:testDebugUnitTest

  # Build (prefer release-with-debug-signing if available)
  ./gradlew assembleRelease-with-debug-signing || ./gradlew assembleDebug

  # After branding + bump Live versionName/versionCode:
  git add -A
  git status
  # commit, push origin HEAD, tag v1.x, gh release create ...

  # Avoid committing .github/workflows unless OAuth has workflow scope

  # Full guide: docs/porting-from-upstream.md
NEXT

echo ""
echo "Done. Branch: $BRANCH  |  No force-push performed."

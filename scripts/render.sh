#!/usr/bin/env bash
set -euo pipefail
video_url="${VIDEO_URL:-}"
audio_url="${AUDIO_URL:-}"
output_name="${OUTPUT_NAME:-output}"
crf="${CRF:-23}"
fail() { echo "ERROR: $1" >&2; exit 1; }
validate_https_url() {
  local url="$1" label="$2"
  case "$url" in https://*) ;; *) fail "$label must start with https://" ;; esac
  case "$url" in *[[:space:]]*) fail "$label contains forbidden characters" ;; esac
  local host="${url#https://}"; host="${host%%/*}"; host="${host%%:*}"
  [ -n "$host" ] || fail "$label has no host"
}
[ -n "$video_url" ] || fail "VIDEO_URL is required"
validate_https_url "$video_url" "video_url"
if [ -n "$audio_url" ]; then validate_https_url "$audio_url" "audio_url"; fi
case "$output_name" in */*|*..*) fail "output_name must not contain path separators or .." ;; esac
if ! printf '%s' "$output_name" | grep -Eq '^[A-Za-z0-9._-]{1,80}$'; then fail "output_name invalid"; fi
output_name="${output_name%.mp4}.mp4"
case "$crf" in ''|*[!0-9]*) fail "crf must be an integer" ;; esac
if [ "$crf" -gt 51 ]; then fail "crf must be between 0 and 51"; fi
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
mkdir -p out
curl_opts=(--fail --location --proto '=https' --proto-redir '=https' --max-time 900 --retry 2 --silent --show-error)
echo "Downloading video..."
curl "${curl_opts[@]}" --output "$workdir/video.in" "$video_url"
ffmpeg_args=(-hide_banner -y -i "$workdir/video.in")
if [ -n "$audio_url" ]; then
  echo "Downloading audio..."
  curl "${curl_opts[@]}" --output "$workdir/audio.in" "$audio_url"
  ffmpeg_args+=(-i "$workdir/audio.in" -map 0:v:0 -map 1:a:0 -shortest)
fi
echo "Rendering out/$output_name (CRF $crf)..."
ffmpeg "${ffmpeg_args[@]}" -c:v libx264 -preset medium -crf "$crf" -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "out/$output_name"
ls -lh "out/$output_name"
echo "Done: out/$output_name"

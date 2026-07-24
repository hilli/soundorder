#!/bin/bash

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
source_svg="$root/Resources/AppIcon.svg"
master_png="$root/Resources/SoundOrder-1024.png"
iconset="$root/Resources/SoundOrder.iconset"
output_icns="$root/Resources/SoundOrder.icns"

sips -s format png "$source_svg" --out "$master_png" >/dev/null

rm -rf "$iconset"
mkdir -p "$iconset"

resize() {
  local size="$1"
  local filename="$2"
  sips -z "$size" "$size" "$master_png" --out "$iconset/$filename" >/dev/null
}

resize 16 icon_16x16.png
resize 32 icon_16x16@2x.png
resize 32 icon_32x32.png
resize 64 icon_32x32@2x.png
resize 128 icon_128x128.png
resize 256 icon_128x128@2x.png
resize 256 icon_256x256.png
resize 512 icon_256x256@2x.png
resize 512 icon_512x512.png
resize 1024 icon_512x512@2x.png

iconutil -c icns "$iconset" -o "$output_icns"

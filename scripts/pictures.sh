#!/bin/bash
# Redraws the pictures in the README and the background of the disk image with
# the app's own renderer. Needs a GPU, and cwebp and img2webp: brew install webp
#
#   scripts/pictures.sh            everything
#   scripts/pictures.sh quit sort  only these
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
work="$PWD/work/native/pictures";mkdir -p "$work" docs/pictures
files=();for file in Sources/*.swift;do [[ $file == */main.swift ]] || files+=("$file");done
swiftc -O -enforce-exclusivity=unchecked -swift-version 5 -suppress-warnings -target "$(uname -m)-apple-macosx14.0" "${files[@]}" Tools/Pictures.swift -o "$work/draw"

films=(banner banner-dark point choose quit sort dust restart coats)
all=("${films[@]}" ages disk download)
want=("$@");[[ $# -gt 0 ]] || want=("${all[@]}")
printf '%s\n' "${want[@]}" | xargs -P 3 -I % sh -c 'rm -rf "$1/%";"$1/draw" % "$1/%"' _ "$work"

# reel <name> <width> <quality>. Stores only what changes from one to the next.
reel(){
  local dir="$work/$1"
  ls "$dir"/*.png | xargs -P 6 -n 24 sips --resampleWidth "$2" >/dev/null 2>&1
  img2webp -loop 0 -min_size -lossy -q "$3" -m 4 -d 40 "$dir"/*.png -o "docs/pictures/$1.webp" >/dev/null
}
jobs=()
for name in "${want[@]}";do case $name in
  banner|banner-dark) reel "$name" 1080 58 & jobs+=($!);;
  coats) reel "$name" 480 52 & jobs+=($!);;
  point|choose|quit|sort|dust|restart) reel "$name" 640 60 & jobs+=($!);;
  ages) for i in 0 1 2 3;do cwebp -quiet -q 86 -m 6 -resize 520 0 "$work/ages/age-$i.png" -o "docs/pictures/age-$i.webp";done;;
  download) cp "$work/download/download.png" docs/pictures/;;
  disk) sips -s dpiWidth 144 -s dpiHeight 144 "$work/disk/disk@2x.png" >/dev/null
        tiffutil -cathidpicheck "$work/disk/disk.png" "$work/disk/disk@2x.png" -out App/dmg-background.tiff 2>/dev/null;;
esac;done
for job in ${jobs[@]+"${jobs[@]}"};do wait "$job";done

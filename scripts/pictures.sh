#!/bin/bash
# Makes the pictures in the README and the background of the disk image.
#
#   film quit sort dust restart   recordings of the app's real
#                    window, with an example wall. It opens on your screen.
#   banner banner-dark card                    the top of the web page, filmed
#                    picture by picture. Needs Google Chrome and Node 22.
#   ages disk download                         drawn by the app's own renderer
#
#   scripts/pictures.sh            everything
#   scripts/pictures.sh quit sort  only these
#
# The letters of the name are drawn by themselves: node Tools/letters.mjs
#
# Needs a GPU, and WebP's library: brew install webp
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
work="$PWD/work/pictures";mkdir -p "$work" docs/pictures
want=("$@");[[ $# -gt 0 ]] || want=(film quit sort dust restart banner banner-dark card ages disk download)
some(){ for name in "${want[@]}";do [[ " $* " == *" $name "* ]] && return 0;done;return 1; }

lib="$(brew --prefix webp)"
clang -O2 -fobjc-arc Tools/reel.m -I"$lib/include" -L"$lib/lib" -lwebp -lwebpmux -framework Foundation -framework ImageIO -framework CoreGraphics -o "$work/reel"
reel(){ "$work/reel" "$work/$1" "$2" "docs/pictures/$1.webp"; }

# Recorded one after another, so that each has the Mac to itself.
if some film quit sort dust restart;then
  trap 'forget work/native/meter/Look.app' EXIT
  TEST=Look scripts/build.sh >/dev/null
  mkdir -p work/native/home
  for name in "${want[@]}";do case $name in film|quit|sort|dust|restart)
    HOME="$PWD/work/native/home" CFFIXED_USER_HOME="$PWD/work/native/home" work/native/meter/Look.app/Contents/MacOS/Quitsy --measure "$([[ $name == film ]] && echo film || echo "film-$name")";;
  esac;done
fi
if some ages disk download;then
  files=();for file in Sources/*.swift;do [[ $file == */main.swift ]] || files+=("$file");done
  swiftc -O -enforce-exclusivity=unchecked -swift-version 5 -suppress-warnings -target "$(uname -m)-apple-macosx14.0" "${files[@]}" Tools/Pictures.swift -o "$work/draw"
fi
jobs=()
for name in "${want[@]}";do case $name in
  film) reel film 78 & jobs+=($!);;
  quit|sort|dust|restart) reel "$name" 74 & jobs+=($!);;
  banner) { node Tools/banner.mjs "$work/banner" 0;reel banner 75; } & jobs+=($!);;
  banner-dark) { node Tools/banner.mjs "$work/banner-dark" 2;reel banner-dark 75; } & jobs+=($!);;
  card) node Tools/banner.mjs "$work/card" 0 card;sips -s format jpeg -s formatOptions 88 "$work/card/card.png" --out docs/page/card.jpg >/dev/null;;
  ages) "$work/draw" ages "$work/ages";for i in 0 1 2 3;do cwebp -quiet -q 86 -m 6 -resize 520 0 "$work/ages/age-$i.png" -o "docs/pictures/age-$i.webp";done;;
  download) "$work/draw" download "$work/download";cp "$work/download/download.png" "$work/download/demo.png" docs/pictures/;;
  disk) "$work/draw" disk "$work/disk";sips -s dpiWidth 144 -s dpiHeight 144 "$work/disk/disk@2x.png" >/dev/null
        tiffutil -cathidpicheck "$work/disk/disk.png" "$work/disk/disk@2x.png" -out App/dmg-background.tiff 2>/dev/null;;
esac;done
for job in ${jobs[@]+"${jobs[@]}"};do wait "$job";done

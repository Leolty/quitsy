# Sourced from the project's folder. Everything temporary stays in work/.
export TMPDIR="$PWD/work/native/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/native/modules" SWIFT_MODULECACHE_PATH="$PWD/work/native/modules"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH"

# forget Some.app …   when a test is done with its own copies: takes them out of
# macOS's list of apps, with their settings, and deletes them. Otherwise each
# would turn up in System Settings as an app of its own. Only ever in work/.
real_home="$HOME" project="$PWD"
forget(){
  local app id register=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  for app in "$@";do
    [[ $app == /* ]] || app="$project/$app"
    [[ $app == "$project"/work/*.app && -d $app ]] || continue
    id="$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist" 2>/dev/null)" || id=
    # One opened by macOS may still be on its way out.
    pkill -f "^$app/Contents/MacOS/" && sleep 1
    "$register" -u "$app" >/dev/null 2>&1 || true
    rm -rf "$app"
    case $id in com.leolty.Quitsy.?*|com.leolty.AtticFixture?*) forget_settings "$id";;esac
  done
}
forget_settings(){
  HOME="$real_home" CFFIXED_USER_HOME="$real_home" defaults delete "$1" >/dev/null 2>&1 || true
  rm -f "$real_home/Library/Preferences/$1.plist"
}

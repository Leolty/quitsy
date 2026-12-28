# Sourced from the project's folder. Everything temporary stays in work/.
export TMPDIR="$PWD/work/native/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/native/modules" SWIFT_MODULECACHE_PATH="$PWD/work/native/modules"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH"

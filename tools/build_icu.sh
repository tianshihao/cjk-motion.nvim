#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=79.1
sha=06fa63ecb521048f8082f12ad988f6b678d90cbd88aafce24cbc94902b191d99
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
case "$(uname -s)" in
  Darwin) ext=dylib; platform=macos; link=(-dynamiclib -Wl,-install_name,@rpath/cjk_icu.dylib -Wl,-dead_strip '-Wl,-exported_symbol,_cjk_*') ;;
  Linux) ext=so; platform=linux; link=(-shared -Wl,--exclude-libs,ALL -Wl,-z,defs -pthread -ldl) ;;
  MINGW*|MSYS*|UCRT*)
    ext=dll
    platform=windows
    link=(-shared -static -Wl,--exclude-all-symbols -ladvapi32)
    ;;
  *) echo "Unsupported build platform" >&2; exit 1 ;;
esac
case "$(uname -m)" in
  x86_64|amd64) arch=x64 ;;
  arm64|aarch64) arch=arm64 ;;
  *) arch=$(uname -m) ;;
esac

if [[ -z "${CJK_ICU_SOURCE_BUILD:-}" ]]; then
  if [[ -f "native/cjk_icu.$ext" ]]; then
    echo "ICU runtime already present: native/cjk_icu.$ext"
    exit 0
  fi
  if [[ "$ext" != dll ]]; then
    asset="cjk-icu-$version-$platform-$arch.tar.gz"
    url="https://github.com/tianshihao/cjk-motion.nvim/releases/download/icu-$version/$asset"
    if curl -fLsS --retry 3 "$url" -o "$tmp/$asset" \
      && tar -xzf "$tmp/$asset" -C native \
      && [[ -f "native/cjk_icu.$ext" ]]; then
      echo "installed prebuilt ICU runtime: native/cjk_icu.$ext"
      exit 0
    fi
    echo "prebuilt ICU runtime unavailable for $platform-$arch, building from source" >&2
  else
    echo "bundled Windows ICU runtime missing, building from source" >&2
  fi
fi

prefix=${CJK_ICU_PREFIX:-}
if [[ -z "$prefix" ]]; then
  url="https://github.com/unicode-org/icu/releases/download/release-$version/icu4c-$version-sources.tgz"
  curl -fLsS --retry 3 "$url" -o "$tmp/icu.tgz"
  if command -v sha256sum >/dev/null; then
    actual=$(sha256sum "$tmp/icu.tgz")
  else
    actual=$(shasum -a 256 "$tmp/icu.tgz")
  fi
  [[ ${actual%% *} == "$sha" ]] || { echo "ICU checksum mismatch" >&2; exit 1; }
  tar -xzf "$tmp/icu.tgz" -C "$tmp"
  prefix="$tmp/install"
  (
    cd "$tmp/icu/source"
    export CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC"
    opts=(--prefix="$prefix" --disable-shared --enable-static
      --with-data-packaging=static --disable-tests --disable-samples)
    if [[ "$ext" == dll ]]; then opts+=(--build=x86_64-w64-mingw32); fi
    ./configure "${opts[@]}"
    if [[ "$ext" == dll ]]; then
      # Avoid host-side pkgdata tools. The source archive ships little-endian data.
      mkdir -p lib "$prefix/lib" "$prefix/include"
      make -C common -j"${CJK_JOBS:-4}" all
      cp -R common/unicode "$prefix/include/"
      cp lib/*icuuc.a "$prefix/lib/libicuuc.a"
      cd data/in
      test -f icudt79l.dat
      cat > data.S <<'ASM'
.section .rdata,"dr"
.balign 16
.global icudt79_dat
icudt79_dat:
.incbin "icudt79l.dat"
ASM
      "${CC:-cc}" -c data.S -o data.o
      ar rcs "$prefix/lib/libicudata.a" data.o
    else
      make -j"${CJK_JOBS:-4}"
      make install
    fi
  )
fi

common="$prefix/lib/libicuuc.a"
[[ -f "$common" ]] || common="$prefix/lib/libsicuuc.a"
data="$prefix/lib/libicudata.a"
[[ -f "$data" ]] || data="$prefix/lib/libicudt.a"
[[ -f "$data" ]] || data="$prefix/lib/libsicudt.a"
"${CXX:-c++}" -std=c++17 -O2 -fPIC -fvisibility=hidden -DU_STATIC_IMPLEMENTATION \
  -I"$prefix/include" native/wordbreak.cpp "$common" "$data" \
  "${link[@]}" -o "$tmp/cjk_icu.$ext"
license="$prefix/share/icu/$version/LICENSE"
[[ -f "$license" ]] || license="$tmp/icu/LICENSE"
cp "$license" native/ICU-LICENSE
mv "$tmp/cjk_icu.$ext" native/

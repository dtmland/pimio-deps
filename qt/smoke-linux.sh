#!/usr/bin/env bash
set -euo pipefail
bundle=$1
source_dir=$2
mkdir -p /work/relocated /work/build
tar -xzf "$bundle" -C /work/relocated
qt=/work/relocated/6.8.3/gcc_64
[[ "$("$qt/bin/qmake" -query QT_INSTALL_PREFIX)" == "$qt" ]]
[[ "$("$qt/bin/qtpaths" --query QT_INSTALL_PREFIX)" == "$qt" ]]
[[ "$(PKG_CONFIG_PATH="$qt/lib/pkgconfig" pkg-config --variable=prefix Qt6Core)" == "$qt/lib/pkgconfig/../.." ]]
cmake -S "$source_dir" -B /work/build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$qt" \
    -DPIMIO_WITH_LORE=OFF -DPIMIO_BUILD_TESTS=OFF
cmake --build /work/build --parallel 2

#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C XZ_OPT=-T4
umask 022
printf '%s  out/%s\n' "$LLVM_SHA256" "$LLVM_SOURCE" | sha256sum --check
work=$(mktemp -d out/lldb-package.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
stage=$work/package
licenses=$stage/share/licenses
mkdir -p "$stage/bin" out/dist
bash scripts/llvm-notices.sh "$licenses" debugger
tar_options=(--sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --format=gnu)

if [[ $1 == server ]]; then
    asset=$SERVER_ASSET
    install -m 0755 "$SERVER_BUILD/bin/lldb-server" "$stage/bin/"
    cp -r "$ANDROID_NDK_HOME/licenses" "$licenses/ndk"
elif [[ $HOST == *-windows ]]; then
    asset=$LLDB_ASSET
    printf '%s  out/%s\n' "$LLDB_PYTHON_SHA256" "$LLDB_PYTHON_BINARY" | sha256sum --check
    mkdir -p "$stage/lib/clang/${LLVM_VERSION%%.*}"
    cp -r "$LLDB_BUILD/lib/clang/${LLVM_VERSION%%.*}/include" "$stage/lib/clang/${LLVM_VERSION%%.*}/"
    cp "$LLDB_BUILD/bin/"{lldb.exe,lldb-dap.exe,lldb-argdumper.exe,liblldb.dll} "$stage/bin/"
    mkdir -p "$stage/lib/site-packages"
    cp -r "$LLDB_BUILD/lib/site-packages/lldb" "$stage/lib/site-packages/"
    for binding in "$stage/lib/site-packages/lldb/native"/_lldb*.pyd; do
        test -f "$binding"
        rm -- "$binding"
        ln "$stage/bin/liblldb.dll" "$binding"
    done

    # Keep the DLL imported by liblldb and the matching Python library next to the debugger.
    # The ._pth file keeps both LLDB and Python independent of the registry and user installs.
    python_dll=python$LLDB_PYTHON_ABI
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$stage/bin" \
        --exclude='*.pdb' --exclude='*/__pycache__' --exclude='*/site-packages' \
        --exclude='*/Lib/test' --exclude='*/Lib/ensurepip' --exclude='*/DLLs/_test*' \
        --exclude='*/DLLs/_ctypes_test.pyd' --exclude='*/DLLs/_tkinter.pyd' \
        --exclude='*/DLLs/tcl*.dll' --exclude='*/DLLs/tk*.dll' \
        python/install/{Lib,DLLs,python.exe,python3.dll,"$python_dll.dll"} \
        --wildcards --no-wildcards-match-slash 'python/install/vcruntime*.dll'
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=1 -C "$licenses" python/licenses
    mv "$licenses/licenses" "$licenses/python"
    printf '%s\n' . Lib DLLs ../lib/site-packages > "$stage/bin/$python_dll._pth"
    cp "$LLDB_BUILD/bin/"{msvcp140,vcruntime140}*.dll "$stage/bin/"
    # NTFS and POSIX report different executable bits for PE binaries and extracted headers.
    tar_options+=(--mode='a=r,u+w,a+X')
elif [[ $HOST == *-macos ]]; then
    asset=$LLDB_ASSET
    printf '%s  out/%s\n' "$LLDB_PYTHON_SHA256" "$LLDB_PYTHON_BINARY" | sha256sum --check
    for component in lldb lldb-dap lldb-argdumper liblldb lldb-python-scripts; do
        cmake --install "$LLDB_BUILD" --prefix "$PWD/$stage" --component "$component"
    done
    mkdir -p "$stage/lib/clang/${LLVM_VERSION%%.*}" "$stage/python/bin"
    cp -R "$LLDB_BUILD/lib/clang/${LLVM_VERSION%%.*}/include" "$stage/lib/clang/${LLVM_VERSION%%.*}/"
    python=python$LLDB_PYTHON_MINOR
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$stage/python" \
        --exclude='*/__pycache__' --exclude='*/site-packages' --exclude='*/config-*' \
        --exclude="*/$python/test" --exclude="*/$python/ensurepip" \
        --exclude='*/lib-dynload/_test*' --exclude='*/lib-dynload/_ctypes_test*' \
        --exclude='*/lib-dynload/_tkinter*' \
        "python/install/lib/lib$python.dylib" "python/install/lib/$python"
    python_library=$stage/python/lib/lib$python.dylib
    printf '%s\n' 'int Py_BytesMain(int argc, char **argv);' \
        'int main(int argc, char **argv) { return Py_BytesMain(argc, argv); }' |
        xcrun --sdk "$MACOS_SDK" clang -arch "$(lipo -archs "$python_library")" -mmacosx-version-min=12.0 \
            -Wl,-rpath,@loader_path/../lib -x c - -x none "$python_library" -o "$stage/python/bin/$python"
    mkdir "$licenses/python"
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$licenses/python" python/licenses
    for binary in "$stage/bin/"{lldb,lldb-dap,lldb-argdumper} "$stage/lib/"liblldb*.dylib \
        "$stage/python/bin/$python" "$python_library"; do
        if [[ ! -L $binary ]]; then
            codesign --force --sign - --timestamp=none "$binary"
        fi
    done
elif [[ $HOST == *-linux-gnu ]]; then
    asset=$LLDB_ASSET
    printf '%s  out/%s\n' "$LLVM_BINARY_SHA256" "$LLVM_BINARY" "$LLDB_PYTHON_SHA256" "$LLDB_PYTHON_BINARY" | sha256sum --check
    binary=${LLVM_BINARY%.tar.xz}
    python=python$LLDB_PYTHON_MINOR
    tar -xJf "out/$LLVM_BINARY" --strip-components=1 -C "$stage" \
        "$binary/bin/"{lldb,lldb-dap,lldb-argdumper} "$binary/lib/clang/${LLVM_VERSION%%.*}/include" \
        "$binary/lib/"{liblldb.so,liblldb.so."${LLVM_VERSION%.*}",liblldb.so."$LLVM_VERSION","$python/site-packages/lldb"}
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$stage" \
        --exclude='*/__pycache__' --exclude='*/site-packages' --exclude='*/config-*' \
        --exclude="*/$python/test" --exclude="*/$python/ensurepip" \
        --exclude='*/lib-dynload/_test*' --exclude='*/lib-dynload/_ctypes_test*' \
        --exclude='*/lib-dynload/_tkinter*' --exclude='*/lib-dynload/_dbm*' \
        "python/install/lib/lib$python.so.1.0" "python/install/lib/$python"
    mkdir "$licenses/python" "$stage/libexec"
    tar --zstd -xf "out/$LLDB_PYTHON_BINARY" --strip-components=2 -C "$licenses/python" python/licenses
    for tool in lldb lldb-dap; do
        mv "$stage/bin/$tool" "$stage/libexec/"
        install -m 0755 scripts/lldb-launcher.sh "$stage/bin/$tool"
    done
    ln -s ../bin/lldb-argdumper "$stage/libexec/lldb-argdumper"
elif [[ $HOST == *-linux-musl ]]; then
    asset=$LLDB_ASSET
    prefix=${LLVM_PREFIX:-/usr/lib/llvm23}
    mkdir "$stage/lib"
    cp "$LLDB_BUILD/bin/"{lldb,lldb-dap,lldb-argdumper} "$stage/bin/"
    cp -L "$LLDB_BUILD/lib/liblldb.so.23.1" "$stage/lib/"
    cp -L "$prefix/lib/"{libclang-cpp.so.23.1,libLLVM.so.23.1} "$stage/lib/"
    cp -a "$prefix/lib/clang" "$stage/lib/"
    for tool in "$stage"/bin/*; do
        patchelf --set-rpath "\$ORIGIN/../lib" "$tool"
    done
    for library in "$stage"/lib/*.so.*; do
        patchelf --set-rpath "\$ORIGIN" "$library"
    done
    printf '%s\n' 'AOSStudio set relative library search paths and relocated the LLDB tools and their LLVM dependencies.' > "$licenses/NOTICE"
else
    exit 1
fi

if [[ $1 == host && $HOST == *-linux-* ]]; then
    PYTHONPATH=build-common/python python3 -B -m build_common.linux_runtime install lldb "$HOST" "$stage"
fi

tar "${tar_options[@]}" -C "$stage" -cf - . | gzip -n -1 > "$work/$asset"
mv -f "$work/$asset" "out/dist/$asset"
sha256sum "out/dist/$asset"

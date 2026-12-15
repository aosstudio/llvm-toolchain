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

if [[ $1 == server ]]; then
    asset=$SERVER_ASSET
    install -m 0755 "$SERVER_BUILD/bin/lldb-server" "$stage/bin/"
    "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip" "$stage/bin/lldb-server"
    cp -r "$ANDROID_NDK_HOME/licenses" "$licenses/ndk"
else
    asset=$LLDB_ASSET
    mkdir "$stage/lib"
    case $HOST in
        *-linux-gnu)
            inputs=out/lldb/$HOST
            (cd "$inputs" && sha256sum --strict -c "../../../locks/lldb-$HOST.sha256")
            while read -r _ name; do
                dpkg-deb -x "$inputs/$name" "$work/deb"
            done < "locks/lldb-$HOST.sha256"
            llvm=$work/deb/usr/lib/llvm-21
            libs=$work/deb/usr/lib/$HOST
            cp "$llvm/bin/"{lldb,lldb-dap,lldb-argdumper} "$stage/bin/"
            cp "$libs/"{liblldb-21.so.1,libclang-cpp.so.21.1,libLLVM.so.21.1} "$stage/lib/"
            cp -a "$llvm/lib/"{clang,python3.13} "$stage/lib/"
            cp -L "$libs/"{libxml2.so.2,libpython3.13.so.1.0} "$stage/lib/"
            cp -a "$work/deb/usr/lib/python3.13/." "$stage/lib/python3.13/"
            # Drop Debian's external links to its site configuration and development library.
            rm "$stage/lib/python3.13/sitecustomize.py" "$stage/lib/python3.13/config-3.13-$HOST/libpython3.13.so"
            # Debian resolves its Python path relative to liblldb, under llvm-21/lib.
            mkdir "$stage/llvm-21"
            ln -s ../lib "$stage/llvm-21/lib"
            bindings=$stage/lib/python3.13/site-packages/lldb
            ln -sfn ../../../liblldb-21.so.1 "$bindings/_lldb.cpython-313-$HOST.so"
            cp "$work/deb/usr/share/doc/liblldb-21/copyright" "$licenses/debian.txt"
            cp "$work/deb/usr/share/doc/libpython3.13/copyright" "$licenses/python.txt"
            cp "$work/deb/usr/share/doc/libxml2/copyright" "$licenses/libxml2.txt"
            ;;
        *-linux-musl)
            prefix=${LLVM_PREFIX:-/usr/lib/llvm21}
            cp "$LLDB_BUILD/bin/"{lldb,lldb-dap,lldb-argdumper} "$stage/bin/"
            cp -L "$LLDB_BUILD/lib/liblldb.so.21.1" "$stage/lib/"
            cp -L "$prefix/lib/"{libclang-cpp.so.21.1,libLLVM.so.21.1} "$stage/lib/"
            cp -a "$prefix/lib/clang" "$stage/lib/"
            ;;
        *) exit 1 ;;
    esac
    for tool in "$stage"/bin/*; do
        patchelf --set-rpath "\$ORIGIN/../lib" "$tool"
    done
    for library in "$stage"/lib/*.so.*; do
        patchelf --set-rpath "\$ORIGIN" "$library"
    done
    if [[ $HOST == *-linux-gnu ]]; then
        mkdir "$stage/libexec"
        for tool in lldb lldb-dap; do
            mv "$stage/bin/$tool" "$stage/libexec/"
            install -m 0755 scripts/lldb-launcher.sh "$stage/bin/$tool"
        done
        ln -s ../bin/lldb-argdumper "$stage/libexec/lldb-argdumper"
    fi
    printf '%s\n' 'AOSStudio set relative library search paths and relocated the LLDB tools and their LLVM dependencies.' > "$licenses/NOTICE"
fi

tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner --format=gnu \
    -C "$stage" -cf - . | gzip -n -1 > "$work/$asset"
mv -f "$work/$asset" "out/dist/$asset"
sha256sum "out/dist/$asset"

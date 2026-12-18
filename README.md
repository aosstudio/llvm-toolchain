# AOSStudio LLVM Toolchain

This repository packages LLVM 21.1.8 tools for AOSStudio, including clangd and clang-format for C/C++ editing and LLDB for Android native debugging. Both packages support x86-64 and ARM64 on Linux (glibc or musl), Windows and macOS.

The macOS packages require macOS 12 or later. For native debugging, use a debuggable app on Android 9 or newer. Keep the matching unstripped libraries so LLDB can show source locations and local variables.

## Linux runtime dependencies

Install the runtime libraries for both editing and debugging.

**Debian 13**

```sh
extra=
if [ "$(dpkg --print-architecture)" = amd64 ]; then extra=libipt2; fi
sudo apt-get install libstdc++6 libcurl4t64 libedit2 libexpat1 libffi8 libncurses6 libz3-4 libzstd1 liblzma5 zlib1g $extra
```

**Alpine 3.24**

```sh
apk add libstdc++ libcurl libffi libxml2 zlib zstd-libs
```

## License

The [Apache License 2.0](LICENSE) covers AOSStudio’s build scripts, workflows and documentation. LLVM tools use the Apache License 2.0 with LLVM Exceptions. Bundled dependencies retain their own licenses and notices.

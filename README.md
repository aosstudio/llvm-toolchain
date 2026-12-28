# AOSStudio LLVM Toolchain

This repository packages LLVM 23.1.6 tools for AOSStudio, including clangd and clang-format for C/C++ editing and LLDB for Android native debugging. Both packages support x86-64 and ARM64 on Linux (glibc 2.38 or later, or musl), Windows and macOS.

The macOS packages require macOS 12 or later. For native debugging, use a debuggable app on Android 9 or newer. Keep the matching unstripped libraries so LLDB can show source locations and local variables.

## License

The [Apache License 2.0](LICENSE) covers AOSStudio’s build scripts, workflows and documentation. LLVM tools use the Apache License 2.0 with LLVM Exceptions. Bundled dependencies retain their own licenses and notices.

# Build and use AOSStudio LLVM Toolchain

The editor tools and debugger use [LLVM 23.1.6](https://github.com/llvm/llvm-project/releases/tag/llvmorg-23.1.6). The [source lock](../locks/llvm.mk) records the upstream commit, release URLs and SHA-256 values.

## GitHub Actions

**CI** runs `make check` on pull requests, pushes to `main` and manual runs.

Run **Build** manually to select targets. The default selection builds the editor tools and LLDB for Linux x86-64 with glibc. Each desktop host produces both packages. Select Android ABIs separately for `lldb-server`. Select **Build all supported targets** to build all 20 archives.

Each job uploads its archive before verification. Once every selected job passes, a run on `main` publishes the selected archives to [Nightly](https://github.com/aosstudio/llvm-toolchain/releases/tag/latest). Runs on other branches keep the archives in GitHub Actions.

Run **Release** on `main` with a positive `build_revision`, starting at `1`. It reads the LLVM version from the source lock and checks all 20 Nightly archives from the same matrix as **Build**. The tag `v<LLVM version>-<build revision>` contains clang-tools and LLDB for eight desktop hosts and lldb-server for four Android ABIs. Release copies the verified archives without rebuilding. Repeating a release keeps matching files intact. Use a new revision if any published archive has changed.

## C/C++ editor tools

Use GNU Make, Bash, curl, coreutils, GNU tar, xz and gzip. For Linux, initialize the build-common submodule with `git submodule update --init`. Install findmnt, Python 3.11 or later, GNU binutils and patchelf. GNU targets also require dpkg-deb. Set `HOST` to `x86_64-linux-gnu` (default), `aarch64-linux-gnu`, `x86_64-linux-musl` or `aarch64-linux-musl`. All four archives can be assembled on Debian 13. Run verification on the corresponding host. The Linux archives include private runtime libraries in `lib/runtime` and their notices in `share/licenses/linux-runtime`.

```sh
make build-editor HOST=x86_64-linux-gnu
make verify-editor HOST=x86_64-linux-gnu
```

For offline builds, run `make fetch-editor` once with network access and then `make package-editor` offline, specifying the same `HOST` both times. Assembly verifies every input before extraction. The output is `out/dist/aosstudio-clang-tools-23.1.6-<host>.tar.gz`. LLVM, Clang and clang-tools-extra use Apache-2.0 with LLVM exceptions. Keep the upstream notices with the package.

The glibc builds use LLVM's release executables and resource headers. The musl builds use Alpine 3.25 packages from [clang23](https://gitlab.alpinelinux.org/alpine/aports/-/tree/cf0cd1cf56b7541f48e1b185964d8d4b6808cb51/main/clang23) and [llvm23](https://gitlab.alpinelinux.org/alpine/aports/-/tree/0ff254ace41866ecb1d617f937270472a79c38ca/main/llvm23), pinned separately for [x86-64](../locks/x86_64-linux-musl.sha256) and [ARM64](../locks/aarch64-linux-musl.sha256). The executables use a relative RUNPATH to find the bundled LLVM and Clang shared libraries after extraction.

The two Windows targets use LLVM release archives. Both macOS targets build from the pinned sources on Apple Silicon with the same Xcode and SDK as LLDB, CMake and Ninja. Intel verification runs under Rosetta. Verification checks that each editor executable and the LLDB and Python binaries match the requested architecture, have valid signatures and require at most macOS 12.0.

For the Android check, build the SDK's JNI sample with Gradle in Debug mode for x86-64. Run the check with the same filesystem paths that were visible to Gradle. The compilation database contains absolute paths to the source, build directory and NDK.

```sh
make verify-editor-jni JNI_APP=/mnt/project/jni-app
```

This checks formatting and parses the JNI source with the packaged clangd. It requires an Android target and sysroot in the command selected from the Gradle compilation database. A fallback host command fails verification.

## LLDB and Android debugging

Build on disk and leave the output directory in place to reuse the verified LLVM sources. On Linux, install the Linux packaging tools listed above and a C++ compiler for the verification fixture.

For glibc, install zstd on Debian 13. The debugger and editor use the same upstream LLVM release archive. The debugger also includes [CPython 3.14](https://docs.astral.sh/python-build-standalone/) for its Python bindings. Both architectures can be packaged on one machine. Run verification on the matching host.

```sh
make build-lldb HOST=x86_64-linux-gnu
make verify-lldb HOST=x86_64-linux-gnu
```

For musl, build LLDB from source on the target Alpine 3.25 host against LLVM and Clang 23.1.6. Install the following additional build dependencies.

```sh
apk add cmake ninja-is-really-ninja python3 util-linux g++ linux-headers \
  clang23=23.1.6-r0 clang23-dev clang23-static clang23-libclang clang23-extra-tools \
  llvm23-dev=23.1.6-r0 llvm23-static llvm23-gtest libxml2-dev curl-dev libffi-dev zlib-dev zstd-dev
CC=clang-23 CXX=clang++-23 make build-lldb HOST="$(uname -m)-linux-musl"
make verify-lldb HOST="$(uname -m)-linux-musl"
```

The output is `out/dist/aosstudio-lldb-23.1.6-<host>.tar.gz`. Verification extracts the package to a new path, checks the debugger and adapter versions and resolves a breakpoint in a C++ program with debug information.

### Windows debugger

Install Visual Studio 2026 C++ Build Tools with Windows SDK 10.0.26100.0, CMake and Ninja. In an MSYS2 shell with GNU Make, curl, GNU tar, xz, zstd, gzip and coreutils, use the triplet for the machine running the debugger.

```sh
make build-lldb HOST=x86_64-windows
make verify-lldb HOST=x86_64-windows
```

Use `HOST=aarch64-windows` for ARM64. The locked clang-cl 23.1.6 compiles LLDB 23.1.6 against the shared Visual C++ runtime and CPython 3.11. The extracted debugger loads the bundled [CPython runtime](https://docs.astral.sh/python-build-standalone/) and LLDB bindings from its own directory.

Windows builds require Git to apply the LLDB module path patch. Verification checks native PE machine types, starts the DAP adapter over stdio, loads the bundled Python bindings, maps an Android library directory to a Windows symbol directory and resolves a breakpoint in an Android shared library without a build ID.

### macOS debugger

Use Xcode 27.2 (27B52) with the macOS 27.2 SDK (26B118), CMake, Ninja, SWIG 4, GNU tar, coreutils and zstd. Select that Xcode with `DEVELOPER_DIR` if it is not your system default. Put the GNU tar and coreutils `gnubin` directories on `PATH`. The debugger targets macOS 12 or newer and includes the locked CPython 3.11 runtime and LLDB bindings. The standalone Python executable and LLDB use the same shared Python library. The archive does not include Apple's `debugserver`.

```sh
make build-lldb HOST=aarch64-macos
make verify-lldb HOST=aarch64-macos
```

Use `HOST=x86_64-macos` for Intel. When building or verifying the Intel package on Apple Silicon, Rosetta must already be installed. Verification checks the Mach-O architecture and code signatures, starts the DAP adapter over stdio, imports the relocated bindings from both LLDB and standalone Python, and resolves a source breakpoint in an Android ELF object.

### Android server

On Ubuntu 26.04 x86-64, install `build-essential cmake ninja-build python3 curl xz-utils patch` and extract [AOSStudio NDK r28c](https://github.com/aosstudio/ndk/releases/tag/v28.2.13676358-2) for Linux x86-64 with glibc. Set `ANDROID_NDK_HOME` to the directory containing `source.properties`. Build once per target ABI. The available targets are `x86_64`, `arm64-v8a`, `x86` and `armeabi-v7a`.

```sh
make build-android-server ANDROID_ABI=x86_64
make verify-android-server ANDROID_ABI=x86_64
```

The output is `out/dist/aosstudio-lldb-server-23.1.6-android-<abi>.tar.gz`. The server targets Android API 28 and links the C++ runtime statically. The archive check inspects the ELF architecture, Android loader, shared library dependencies and license notices. A live breakpoint test also needs a matching Android device or emulator and a debuggable app.

### JNI breakpoint check

Use the SDK debug sample `demo.jniapp` and its unstripped `libgreeting.so`. Check that the ELF build ID matches the copy in the APK. Start the sample once to load the library. Run the matching `lldb-server` as the app with `run-as`, attach to the sample PID and forward its local abstract socket over ADB. Connect `lldb-dap` with the forwarded `gdb-remote-port` on `127.0.0.1`.

Wait for the adapter's `initialized` event before loading symbols. When Android maps the library directly from the APK, check the mapping's file offset against the library's data offset in the ZIP. For this sample the first executable ELF segment starts at virtual address zero. Use the start of its matching mapping as the slide and run the following commands in the LLDB console with the actual path and address.

```text
target modules add /path/to/libgreeting.so
target modules load --file /path/to/libgreeting.so --slide 0xLOAD_ADDRESS
image lookup -n Java_demo_jniapp_MainActivity_greeting
```

Set a breakpoint on the `NewStringUTF` call in `greeting.cpp`. Resume execution and open another instance of the activity in the same process. Check the JNI stack frame, inspect the `env` argument, step over the call and disconnect with `terminateDebuggee` set to `false`. Confirm that the original PID is still running and detached, then remove the ADB forward.

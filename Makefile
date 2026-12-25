HOST ?= x86_64-linux-gnu
include locks/llvm.mk

BUILD_JOBS ?= 4
CLANG_FORMAT ?= clang-format-21
EDITOR_ASSET := aosstudio-clang-tools-$(LLVM_VERSION)-$(HOST).tar.gz

export LLVM_VERSION LLVM_COMMIT LLVM_SOURCE LLVM_SOURCE_URL LLVM_SHA256
export HOST LLVM_BINARY LLVM_BINARY_URL LLVM_BINARY_SHA256 EDITOR_ASSET
export MACOS_SDK MACOS_DEPLOYMENT_TARGET
export LLDB_PYTHON_ABI LLDB_PYTHON_BINARY LLDB_PYTHON_SHA256
export LLDB_PYTHON_MINOR
export LLDB_BOOTSTRAP LLDB_BOOTSTRAP_VERSION LLDB_BOOTSTRAP_SHA256
export SWIG_BINARY SWIG_SHA256

.PHONY: check fetch-editor build-editor package-editor verify-editor verify-editor-jni

check:
	shellcheck scripts/*.sh
	$(CLANG_FORMAT) --dry-run --Werror tests/*.cpp
	@printf '%s\n' "$$LLVM_COMMIT" | grep -Eq '^[0-9a-f]{40}$$'
	@printf '%s\n' "$$LLVM_SHA256" | grep -Eq '^[0-9a-f]{64}$$'
	@awk 'length($$1) != 64 || $$1 ~ /[^0-9a-f]/ || NF != 2 { exit 1 }' locks/*.sha256

fetch-editor: fetch-llvm
ifneq ($(filter %-linux-musl,$(HOST)),)
	mkdir -p "out/$(HOST)"
	while read -r hash name; do \
	    bash scripts/fetch.sh "$(HOST)/$$name" "https://dl-cdn.alpinelinux.org/alpine/v3.24/main/$${HOST%%-*}/$$name" "$$hash" || exit 1; \
	done < "locks/$(HOST).sha256"
else ifneq ($(LLVM_BINARY),)
	bash scripts/fetch.sh "$(LLVM_BINARY)" "$(LLVM_BINARY_URL)" "$(LLVM_BINARY_SHA256)"
endif

build-editor: fetch-editor
	bash scripts/package-editor.sh

package-editor:
	bash scripts/package-editor.sh

verify-editor:
	bash scripts/verify-editor.sh

verify-editor-jni:
	bash scripts/verify-editor.sh "$(JNI_APP)"

ANDROID_ABI ?= x86_64
LLVM_TREE := $(abspath out/source-$(LLVM_SHA256))
ifeq ($(ANDROID_ABI),x86)
LLVM_TREE := $(LLVM_TREE)-$(shell sha256sum patches/android-x86-ptrace.patch | cut -d' ' -f1)
endif
export ANDROID_ABI LLVM_TREE
ifneq ($(filter %-windows,$(HOST)),)
export LLDB_PATCH := patches/windows-lldb-module-paths.patch
export LLDB_PATCH_ID := $(shell sha256sum $(LLDB_PATCH) | cut -c1-12)
LLDB_BUILD ?= $(abspath out/wlldb-$(firstword $(subst -, ,$(HOST)))-$(LLDB_PATCH_ID))
else
LLDB_BUILD ?= $(abspath out/lldb/$(HOST)/build)
endif
SERVER_BUILD ?= $(abspath out/lldb/android-$(ANDROID_ABI)/build)
LLDB_ASSET := aosstudio-lldb-$(LLVM_VERSION)-$(HOST).tar.gz
SERVER_ASSET := aosstudio-lldb-server-$(LLVM_VERSION)-android-$(ANDROID_ABI).tar.gz
export LLDB_BUILD SERVER_BUILD LLDB_ASSET SERVER_ASSET BUILD_JOBS

.PHONY: fetch-llvm fetch-lldb build-lldb package-lldb build-android-server package-android-server verify-lldb

ifneq ($(filter %-macos,$(HOST)),)
.PHONY: check-macos-toolchain
build-editor package-editor build-lldb package-lldb: check-macos-toolchain

check-macos-toolchain:
	@actual=$$(xcodebuild -version) && \
	    test "$$actual" = "$$(printf 'Xcode %s\nBuild version %s' '$(MACOS_XCODE_VERSION)' '$(MACOS_XCODE_BUILD)')" || \
	    { printf 'Select Xcode %s (%s), got:\n%s\n' '$(MACOS_XCODE_VERSION)' '$(MACOS_XCODE_BUILD)' "$$actual" >&2; exit 1; }
	@test "$$(xcrun --sdk $(MACOS_SDK) --show-sdk-build-version)" = '$(MACOS_SDK_BUILD)' || \
	    { printf 'Expected SDK %s (%s)\n' '$(MACOS_SDK)' '$(MACOS_SDK_BUILD)' >&2; exit 1; }
endif

fetch-llvm:
	bash scripts/fetch.sh "$(LLVM_SOURCE)" "$(LLVM_SOURCE_URL)" "$(LLVM_SHA256)"

fetch-lldb: fetch-llvm
ifneq ($(filter %-macos,$(HOST)),)
	bash scripts/fetch.sh "$(LLDB_PYTHON_BINARY)" "$(LLDB_PYTHON_URL)" "$(LLDB_PYTHON_SHA256)"
else ifneq ($(filter %-windows,$(HOST)),)
	bash scripts/fetch.sh "$(LLDB_BOOTSTRAP)" "$(LLDB_BOOTSTRAP_URL)" "$(LLDB_BOOTSTRAP_SHA256)"
	bash scripts/fetch.sh "$(LLDB_PYTHON_BINARY)" "$(LLDB_PYTHON_URL)" "$(LLDB_PYTHON_SHA256)"
	bash scripts/fetch.sh "$(SWIG_BINARY)" "$(SWIG_URL)" "$(SWIG_SHA256)"
else ifeq ($(filter %-linux-gnu,$(HOST)),)
	@test "$(HOST)" = x86_64-linux-musl || test "$(HOST)" = aarch64-linux-musl
else
	mkdir -p "out/lldb/$(HOST)"
	while read -r hash name; do \
	    case $$name in \
	        libpython*) pool=p/python3.13 ;; \
	        libxml2_*) pool=libx/libxml2 ;; \
	        *) pool=l/llvm-toolchain-21 ;; \
	    esac; \
	    bash scripts/fetch.sh "lldb/$(HOST)/$$name" "https://deb.debian.org/debian/pool/main/$$pool/$$name" "$$hash" || exit 1; \
	done < "locks/lldb-$(HOST).sha256"
endif

build-lldb: fetch-lldb
ifneq ($(filter %-macos,$(HOST)),)
	bash scripts/build-lldb-macos.sh
else ifneq ($(filter %-windows,$(HOST)),)
	powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File scripts/build-lldb-windows.ps1 -BuildDirectory "$$(cygpath -am "$$LLDB_BUILD")"
else ifneq ($(filter %-linux-musl,$(HOST)),)
	bash scripts/extract-llvm.sh
	bash scripts/build-lldb-musl.sh
endif
	bash scripts/package-lldb.sh host

package-lldb:
	bash scripts/package-lldb.sh host

build-android-server: fetch-llvm
	bash scripts/extract-llvm.sh
	bash scripts/build-android-server.sh
	bash scripts/package-lldb.sh server

package-android-server:
	bash scripts/package-lldb.sh server

verify-lldb:
	bash scripts/verify-lldb.sh

.PHONY: verify-android-server
verify-android-server:
	bash scripts/verify-android-server.sh

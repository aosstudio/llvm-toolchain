HOST ?= x86_64-linux-gnu
include locks/llvm.mk

BUILD_JOBS ?= 4
CLANG_FORMAT ?= clang-format-21
LLVM_ASSET := aosstudio-llvm-$(LLVM_VERSION)-linux-x86_64.tar.gz
EDITOR_ASSET := aosstudio-clang-tools-$(LLVM_VERSION)-$(HOST).tar.gz

export LLVM_VERSION LLVM_COMMIT LLVM_SOURCE LLVM_SOURCE_URL LLVM_SHA256 LLVM_ASSET
export HOST LLVM_BINARY LLVM_BINARY_URL LLVM_BINARY_SHA256 EDITOR_ASSET

.PHONY: check build verify fetch-editor build-editor package-editor verify-editor verify-editor-jni

check:
	shellcheck scripts/*.sh
	$(CLANG_FORMAT) --dry-run --Werror tests/*.cpp
	@printf '%s\n' "$$LLVM_COMMIT" | grep -Eq '^[0-9a-f]{40}$$'
	@printf '%s\n' "$$LLVM_SHA256" | grep -Eq '^[0-9a-f]{64}$$'
	@awk 'length($$1) != 64 || $$1 ~ /[^0-9a-f]/ || NF != 2 { exit 1 }' locks/*.sha256

build:
	bash scripts/build-linux.sh "$(BUILD_JOBS)"

verify:
	bash scripts/verify-linux.sh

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
export ANDROID_ABI LLVM_TREE
LLDB_BUILD ?= $(abspath out/lldb/$(HOST)/build)
SERVER_BUILD ?= $(abspath out/lldb/android-$(ANDROID_ABI)/build)
LLDB_ASSET := aosstudio-lldb-$(LLVM_VERSION)-$(HOST).tar.gz
SERVER_ASSET := aosstudio-lldb-server-$(LLVM_VERSION)-android-$(ANDROID_ABI).tar.gz
export LLDB_BUILD SERVER_BUILD LLDB_ASSET SERVER_ASSET BUILD_JOBS

.PHONY: fetch-llvm fetch-lldb build-lldb package-lldb build-android-server package-android-server verify-lldb

fetch-llvm:
	bash scripts/fetch.sh "$(LLVM_SOURCE)" "$(LLVM_SOURCE_URL)" "$(LLVM_SHA256)"

fetch-lldb: fetch-llvm
ifeq ($(filter %-linux-gnu,$(HOST)),)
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
ifneq ($(filter %-linux-musl,$(HOST)),)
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

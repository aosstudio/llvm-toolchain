LLVM_VERSION := 23.1.6
LLVM_COMMIT := 5b10d2d74929eae78912771222c9855af97496f4
LLVM_SOURCE := llvm-project-$(LLVM_VERSION).src.tar.xz
LLVM_SOURCE_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_SOURCE)
LLVM_SHA256 := d3b86ab29cfb4445a6652e5c2642ccc75e04e38084dde3701d323320f35a31da
MACOS_XCODE_VERSION := 27.2
MACOS_XCODE_BUILD := 27B52
MACOS_SDK := macosx27.2
MACOS_SDK_BUILD := 26B118
MACOS_DEPLOYMENT_TARGET := 12.0
ifeq ($(HOST),aarch64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-ARM64.tar.xz
LLVM_BINARY_SHA256 := e9daa167da28b9e31d30046f05f98e3e7da3647cdbe1c1863e8b223c07ccf291
LLDB_PYTHON_SHA256 := b3ef66d04de423f7d220ce347ade0a7b7fb87bb0b3a558df17c6e08ac5dcab72
else ifeq ($(HOST),x86_64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-X64.tar.xz
LLVM_BINARY_SHA256 := bd4d1c434ff69ef06d19e7934c04708da677e5f2eb51f5bcf052ab91818f0094
LLDB_PYTHON_SHA256 := 7a2881c52b5e32cdf73351a6ae1b3ff582df06ad247aba712bb01604c96ae37f
else ifeq ($(HOST),aarch64-macos)
LLDB_PYTHON_SHA256 := dd1d40444b71242bf037443cea988be9a0414fc8dd536333396e7082119c9f99
else ifeq ($(HOST),x86_64-macos)
LLDB_PYTHON_SHA256 := 3ab223b41b7b359a834981a3a1378e3f70667f5590c4c3eb5121e113beaa5dac
else ifeq ($(HOST),x86_64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-x86_64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := 16af05919cf36958dfb4ddaa4fc4d9d4ff577f5daeb76bc112ea49cd8ced82b2
LLDB_PYTHON_SHA256 := 66b85fe2c3bd196eb5ac83a2a7bdfebb0170a44c863f2b68341e21827f531306
else ifeq ($(HOST),aarch64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-aarch64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := fa5a25df6a1405fdfb9942f4d5cc73bfc3b8b31cfd43ee2fbd43bd2e3168be01
LLDB_PYTHON_SHA256 := 1bdc6825b237cb935c5935749e776616b8c9e3d13dd5caf036df04680e358c43
else ifeq ($(filter x86_64-linux-musl aarch64-linux-musl,$(HOST)),)
$(error Unsupported editor host $(HOST))
endif
LLVM_BINARY_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_BINARY)
ifneq ($(LLDB_PYTHON_SHA256),)
LLDB_PYTHON_VERSION := $(if $(filter %-linux-gnu,$(HOST)),3.14.11,3.11.18)
LLDB_PYTHON_RELEASE := 20261211
LLDB_PYTHON_MINOR := $(basename $(LLDB_PYTHON_VERSION))
LLDB_PYTHON_ABI := $(subst .,,$(LLDB_PYTHON_MINOR))
LLDB_PYTHON_ARCH := $(firstword $(subst -, ,$(HOST)))
ifneq ($(filter %-macos,$(HOST)),)
LLDB_PYTHON_BINARY := cpython-$(LLDB_PYTHON_VERSION)+$(LLDB_PYTHON_RELEASE)-$(LLDB_PYTHON_ARCH)-apple-darwin-pgo+lto-full.tar.zst
else ifneq ($(filter %-linux-gnu,$(HOST)),)
LLDB_PYTHON_BINARY := cpython-$(LLDB_PYTHON_VERSION)+$(LLDB_PYTHON_RELEASE)-$(LLDB_PYTHON_ARCH)-unknown-linux-gnu-pgo+lto-full.tar.zst
else
LLDB_PYTHON_BINARY := cpython-$(LLDB_PYTHON_VERSION)+$(LLDB_PYTHON_RELEASE)-$(LLDB_PYTHON_ARCH)-pc-windows-msvc-pgo-full.tar.zst
SWIG_BINARY := swigwin-4.1.1.zip
SWIG_URL := https://downloads.sourceforge.net/project/swig/swigwin/swigwin-4.1.1/$(SWIG_BINARY)
SWIG_SHA256 := 2ec3107e24606db535d77ef3dbf246dc6eccbf1d5c868dce365d7f7fb19a1a51
endif
LLDB_PYTHON_URL := https://github.com/astral-sh/python-build-standalone/releases/download/$(LLDB_PYTHON_RELEASE)/$(LLDB_PYTHON_BINARY)
endif

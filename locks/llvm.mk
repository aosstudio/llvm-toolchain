LLVM_VERSION := 21.1.8
LLVM_COMMIT := 2078da43e25a4623cab2d0d60decddf709aaea28
LLVM_SOURCE := llvm-project-$(LLVM_VERSION).src.tar.xz
LLVM_SOURCE_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_SOURCE)
LLVM_SHA256 := 4633a23617fa31a3ea51242586ea7fb1da7140e426bd62fc164261fe036aa142
MACOS_XCODE_VERSION := 27.2
MACOS_XCODE_BUILD := 27B52
MACOS_SDK := macosx27.2
MACOS_SDK_BUILD := 26B118
ifeq ($(HOST),aarch64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-ARM64.tar.xz
LLVM_BINARY_SHA256 := 65ce0b329514e5643407db2d02a5bd34bf33d159055dafa82825c8385bd01993
else ifeq ($(HOST),x86_64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-X64.tar.xz
LLVM_BINARY_SHA256 := b3b7f2801d15d50736acea3c73982994d025b01c2f035b91ae3b49d1b575732b
else ifeq ($(HOST),aarch64-macos)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-macOS-ARM64.tar.xz
LLVM_BINARY_SHA256 := b95bdd32a33a81ee4d40363aaeb26728a26783fcef26a4d80f65457433ea4669
LLDB_PYTHON_SHA256 := dd1d40444b71242bf037443cea988be9a0414fc8dd536333396e7082119c9f99
else ifeq ($(HOST),x86_64-macos)
LLDB_PYTHON_SHA256 := 3ab223b41b7b359a834981a3a1378e3f70667f5590c4c3eb5121e113beaa5dac
else ifeq ($(HOST),x86_64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-x86_64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := 749d22f565fcd5718dbed06512572d0e5353b502c03fe1f7f17ee8b8aca21a47
LLDB_BOOTSTRAP_SHA256 := 3e54d03209f260e806a303304766ce1c8451b931f846fbfb94938416c632eac0
LLDB_PYTHON_SHA256 := 66b85fe2c3bd196eb5ac83a2a7bdfebb0170a44c863f2b68341e21827f531306
else ifeq ($(HOST),aarch64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-aarch64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := f214b1226d8de005b5f691dd29d9dfea2b49e22d0de445429916173dbb626f7f
LLDB_BOOTSTRAP_SHA256 := 68c706884a3f12f1946affcb70f1b35563324a35c0a1c4b8daf1d50f2cb8fd9c
LLDB_PYTHON_SHA256 := 1bdc6825b237cb935c5935749e776616b8c9e3d13dd5caf036df04680e358c43
else ifeq ($(filter x86_64-linux-musl aarch64-linux-musl,$(HOST)),)
$(error Unsupported editor host $(HOST))
endif
LLVM_BINARY_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_BINARY)
ifneq ($(LLDB_PYTHON_SHA256),)
LLDB_PYTHON_VERSION := 3.11.18
LLDB_PYTHON_RELEASE := 20261211
LLDB_PYTHON_MINOR := $(basename $(LLDB_PYTHON_VERSION))
LLDB_PYTHON_ABI := $(subst .,,$(LLDB_PYTHON_MINOR))
LLDB_PYTHON_ARCH := $(firstword $(subst -, ,$(HOST)))
ifneq ($(filter %-macos,$(HOST)),)
LLDB_PYTHON_BINARY := cpython-$(LLDB_PYTHON_VERSION)+$(LLDB_PYTHON_RELEASE)-$(LLDB_PYTHON_ARCH)-apple-darwin-pgo+lto-full.tar.zst
else
LLDB_BOOTSTRAP_VERSION := 23.1.7
LLDB_BOOTSTRAP := clang+llvm-$(LLDB_BOOTSTRAP_VERSION)-$(LLDB_PYTHON_ARCH)-pc-windows-msvc.tar.xz
LLDB_BOOTSTRAP_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLDB_BOOTSTRAP_VERSION)/$(LLDB_BOOTSTRAP)
LLDB_PYTHON_BINARY := cpython-$(LLDB_PYTHON_VERSION)+$(LLDB_PYTHON_RELEASE)-$(LLDB_PYTHON_ARCH)-pc-windows-msvc-pgo-full.tar.zst
SWIG_BINARY := swigwin-4.1.1.zip
SWIG_URL := https://downloads.sourceforge.net/project/swig/swigwin/swigwin-4.1.1/$(SWIG_BINARY)
SWIG_SHA256 := 2ec3107e24606db535d77ef3dbf246dc6eccbf1d5c868dce365d7f7fb19a1a51
endif
LLDB_PYTHON_URL := https://github.com/astral-sh/python-build-standalone/releases/download/$(LLDB_PYTHON_RELEASE)/$(LLDB_PYTHON_BINARY)
endif

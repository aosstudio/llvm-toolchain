LLVM_VERSION := 21.1.8
LLVM_COMMIT := 2078da43e25a4623cab2d0d60decddf709aaea28
LLVM_SOURCE := llvm-project-$(LLVM_VERSION).src.tar.xz
LLVM_SOURCE_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_SOURCE)
LLVM_SHA256 := 4633a23617fa31a3ea51242586ea7fb1da7140e426bd62fc164261fe036aa142
ifeq ($(HOST),aarch64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-ARM64.tar.xz
LLVM_BINARY_SHA256 := 65ce0b329514e5643407db2d02a5bd34bf33d159055dafa82825c8385bd01993
else ifeq ($(HOST),x86_64-linux-gnu)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-Linux-X64.tar.xz
LLVM_BINARY_SHA256 := b3b7f2801d15d50736acea3c73982994d025b01c2f035b91ae3b49d1b575732b
else ifeq ($(HOST),aarch64-macos)
LLVM_BINARY := LLVM-$(LLVM_VERSION)-macOS-ARM64.tar.xz
LLVM_BINARY_SHA256 := b95bdd32a33a81ee4d40363aaeb26728a26783fcef26a4d80f65457433ea4669
else ifeq ($(HOST),x86_64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-x86_64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := 749d22f565fcd5718dbed06512572d0e5353b502c03fe1f7f17ee8b8aca21a47
else ifeq ($(HOST),aarch64-windows)
LLVM_BINARY := clang+llvm-$(LLVM_VERSION)-aarch64-pc-windows-msvc.tar.xz
LLVM_BINARY_SHA256 := f214b1226d8de005b5f691dd29d9dfea2b49e22d0de445429916173dbb626f7f
else ifeq ($(filter x86_64-linux-musl aarch64-linux-musl x86_64-macos,$(HOST)),)
$(error Unsupported editor host $(HOST))
endif
LLVM_BINARY_URL := https://github.com/llvm/llvm-project/releases/download/llvmorg-$(LLVM_VERSION)/$(LLVM_BINARY)

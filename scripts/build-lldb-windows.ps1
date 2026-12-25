param([Parameter(Mandatory)][string]$BuildDirectory)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$env:PYTHONDONTWRITEBYTECODE = '1'

function Expand-Input($Archive, $Sha256, $Destination, $Strip, $Members, $Patch) {
    if ((Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ne $Sha256) {
        throw "Input SHA-256 mismatch for $Archive"
    }
    if (Test-Path -LiteralPath $Destination) { return }

    $stage = "$Destination.$PID"
    New-Item -ItemType Directory -Path $stage | Out-Null
    try {
        & "$env:SystemRoot\System32\tar.exe" -xf $Archive "--strip-components=$Strip" -C $stage @Members
        if ($LASTEXITCODE) { throw "Extraction failed for $Archive" }
        if ($Patch) {
            & git.exe apply --no-index "--directory=$stage" $Patch
            if ($LASTEXITCODE) { throw "Failed to apply $Patch" }
        }
        Move-Item -LiteralPath $stage -Destination $Destination
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
}

$arch = switch ($env:HOST) {
    'x86_64-windows' { 'x64' }
    'aarch64-windows' { 'arm64' }
    default { throw "Unsupported LLDB host $env:HOST" }
}

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products '*' -version '[18.0,19.0)' -property installationPath
if (!$vs) { throw 'Visual Studio 2026 C++ Build Tools are required' }
$developer = Join-Path $vs 'Common7\Tools\VsDevCmd.bat'
$command = 'call "{0}" -no_logo -arch={1} -host_arch={1} -winsdk=10.0.26100.0 >nul && set' -f $developer, $arch
$variables = & $env:ComSpec /d /c $command
if ($LASTEXITCODE) { throw 'Visual Studio environment setup failed' }
foreach ($line in $variables) {
    if ($line -match '^([^=]+)=(.*)$') {
        [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], 'Process')
    }
}
$machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
# The MSYS CMake interprets drive-letter paths as relative paths.
$env:Path = "$machinePath;$userPath;$env:Path"

$sourceName = $env:LLVM_SOURCE -replace '\.tar\.xz$', ''
$source = "out/wsrc-$($env:LLVM_SHA256.Substring(0, 12))-$env:LLDB_PATCH_ID"
$projects = 'llvm', 'clang', 'lldb', 'cmake', 'third-party'
Expand-Input "out/$env:LLVM_SOURCE" $env:LLVM_SHA256 $source 1 @(
    $projects | ForEach-Object { "$sourceName/$_" }
) $env:LLDB_PATCH
$source = Join-Path $PWD $source

$binaryName = $env:LLDB_BOOTSTRAP -replace '\.tar\.xz$', ''
$compiler = Join-Path $PWD "out\wclang-$($env:LLDB_BOOTSTRAP_SHA256.Substring(0, 12))"
$tools = 'clang.exe', 'clang-cl.exe', 'ld.lld.exe', 'lld-link.exe', 'llvm-lib.exe', 'llvm-rc.exe', 'llvm-mt.exe'
$resourceVersion = $env:LLDB_BOOTSTRAP_VERSION.Split('.')[0]
Expand-Input "out/$env:LLDB_BOOTSTRAP" $env:LLDB_BOOTSTRAP_SHA256 $compiler 1 @(
    $tools | ForEach-Object { "$binaryName/bin/$_" }
    "$binaryName/lib/clang/$resourceVersion/include"
)
$env:Path = "$compiler\bin;$env:Path"

$python = Join-Path $PWD "out\wpython-$($env:LLDB_PYTHON_SHA256.Substring(0, 12))"
Expand-Input "out/$env:LLDB_PYTHON_BINARY" $env:LLDB_PYTHON_SHA256 $python 2 @('python/install')
$swigName = $env:SWIG_BINARY -replace '\.zip$', ''
$swig = Join-Path $PWD "out\$swigName"
Expand-Input "out/$env:SWIG_BINARY" $env:SWIG_SHA256 $swig 1 @($swigName)

$source = $source.Replace('\', '/')
$compiler = $compiler.Replace('\', '/')
$python = $python.Replace('\', '/')
$swig = $swig.Replace('\', '/')
$flags = '/Brepro "/clang:-ffile-prefix-map={0}=."' -f $source
$options = @(
    '-DCMAKE_BUILD_TYPE=Release', '-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL',
    "-DCMAKE_C_COMPILER=$compiler/bin/clang-cl.exe", "-DCMAKE_CXX_COMPILER=$compiler/bin/clang-cl.exe",
    "-DCMAKE_LINKER=$compiler/bin/lld-link.exe", "-DCMAKE_AR=$compiler/bin/llvm-lib.exe",
    "-DCMAKE_RC_COMPILER=$compiler/bin/llvm-rc.exe", "-DCMAKE_MT=$compiler/bin/llvm-mt.exe",
    "-DCMAKE_C_FLAGS=$flags", "-DCMAKE_CXX_FLAGS=$flags",
    '-DCMAKE_EXE_LINKER_FLAGS=/Brepro', '-DCMAKE_SHARED_LINKER_FLAGS=/Brepro',
    '-DLLVM_ENABLE_PROJECTS=clang;lldb', '-DLLVM_TARGETS_TO_BUILD=AArch64;ARM;X86;RISCV',
    '-DLLVM_INCLUDE_TESTS=OFF', '-DLLVM_INCLUDE_EXAMPLES=OFF', '-DLLVM_INCLUDE_BENCHMARKS=OFF',
    '-DLLVM_APPEND_VC_REV=OFF', '-DLLVM_ENABLE_ZLIB=OFF', '-DLLVM_ENABLE_ZSTD=OFF',
    '-DLLVM_PARALLEL_LINK_JOBS=1', '-DLLVM_ENABLE_DIA_SDK=OFF', '-DLLDB_INCLUDE_TESTS=OFF',
    '-DLLDB_ENABLE_LIBXML2=OFF', '-DLLDB_ENABLE_LZMA=OFF', '-DLLDB_ENABLE_CURSES=OFF',
    '-DLLDB_ENABLE_PYTHON=ON', '-DLLDB_EMBED_PYTHON_HOME=OFF',
    '-DLLDB_PYTHON_RELATIVE_PATH=lib/site-packages',
    "-DPython3_ROOT_DIR=$python", "-DPython3_EXECUTABLE=$python/python.exe",
    '-DPython3_FIND_REGISTRY=NEVER', "-DSWIG_EXECUTABLE=$swig/swig.exe"
)
# The debugger and adapter must share the CRT's file-descriptor table.
# https://github.com/llvm/llvm-project/issues/193971
& cmake.exe -G Ninja -S "$source/llvm" -B $BuildDirectory @options
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& cmake.exe --build $BuildDirectory --parallel $env:BUILD_JOBS --target lldb lldb-dap lldb-argdumper lldb-python clang-resource-headers
if ($LASTEXITCODE) { exit $LASTEXITCODE }

$crt = Join-Path $env:VCToolsRedistDir "$arch\Microsoft.VC145.CRT"
Copy-Item -Path "$crt\msvcp140*.dll", "$crt\vcruntime140*.dll" -Destination "$BuildDirectory/bin"

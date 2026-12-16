"""Verify that an IDE can start and stop the packaged LLDB adapter."""

import asyncio
import json
import subprocess
import sys
from pathlib import Path
from struct import unpack
from typing import Any, cast


async def request(
    adapter: asyncio.subprocess.Process,
    sequence: int,
    command: str,
    **arguments: object,
) -> dict[str, Any]:
    assert adapter.stdin is not None and adapter.stdout is not None
    payload = json.dumps(
        {
            "seq": sequence,
            "type": "request",
            "command": command,
            "arguments": arguments,
        }
    ).encode()
    adapter.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload)
    await adapter.stdin.drain()
    while True:
        header = await adapter.stdout.readuntil(b"\r\n\r\n")
        (length,) = (
            int(line.split(b":", 1)[1])
            for line in header.splitlines()
            if line.lower().startswith(b"content-length:")
        )
        message = json.loads(await adapter.stdout.readexactly(length))
        if message.get("request_seq") == sequence:
            if not message["success"]:
                raise RuntimeError(message)
            return cast("dict[str, Any]", message.get("body", {}))


async def check_adapter(executable: Path) -> None:
    adapter = await asyncio.create_subprocess_exec(
        str(executable),
        stdin=asyncio.subprocess.PIPE,
        stdout=asyncio.subprocess.PIPE,
        cwd=executable.parent.parent,
    )
    try:
        capabilities = await request(
            adapter,
            1,
            "initialize",
            adapterID="lldb",
            linesStartAt1=True,
            columnsStartAt1=True,
            pathFormat="path",
        )
        assert capabilities["supportsConfigurationDoneRequest"]
        await request(adapter, 2, "disconnect", terminateDebuggee=False)
        assert adapter.stdin is not None
        adapter.stdin.close()
        assert await adapter.wait() == 0
    finally:
        if adapter.returncode is None:
            adapter.kill()
            await adapter.wait()


def main(directory: Path, host: str) -> None:
    suffix = ".exe" if host.endswith("-windows") else ""
    if suffix:
        # Windows on ARM can also run x64 executables, so execution alone is insufficient.
        machine = {"aarch64-windows": 0xAA64, "x86_64-windows": 0x8664}[host]
        for name in ("lldb.exe", "lldb-dap.exe", "lldb-argdumper.exe", "liblldb.dll"):
            with (directory / name).open("rb") as binary:
                assert binary.read(2) == b"MZ", name
                binary.seek(0x3C)
                (pe_offset,) = unpack("<I", binary.read(4))
                binary.seek(pe_offset)
                assert binary.read(6) == b"PE\0\0" + machine.to_bytes(2, "little"), name

    arguments = ["two words", 'embedded "quotes"']
    dumped = subprocess.run(
        [directory / f"lldb-argdumper{suffix}", *arguments],
        check=True,
        capture_output=True,
        timeout=10,
    )
    assert json.loads(dumped.stdout) == {"arguments": arguments}
    asyncio.run(asyncio.wait_for(check_adapter(directory / f"lldb-dap{suffix}"), 30))
    print(f"LLDB DAP initialize and disconnect passed on {host}")


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(), sys.argv[2])

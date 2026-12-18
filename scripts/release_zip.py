"""Deterministic single-disk ZIP32 with maximum libdeflate compression."""
import ctypes as ffi
import struct
from concurrent.futures import ThreadPoolExecutor
from zipfile import ZIP_DEFLATED
from zlib import crc32

lib = ffi.CDLL("libdeflate.so.0")
allocate = lib.libdeflate_alloc_compressor
allocate.argtypes = [ffi.c_int]
allocate.restype = ffi.c_void_p
free = lib.libdeflate_free_compressor
free.argtypes = [ffi.c_void_p]
free.restype = None
bound = lib.libdeflate_deflate_compress_bound
bound.argtypes = [ffi.c_void_p, ffi.c_size_t]
bound.restype = ffi.c_size_t
compress = lib.libdeflate_deflate_compress
compress.argtypes = [ffi.c_void_p, ffi.c_char_p, ffi.c_size_t, ffi.c_void_p, ffi.c_size_t]
compress.restype = ffi.c_size_t


def deflate(raw):
    handle = allocate(12)
    if not handle:
        raise MemoryError("Could not allocate a DEFLATE compressor")
    try:
        dst = ffi.create_string_buffer(bound(handle, len(raw)))
        n = compress(handle, raw, len(raw), dst, len(dst))
        if not n:
            raise ValueError("DEFLATE compression failed")
        return dst[:n]
    finally:
        free(handle)


def write_zip(dest, entries, read):
    """Write precompressed streams in input order. zipfile verifies the result."""
    def encode(entry):
        name, path = entry
        raw = read(path)
        return name.encode("ascii"), len(raw), crc32(raw), deflate(raw)

    if len(entries) >= 0xffff:
        raise ValueError("File count requires ZIP64")
    directory = []
    # Fixed DOS timestamp 1980-01-01 00:00 and Unix file permissions.
    with dest.open("wb") as out, ThreadPoolExecutor(max_workers=12) as workers:
        for name, size, checksum, data in workers.map(encode, entries, buffersize=32):
            if max(size, len(data), out.tell()) >= 0xffffffff:
                raise ValueError("Archive requires ZIP64")
            fields = struct.pack("<5H3I2H", 20, 0, ZIP_DEFLATED, 0, 33, checksum,
                                 len(data), size, len(name), 0)
            attrs = struct.pack("<3H2I", 0, 0, 0, 0o100644 << 16, out.tell())
            directory.append(b"PK\x01\x02\x14\x03" + fields + attrs + name)
            out.write(b"PK\x03\x04" + fields + name)
            out.write(data)
        start = out.tell()
        out.writelines(directory)
        if out.tell() >= 0xffffffff:
            raise ValueError("Archive requires ZIP64")
        out.write(struct.pack("<4s4H2IH", b"PK\x05\x06", 0, 0, len(directory),
                              len(directory), out.tell() - start, start, 0))

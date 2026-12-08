"""Check the staged libraries have decoding but no video encoding or muxing."""
import ctypes as C
import os
from pathlib import Path
import sys

root=Path(sys.argv[1]).resolve()
with os.add_dll_directory(str(root)):
    codec=C.CDLL(str(root/"avcodec-63.dll"))
    fmt=C.CDLL(str(root/"avformat-63.dll"))
    codec.av_codec_iterate.argtypes=[C.POINTER(C.c_void_p)]
    codec.av_codec_iterate.restype=C.c_void_p
    codec.av_codec_is_encoder.argtypes=[C.c_void_p]
    cursor=C.c_void_p()
    count=0
    while item:=codec.av_codec_iterate(C.byref(cursor)):
        if codec.av_codec_is_encoder(item):
            raise RuntimeError("Unexpected encoder in HDMI capture build")
        count+=1
    fmt.av_muxer_iterate.argtypes=[C.POINTER(C.c_void_p)]
    fmt.av_muxer_iterate.restype=C.c_void_p
    cursor=C.c_void_p()
    if fmt.av_muxer_iterate(C.byref(cursor)) or not count:
        raise RuntimeError("Unexpected capture codec configuration")
    print(f"{count} decoders, zero encoders and zero muxers")

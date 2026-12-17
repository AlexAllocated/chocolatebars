"""Encode a normal WoW BLP2 texture using Pillow's BC3 encoder."""
from io import BytesIO
import struct


def blp(path,image, *, encoder=None):
    if encoder:
        rgba=image.convert("RGBA")
        write_bc3(path,rgba,encoder(rgba))
        return
    # BLP2 BC3 uses the DDS DXT5 payload, a 148-byte header and a reserved palette.
    buf=BytesIO()
    image.convert('RGBA').save(buf,format='DDS',pixel_format='DXT5')
    dds=buf.getvalue()
    assert dds[84:88]==b'DXT5'
    pixels=dds[128:]
    write_bc3(path,image,pixels)


def write_bc3(path,image,pixels):
    assert len(pixels)==((image.width+3)//4)*((image.height+3)//4)*16
    data=b'BLP2'+struct.pack('<IBBBBII',1,2,8,7,0,*image.size)
    data+=struct.pack('<16I',1172,*([0]*15))+struct.pack('<16I',len(pixels),*([0]*15))
    path.write_bytes(data+bytes(1024)+pixels)

"""Produce a readable contact sheet of all the shipped native plates per locale."""
import argparse
from pathlib import Path
from functools import lru_cache
from struct import unpack_from
from zipfile import ZipFile

from PIL import Image, ImageDraw
from localized_wrappers import BRANDS, ROOT, R, SIZES, font, game_data


LANGUAGES = {"deDE":"Deutsch","esES":"Español (España)","esMX":"Español (Latinoamérica)",
             "frFR":"Français","itIT":"Italiano","koKR":"한국어","ptBR":"Português (Brasil)",
             "ruRU":"Русский","zhCN":"简体中文","zhTW":"繁體中文"}


def plate(path):
    data=path.read_bytes()
    # Pillow's native BC3 decoder reads the same blocks the game uploads.
    if data[:4]!=b"BLP2" or data[8:11]!=bytes((2,8,7)):
        raise ValueError(f"Unexpected proof texture {path}")
    size=unpack_from("<II",data,12)
    start=unpack_from("<I",data,20)[0]
    return Image.frombytes("RGBA",size,data[start:],"bcn",(3,"DXT5"))


@lru_cache(24)
def wrapper_paper(flavor):
    with Image.open(ROOT/"Media"/f"{flavor}PeelStockAnsi.tga") as stock:
        # Print onto the interior of the actual sleeve, inside its torn edges.
        w,h=(v//2 for v in stock.size)  # The stock atlas contains four snap states.
        return stock.crop((w//8,h//8,w*7//8,h*7//8)).convert("RGBA")


def printed_plate(atlas, cell, flavor, size):
    paper=wrapper_paper(flavor).resize(size,R)
    paper.alpha_composite(atlas.crop(cell).resize(size,R))
    return paper


def proof(folder,locale):
    flavors,cells=game_data(locale)
    full=cells["Full"]
    sheet=Image.new("RGB",(1640,1510),"#281f1c")
    pen=ImageDraw.Draw(sheet)
    heading="ChocolateBars  /  "+LANGUAGES[locale]
    pen.text((36,22),heading,font=font(locale,"sans",38),fill="#ffe2bd")
    for i,flavor in enumerate(BRANDS[locale]):
        x,y=30+(i%4)*399,90+(i//4)*233
        pen.rounded_rectangle((x,y,x+381,y+217),12,fill="#44332c")
        source=ROOT/"Media/Brands"/locale
        face=printed_plate(plate(source/f"{flavor}.blp"),full,flavor,(371,135))
        sheet.paste(face,(x+5,y+8),face)
        seal=plate(source/f"{flavor}Stamp.blp")
        seal.thumbnail((68,66),R)
        sheet.paste(seal,(x+12,y+145),seal)
        label=flavors[flavor][0]
        size=20
        while font(locale,"sans",size).getlength(label)>280:
            size-=1
        pen.text((x+88,y+177),label,anchor="lm",font=font(locale,"sans",size),fill="#e8c7a4")
    dest=folder/f"ChocolateBars-brands-{locale}.jpg"
    sheet.save(dest,quality=94,subsampling=0,optimize=True)
    return dest


def cut_sheet(folder, flavor):
    """One product, in every language and on every physical cut of paper."""
    cuts=("Full","Panorama","Wide","Banner","Half","Right","Refill","Kit","Thumb")
    widths=(257,274,276,279,119,119,172,194,78)
    sheet=Image.new("RGB",(sum(widths)+143,1368),"#2c2220")
    pen=ImageDraw.Draw(sheet)
    pen.text((18,10),flavor,font=font("enUS","sans",26),fill="#ffe4bc")
    x=114
    for ed,w in zip(cuts,widths):
        pen.text((x+w/2,56),ed,anchor="mm",font=font("enUS","sans",14),fill="#d9b899")
        x+=w
    for i,locale in enumerate(BRANDS):
        atlas=plate(ROOT/"Media/Brands"/locale/f"{flavor}.blp")
        cells=game_data(locale)[1]
        y=136+i*129
        pen.text((18,y),locale,font=font("enUS","sans",17),fill="#f4d3ad",anchor="lm")
        x=114
        for ed,w in zip(cuts,widths):
            sw,sh=SIZES[ed]
            scale=min((w-8)/sw,115/sh)
            size=(round(sw*scale),round(sh*scale))
            ink=printed_plate(atlas,cells[ed],flavor,size)
            sheet.paste(ink,(x+(w-size[0])//2,y-size[1]//2),ink)
            x+=w
    dest=folder/f"ChocolateBars-cuts-{flavor}.jpg"
    sheet.save(dest,quality=93,subsampling=0,optimize=True)
    return dest


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    folder=parser.parse_args().output
    folder.mkdir(parents=True,exist_ok=True)
    with ZipFile(folder/"ChocolateBars-all-localized-wrappers.zip","w") as archive:
        for locale in BRANDS:
            path=proof(folder,locale)
            archive.write(path,path.name)
    with ZipFile(folder/"ChocolateBars-all-wrapper-cuts.zip","w") as archive:
        for flavor in BRANDS["frFR"]:
            path=cut_sheet(folder,flavor)
            archive.write(path,path.name)
    print(f"{len(BRANDS)} language sheets and {len(BRANDS['frFR'])} flavor cut sheets.")

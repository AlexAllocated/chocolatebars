"""Produce a readable contact sheet of all the shipped native plates per locale."""
import argparse
from pathlib import Path
from zipfile import ZipFile

from PIL import Image, ImageDraw
from localized_wrappers import BRANDS, ROOT, R, font, game_data


LANGUAGES = {"deDE":"Deutsch","esES":"Español (España)","esMX":"Español (Latinoamérica)",
             "frFR":"Français","itIT":"Italiano","koKR":"한국어","ptBR":"Português (Brasil)",
             "ruRU":"Русский","zhCN":"简体中文","zhTW":"繁體中文"}


def plate(path):
    with Image.open(path) as image:
        return image.convert("RGBA")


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
        face=plate(source/f"{flavor}.blp").crop(full).resize((371,135),R)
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


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    folder=parser.parse_args().output
    folder.mkdir(parents=True,exist_ok=True)
    with ZipFile(folder/"ChocolateBars-all-localized-wrappers.zip","w") as archive:
        for locale in BRANDS:
            path=proof(folder,locale)
            archive.write(path,path.name)
    print(f"{len(BRANDS)} wrapper proof sheets.")

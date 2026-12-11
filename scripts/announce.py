"""Announce an accepted release using the same bot and English channel as QT."""
import hashlib
import json
import os
import re
import urllib.error
import urllib.request
from pathlib import Path

from curseforge_upload import NoRedirect, save

GUILD = "1553951084941156502"
CHANNEL = "1553981217039187978"
BOT = "890285739940671548"


def token():
    value = os.getenv("DISCORD_BOT_TOKEN")
    if not value:
        # QT uses the existing Bumblebee release bot on this workstation.
        envfile = Path.home() / "code/bumblebee/honeycomb/.env"
        if envfile.is_file():
            match = re.search(r"^\s*(?:export +)?DISCORD_BOT_TOKEN\s*=\s*(.+)$",envfile.read_text(),re.M)
            if match:
                value = match[1].strip().strip('"').strip("'")
    if not value:
        raise ValueError("Set DISCORD_BOT_TOKEN to the shared release bot credential.")
    return value


def request(path, body=None):
    req = urllib.request.Request("https://discord.com/api/v10"+path,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization":"Bot "+token(),"Content-Type":"application/json",
                 "User-Agent":"DiscordBot (https://github.com/AlexAllocated/chocolatebars, 1.0)"})
    try:
        with urllib.request.build_opener(NoRedirect()).open(req,timeout=30) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise ValueError("Discord request failed (HTTP "+str(error.code)+")") from None


def verify():
    channel = request("/channels/"+CHANNEL)
    if request("/users/@me")["id"]!=BOT or channel["guild_id"]!=GUILD or channel["name"]!="changelog":
        raise ValueError("Unexpected release bot or Discord channel.")


def announce(tag, notes, output):
    verify()
    marker="ChocolateBars "+tag[1:]
    url="https://github.com/AlexAllocated/chocolatebars/releases/tag/"+tag
    receipt=output/"discord.json"
    def matches(message):
        return message.get("author",{}).get("id")==BOT and any(e.get("title")==marker and e.get("url")==url for e in message.get("embeds",[]))
    if receipt.exists():
        mid=json.loads(receipt.read_text())["id"]
        if not matches(request("/channels/"+CHANNEL+"/messages/"+mid)):
            raise ValueError("Discord receipt does not match this release.")
        return mid
    for message in request("/channels/"+CHANNEL+"/messages?limit=100"):
        if matches(message):
            save(receipt,{"id":message["id"],"tag":tag}); return message["id"]
    intro=("If you play WoW by muscle memory, I made an action bar that looks like the keys under your hand. "
           "ChocolateBars is out for Retail and Forever. Drop a spell on F, hold Shift to see your next layer, "
           "and pick your favorite of the 24 chocolate flavors." if tag=="v1.0.0" else notes)
    embed={"title":marker,"url":url,"description":intro+"\n\n[Download the ZIP]("+url+")  |  "
           "[ChocolateBars on CurseForge](https://www.curseforge.com/wow/addons/chocolatebars)","color":0x8A4841}
    if tag=="v1.0.0":
        embed["image"]={"url":"https://media.forgecdn.net/attachments/2375/580/6-chocolatebars-flavor-collection-gif.gif"}
    message=request("/channels/"+CHANNEL+"/messages",{"embeds":[embed],"allowed_mentions":{"parse":[]},
        "nonce":hashlib.sha256(url.encode()).hexdigest()[:24],"enforce_nonce":True})
    if not matches(message): raise ValueError("Discord did not confirm the release announcement.")
    save(receipt,{"id":message["id"],"tag":tag})
    return message["id"]

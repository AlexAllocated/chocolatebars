"""Publish the packaged patch notes to each ChocolateBars changelog channel."""
from datetime import datetime, timezone
import hashlib
import release_film
import json
import math
import os
from pathlib import Path
import re
import time
import urllib.error
import urllib.request
from zipfile import ZipFile

from curseforge_upload import NoRedirect, save
from localized_notes import LOCALES, verify as verify_notes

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


EXPECTED_BOT_ID = "890285739940671548"
EXPECTED_GUILD_ID = "1582112123973009568"
CHANNEL_CONFIG = "discord_channels.json"
LOCALIZED_LUA = "LocalizedReleaseNotes.lua"
LOCALE_CHANNEL_NAMES = {
    "enUS": "changelog",
    "deDE": "änderungsprotokoll",
    "frFR": "journal-des-modifications",
    "esES": "registro-de-cambios",
    "esMX": "registro-de-cambios-latam",
    "ptBR": "registro-de-alterações",
    "ruRU": "журнал-изменений",
    "itIT": "registro-modifiche",
    "koKR": "변경-내역",
    "zhCN": "更新日志",
    "zhTW": "更新日誌",
}
DEFAULT_REPOSITORY = "AlexAllocated/chocolatebars"
DISCORD_API = "https://discord.com/api/v10"
MAX_HISTORY_PAGES = 20
MAX_MESSAGES = 100
MAX_ATTEMPTS = 5
MAX_RETRY_DELAY = 60
MAX_RESPONSE_BYTES = 2 * 1024 * 1024
VIEW_CHANNEL, SEND_MESSAGES, EMBED_LINKS, ATTACH_FILES, READ_HISTORY = 1 << 10, 1 << 11, 1 << 14, 1 << 15, 1 << 16
REQUIRED_PERMISSIONS = VIEW_CHANNEL | SEND_MESSAGES | EMBED_LINKS | ATTACH_FILES | READ_HISTORY


class ChangelogError(ValueError):
    pass


class APIHTTPError(ChangelogError):
    def __init__(self, method, status):
        self.status = status
        super().__init__("API " + method + " failed with HTTP " + str(status))


def fetch(method, url, headers, body):
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        response = urllib.request.build_opener(NoRedirect).open(request, timeout=30)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        data = response.read(MAX_RESPONSE_BYTES + 1)
        if len(data) > MAX_RESPONSE_BYTES:
            raise ChangelogError("API response exceeds the size limit")
        return response.code, dict(response.headers.items()), data


class API:
    def __init__(self, credential, *, transport=fetch, sleep=time.sleep, clock=time.monotonic):
        self.token, self.transport, self.sleep, self.clock = credential, transport, sleep, clock

    def request(self, path, method="GET", payload=None, *, files=None):
        if not path.startswith("/") or path.startswith("//"):
            raise ChangelogError("invalid Discord API path")
        headers = {"Authorization": "Bot " + self.token, "User-Agent": "ChocolateBars-release-notes",
                   "Accept": "application/json"}
        body = None
        if payload is not None:
            headers["Content-Type"] = "application/json"
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        if files:
            if method != "POST" or not payload or not re.fullmatch(r"/channels/[0-9]+/messages", path):
                raise ChangelogError("attachments require a Discord message POST")
            headers["Content-Type"], body = release_film.movie_form(body, files)
        deadline = self.clock() + 120
        for attempt in range(MAX_ATTEMPTS):
            if self.clock() >= deadline:
                raise ChangelogError("API retry time window exhausted; inspect history before retrying")
            try:
                status, response_headers, raw = self.transport(method, DISCORD_API + path, headers, body)
            except (OSError, urllib.error.URLError):
                # Ambiguous POST results are safe to retry only with a stable nonce.
                if method != "GET" and not (payload and payload.get("enforce_nonce") and payload.get("nonce")):
                    raise ChangelogError("API transport failed; refusing an unsafe retry") from None
                if attempt == MAX_ATTEMPTS - 1:
                    raise ChangelogError("API transport exhausted retries") from None
                self.sleep(min(2 ** attempt, max(0, deadline - self.clock())))
                continue
            try:
                data = json.loads(raw) if raw else None
            except (ValueError, UnicodeError):
                data = None
            if 200 <= status < 300:
                if status == 204 and method == "DELETE":
                    return {}
                if data is None:
                    raise ChangelogError("API returned no readable JSON")
                return data
            if status != 429 and not 500 <= status < 600:
                # Do not echo response bodies or request headers containing secrets.
                raise APIHTTPError(method, status)
            if status >= 500 and method != "GET" and not (payload and payload.get("enforce_nonce") and payload.get("nonce")):
                raise ChangelogError("ambiguous API write failed; refusing an unsafe retry")
            if attempt == MAX_ATTEMPTS - 1:
                raise ChangelogError("API retry limit reached (HTTP " + str(status) + ")")
            delay = 2 ** attempt
            if status == 429:
                retry_after = data.get("retry_after") if isinstance(data, dict) else None
                retry_after = retry_after if retry_after is not None else next(
                    (value for key, value in response_headers.items() if key.lower() == "retry-after"), None)
                try:
                    delay = float(retry_after)
                except (TypeError, ValueError):
                    raise ChangelogError("rate limit response has no valid retry delay") from None
                if not math.isfinite(delay) or not 0 <= delay <= MAX_RETRY_DELAY:
                    raise ChangelogError("rate limit delay exceeds the bounded retry window")
            if self.clock() + delay >= deadline:
                raise ChangelogError("API retry time window exhausted; inspect history before retrying")
            self.sleep(max(0.1, delay))
        raise ChangelogError("API retry limit reached")


def canonical_locale(locale):
    if locale not in LOCALE_CHANNEL_NAMES:
        raise ChangelogError("unsupported changelog locale")
    return locale


def load_channel_config(root):
    config = json.loads((root / CHANNEL_CONFIG).read_text(encoding="utf-8"))
    if (not isinstance(config, dict) or set(config) != {"guild_id", "bot_id", "channels"}
            or config["guild_id"] != EXPECTED_GUILD_ID or config["bot_id"] != EXPECTED_BOT_ID
            or not isinstance(config["channels"], dict) or set(config["channels"]) != set(LOCALE_CHANNEL_NAMES)):
        raise ChangelogError("invalid localized Discord guild/bot/channel configuration")
    ids = set()
    for locale, name in LOCALE_CHANNEL_NAMES.items():
        entry = config["channels"][locale]
        if not isinstance(entry, dict) or set(entry) != {"id", "name"} or entry["name"] != name:
            raise ChangelogError("channel name does not match the locale allowlist")
        identifier = entry["id"]
        snowflake(identifier)
        if identifier in ids:
            raise ChangelogError("localized Discord channels must have distinct IDs")
        ids.add(identifier)
    return config


def text_length(value):
    # Conservative UTF-16 accounting also keeps astral Unicode within limits.
    return len(value.encode("utf-16-le")) // 2


def embed_length(embed):
    return sum(text_length(embed.get(key, "")) for key in ("title", "description")) + text_length(
        embed.get("footer", {}).get("text", "")) + text_length(embed.get("author", {}).get("name", ""))


def release_key(repository, tag, locale="enUS"):
    locale = canonical_locale(locale)
    key = "ChocolateBars release " + repository + "@" + tag
    return key if locale == "enUS" else key + " [" + locale + "]"


def build_messages(notes, repository, tag, locale="enUS"):
    if tag != "v" + notes["version"]:
        raise ChangelogError("tag and notes version differ")
    if notes["welcome"] == "" and notes["sections"] == []:
        return []
    url = "https://github.com/" + repository + "/releases/tag/" + tag
    embeds = [{"title": "ChocolateBars " + tag, "description": notes["welcome"]}]
    for section in notes["sections"]:
        description = ""
        for item in section["items"]:
            bullet = "- " + item
            combined = description + ("\n" if description else "") + bullet
            if text_length(combined) > 4096:
                embeds.append({"title": section["title"], "description": description})
                description = bullet
            else:
                description = combined
        embeds.append({"title": section["title"], "description": description})
    # Reserve the longest possible footer before packing. No item is truncated
    # or split, and no release URL occurs twice within the same message.
    digest = hashlib.sha256(json.dumps(notes, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()[:16]
    key = release_key(repository, tag, locale)
    reserve = text_length(key + " | part 100/100 | " + digest)
    groups, current = [], []
    for embed in embeds:
        if (not embed["description"] or text_length(embed["description"]) > 4096
                or text_length(embed.get("title", "")) > 256
                or text_length(embed.get("author", {}).get("name", "")) > 256):
            raise ChangelogError("a canonical note cannot fit within an embed")
        if current and (len(current) == 10 or sum(map(embed_length, current)) + embed_length(embed) + reserve > 6000):
            groups.append(current)
            current = []
        current.append(embed)
    if current:
        groups.append(current)
    if len(groups) > MAX_MESSAGES:
        raise ChangelogError("release notes exceed the message limit")
    messages = []
    for index, group in enumerate(groups, 1):
        marker = key + " | part " + str(index) + "/" + str(len(groups)) + " | " + digest
        if group[0].get("title"):
            group[0]["url"] = url
        else:
            group[0]["author"]["url"] = url
        group[-1]["footer"] = {"text": marker}
        if sum(map(embed_length, group)) > 6000:
            raise ChangelogError("release message exceeds Discord's text budget")
        nonce = hashlib.sha256((key + "|" + str(index)).encode("utf-8")).hexdigest()[:24]
        messages.append({"embeds": group, "allowed_mentions": {"parse": [], "users": [], "roles": [], "replied_user": False},
                         "nonce": nonce, "enforce_nonce": True})
    return messages


def snowflake(value):
    if not isinstance(value, str) or not re.fullmatch(r"[1-9][0-9]{16,19}", value):
        raise ChangelogError("invalid Discord ID")
    return value


def permissions(guild, member, channel):
    roles = {role["id"]: int(role["permissions"]) for role in guild["roles"]}
    role_ids = set(member["roles"])
    value = roles[EXPECTED_GUILD_ID]
    for role_id in role_ids:
        value |= roles[role_id]
    if guild.get("owner_id") == EXPECTED_BOT_ID or value & (1 << 3):
        return REQUIRED_PERMISSIONS
    overwrites = channel["permission_overwrites"]
    for overwrite in overwrites:
        if overwrite["type"] == 0 and overwrite["id"] == EXPECTED_GUILD_ID:
            value = (value & ~int(overwrite["deny"])) | int(overwrite["allow"])
    allow = deny = 0
    for overwrite in overwrites:
        if overwrite["type"] == 0 and overwrite["id"] in role_ids:
            allow |= int(overwrite["allow"])
            deny |= int(overwrite["deny"])
    value = (value & ~deny) | allow
    for overwrite in overwrites:
        if overwrite["type"] == 1 and overwrite["id"] == EXPECTED_BOT_ID:
            value = (value & ~int(overwrite["deny"])) | int(overwrite["allow"])
    return value


def verify_access(api, channel_id, locale="enUS"):
    locale = canonical_locale(locale)
    snowflake(channel_id)
    user = api.request("/users/@me")
    if user.get("id") != EXPECTED_BOT_ID or user.get("bot") is not True:
        raise ChangelogError("token does not belong to the expected Bumblebee bot")
    channel = api.request("/channels/" + channel_id)
    if channel.get("id") != channel_id or channel.get("guild_id") != EXPECTED_GUILD_ID:
        raise ChangelogError("changelog channel belongs to the wrong guild")
    if channel.get("name") != LOCALE_CHANNEL_NAMES[locale] or channel.get("type") not in (0, 5):
        raise ChangelogError("destination must be the allowlisted guild text/announcement channel for " + locale)
    guild = api.request("/guilds/" + EXPECTED_GUILD_ID)
    member = api.request("/guilds/" + EXPECTED_GUILD_ID + "/members/" + EXPECTED_BOT_ID)
    if guild.get("id") != EXPECTED_GUILD_ID or member.get("user", {}).get("id") != EXPECTED_BOT_ID:
        raise ChangelogError("could not verify guild membership")
    timeout = member.get("communication_disabled_until")
    if member.get("pending") is True or (timeout and datetime.fromisoformat(timeout.replace("Z", "+00:00")) > datetime.now(timezone.utc)):
        raise ChangelogError("bot membership is pending or timed out")
    try:
        effective = permissions(guild, member, channel)
    except (KeyError, TypeError, ValueError):
        raise ChangelogError("could not determine bot channel permissions") from None
    if effective & REQUIRED_PERMISSIONS != REQUIRED_PERMISSIONS:
        raise ChangelogError("bot needs View Channel, Send Messages, Embed Links, Attach Files and Read Message History")
    return channel


def read_history(api, channel_id, max_pages=MAX_HISTORY_PAGES):
    messages, before = [], None
    for _ in range(max_pages):
        path = "/channels/" + channel_id + "/messages?limit=100" + ("&before=" + before if before else "")
        batch = api.request(path)
        if not isinstance(batch, list) or len(batch) > 100:
            raise ChangelogError("invalid Discord history page")
        previous = int(before) if before else None
        for message in batch:
            identifier = int(snowflake(message.get("id")))
            if message.get("channel_id") != channel_id or (previous is not None and identifier >= previous):
                raise ChangelogError("Discord history did not advance in this channel")
            previous = identifier
        messages.extend(batch)
        if len(batch) < 100:
            return messages
        before = batch[-1]["id"]
    raise ChangelogError("Discord history scan limit reached; refusing to risk duplicate posts")


def posted_markers(history, planned, repository, tag, locale="enUS"):
    expected = {message["embeds"][-1]["footer"]["text"] for message in planned}
    found = set()
    prefix = release_key(repository, tag, locale) + " | "
    for message in history:
        author = message.get("author", {})
        if author.get("id") != EXPECTED_BOT_ID or author.get("bot") is not True or message.get("webhook_id"):
            continue
        for embed in message.get("embeds", []):
            marker = embed.get("footer", {}).get("text", "")
            if marker.startswith(prefix):
                if marker not in expected:
                    raise ChangelogError("existing release markers differ from the canonical notes; inspect before retrying")
                found.add(marker)
    return found



def prepare(root, archive, tag, markdown):
    notes = verify_notes(root, tag[1:], markdown)
    with ZipFile(archive) as packaged:
        if packaged.read("chocolatebars/" + LOCALIZED_LUA) != (root / LOCALIZED_LUA).read_bytes():
            raise ChangelogError("packaged and announced translations differ")
    config = load_channel_config(root)
    api = API(token())
    plans = {}
    for locale in LOCALES:
        channel_id = config["channels"][locale]["id"]
        verify_access(api, channel_id, locale)
        plans[locale] = (channel_id, build_messages(notes[locale], DEFAULT_REPOSITORY, tag, locale))
    return api, plans


def announce(api, plans, tag, output, *, root):
    receipts = {}
    targets = {locale: channel for locale, (channel, _) in plans.items()}
    histories = {locale: read_history(api, channel) for locale, channel in targets.items()}
    markers = {locale: posted_markers(histories[locale], payloads, DEFAULT_REPOSITORY, tag, locale)
               for locale, (_, payloads) in plans.items()}
    movies = release_film.post_discord_movies(root, tag, "ChocolateBars", api, EXPECTED_BOT_ID,
                                             targets, histories, {k for k, v in markers.items() if v})
    for locale, (channel_id, payloads) in plans.items():
        history, found = histories[locale], markers[locale]
        ids = []
        for payload in payloads:
            marker = payload["embeds"][-1]["footer"]["text"]
            if marker in found:
                message = next(m for m in history if marker in posted_markers([m], payloads, DEFAULT_REPOSITORY, tag, locale))
            else:
                message = api.request("/channels/" + channel_id + "/messages", "POST", payload)
            if message.get("channel_id") != channel_id or marker not in posted_markers([message], payloads, DEFAULT_REPOSITORY, tag, locale):
                raise ChangelogError("Discord did not confirm " + locale)
            ids.append(snowflake(message["id"]))
        receipts[locale] = {"channel": channel_id, "messages": ids}
        if locale in movies:
            receipts[locale]["film"] = movies[locale]
        save(output / "discord.json", {"tag": tag, "guild": EXPECTED_GUILD_ID, "locales": receipts})
        print(f"{locale}: https://discord.com/channels/{EXPECTED_GUILD_ID}/{channel_id}/{ids[0]}", flush=True)

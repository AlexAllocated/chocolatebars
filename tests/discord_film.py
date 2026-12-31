"""Exercise the whole localized announcement without opening any network connections."""
from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import announce


class FilmOrdering(unittest.TestCase):
    def test_interrupted_delivery(self):
        channels = {lang:str(1555000000000000000+i) for i,lang in enumerate(announce.LOCALES)}
        notes = {"version":"1.2.0", "welcome":"Hello", "sections":[]}
        plans = {lang:(ch, announce.build_messages(notes,announce.DEFAULT_REPOSITORY,"v1.2.0",lang))
                 for lang,ch in channels.items()}
        history = {ch:[] for ch in channels.values()}
        writes = []

        def transport(method, url, headers, body):
            channel, path = url.split("/channels/")[1].split("/",1)
            messages = history[channel]
            if method == "GET":
                result = messages if "?" in path else messages[0]
            else:
                if headers["Content-Type"].startswith("multipart/"):
                    self.assertIn(b"Content-Type: video/mp4",body)
                    self.assertIn(b"ftyp-test",body)
                    result = json.loads(body.split(b"\r\n\r\n",1)[1].split(b"\r\n",1)[0])
                    result["attachments"][0]["size"] = len(b"ftyp-test")
                    writes.append("video")
                else:
                    result = json.loads(body)
                    writes.append("notes")
                result.update(id=str(1556000000000000000+len(writes)), channel_id=channel,
                              author={"bot":True,"id":announce.EXPECTED_BOT_ID})
                messages.insert(0,result)
                if len(writes)==4:
                    raise announce.ChangelogError("lost confirmation")
            return 200,{},json.dumps(result).encode()

        api = announce.API("test",transport=transport)
        with TemporaryDirectory() as tmp, redirect_stdout(StringIO()), \
                patch.object(announce.release_film,"discord_movie",return_value=b"ftyp-test"):
            def submit():
                announce.announce(api,plans,"v1.2.0",Path(tmp),root=ROOT)
            with self.assertRaisesRegex(announce.ChangelogError,"lost confirmation"):
                submit()
            self.assertEqual(writes,["video"]*4)
            submit()
            submit()
            self.assertEqual(writes,["video"]*11+["notes"]*11)
            receipts = json.loads((Path(tmp)/"discord.json").read_text())["locales"]
            for lang,channel in channels.items():
                self.assertEqual(receipts[lang]["film"],history[channel][1]["id"])


if __name__ == "__main__":
    unittest.main()

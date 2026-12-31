"""Validate the tagged snapshot, publish the installable ZIP, then announce it."""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

import announce
import release_film
import bump_version
import curseforge_upload as cf
import validate_release
from deploy import DEFAULT_REPOSITORY, TIP_REVIEW, check_origin, check_tip_review, git, job_lock, release_tag


def gh(root, *args):
    return subprocess.check_output(["gh",*args],cwd=root,text=True).strip()


def prepare(args):
    root=args.root.resolve()
    if args.repository != DEFAULT_REPOSITORY:
        raise ValueError("Select the ChocolateBars repository.")
    check_origin(root,args.repository)
    if git(root,"status","--porcelain"):
        raise ValueError("Commit the release candidate first.")
    if args.bump:
        if not args.check:
            raise ValueError("Use deploy.py to prepare a version bump.")
        version,_,log=bump_version.plan(args.bump,args.channel,args.reuse_notes)
        tag="v"+version
    else:
        tag=release_tag(args.tag)
        toc=(root/"chocolatebars.toc").read_text()
        if not re.search(r"^## Version: "+re.escape(tag[1:])+r"$",toc,re.M):
            raise ValueError("Version and release tag differ.")
        if git(root,"rev-parse",tag+"^{commit}")!=git(root,"rev-parse","HEAD"):
            raise ValueError("Release tag does not point at this checkout.")
        release_film.check(root, tag)
        release_film.discord_movie(root, tag)
        log=(root/"CHANGELOG.md").read_text()
    match=re.search(r"^## "+re.escape(tag[1:])+r"\s*\n(.*?)(?=^## |\Z)",log,re.S|re.M)
    if not match or not match[1].strip():
        raise ValueError("Missing reviewed notes in CHANGELOG.md.")
    return root,tag,match[1].strip()


def publish_github(root, tag, branch, notes_file, archive, digest):
    repo=DEFAULT_REPOSITORY
    commit=git(root,"rev-parse","HEAD")
    remote=git(root,"ls-remote","origin","refs/tags/"+tag,"refs/tags/"+tag+"^{}")
    if remote:
        remote_refs=dict((ref,sha) for sha,ref in (row.split() for row in remote.splitlines()))
        if remote_refs.get("refs/tags/"+tag)!=git(root,"rev-parse",tag):
            raise ValueError("A different release tag already exists on GitHub.")
    else:
        subprocess.run(["git","-c","credential.helper=","-c","credential.helper=!gh auth git-credential",
                        "push","--atomic","origin",commit+":refs/heads/"+branch,"refs/tags/"+tag],cwd=root,check=True)
    release_id=gh(root,"api","--paginate","repos/"+repo+"/releases?per_page=100",
                  "--jq",'.[] | select(.tag_name == "'+tag+'") | .id')
    if not release_id:
        # A new draft may take a moment to appear in the paginated release list.
        # Its creation response already identifies the draft for all later stages.
        body={"tag_name":tag,"target_commitish":commit,"draft":True,
              "name":"ChocolateBars "+tag[1:],"body":notes_file.read_text()}
        result=subprocess.run(["gh","api","--method","POST","repos/"+repo+"/releases",
                               "--input","-","--jq",".id"],cwd=root,input=json.dumps(body),
                              text=True,capture_output=True,check=True)
        release_id=result.stdout.strip()
    if not release_id.isdecimal():
        raise ValueError("Could not resolve the unique GitHub release.")
    def release():
        return json.loads(gh(root,"api","repos/"+repo+"/releases/"+release_id))
    data=release()
    if not any(asset["name"]==archive.name for asset in data["assets"]):
        subprocess.run(["gh","release","upload",tag,archive,"--repo",repo],cwd=root,check=True)
    data=release()
    asset=next(a for a in data["assets"] if a["name"]==archive.name)
    if asset.get("digest")!="sha256:"+digest or asset["size"]!=archive.stat().st_size:
        raise ValueError("GitHub release asset does not match the verified local ZIP.")
    if data["draft"]:
        gh(root,"api","--method","PATCH","repos/"+repo+"/releases/"+str(data["id"]),"-F","draft=false",
           "-F","prerelease="+("true" if "-" in tag else "false"),"--jq",".html_url")
    published=release()
    if published["draft"]: raise ValueError("GitHub release is still a draft.")
    asset=next(a for a in published["assets"] if a["name"]==archive.name)
    print("Published "+asset["browser_download_url"],flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--repository",default=DEFAULT_REPOSITORY)
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--tag"); group.add_argument("--bump",choices=("major","minor","patch"))
    parser.add_argument("--channel",default="stable"); parser.add_argument("--reuse-notes",action="store_true")
    parser.add_argument("--check",action="store_true"); parser.add_argument("--python",default=sys.executable)
    parser.add_argument("--lua51",default="lua5.1"); parser.add_argument("--branch",default="main")
    parser.add_argument("--tip-review", **TIP_REVIEW)
    args=parser.parse_args()
    check_tip_review(args)
    root,tag,notes=prepare(args)
    announce.verify_notes(root, tag[1:], notes)
    if args.check: return
    commit=git(root,"rev-parse","HEAD")
    output=root/".local/releases"/tag
    output.mkdir(parents=True,exist_ok=True)
    with job_lock(output.parent/".publish.lock"):
        receipt=output/"validation.json"
        expected={"schema":1,"commit":commit,"passed":True,
                  "runner_sha256":hashlib.sha256((root/"scripts/validate_release.py").read_bytes()).hexdigest()}
        if not receipt.exists() or json.loads(receipt.read_text())!=expected:
            validate_release.validate(root,args.lua51)
            cf.save(receipt,expected)
        subprocess.run([args.python,"scripts/package.py"],cwd=root,check=True)
        archive=root/"dist"/("ChocolateBars-"+tag[1:]+".zip")
        digest=hashlib.sha256(archive.read_bytes()).hexdigest()
        toc=(root/"chocolatebars.toc").read_text()
        if not re.search(r"^## X-Curse-Project-ID: "+str(cf.PROJECT)+r"$",toc,re.M):
            raise ValueError("CurseForge project ID mismatch.")
        interfaces=re.search(r"^## Interface: (.+)$",toc,re.M)[1].split(", ")
        package={"archive":archive,"sha256":digest,"interfaces":interfaces,"flavor":"keyboard"}
        client=cf.Client(cf.token()); versions=client.versions(); cf.metadata(package,tag,notes,versions)
        api, plans = announce.prepare(root, archive, tag, notes)
        notes_file=output/"notes.md"; notes_file.write_text(notes+"\n")
        publish_github(root,tag,args.branch,notes_file,archive,digest)
        cf.publish([package],tag,commit,notes,output,client,versions)
        announce.announce(api, plans, tag, output, root=root)


if __name__=="__main__":
    try: main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit("Release stopped: "+str(error))

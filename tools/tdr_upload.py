#!/usr/bin/env python
"""Upload the record's files to a DRAFT dataset of the Texas Data Repository (Dataverse), by S3 direct upload.
It never publishes: that is done on the dataset's page.

  tools/tdr_upload.py --token-file F --pid doi:10.18738/T8/XXXXXX DIR [--replace] [--dry-run]

Every file of DIR that the dataset does not already hold with the same MD5 is uploaded: Dataverse hands out presigned
S3 URLs (one, or one per 1 GiB part for a large file), the bytes go straight to S3, then the file is registered in the
dataset with its MD5, which Dataverse checks.  A file of the same name with a different MD5 is reported and left alone,
or with --replace deleted from the draft and uploaded again.
The token (Dataverse API token) is read from the file and handed to curl in a header file, never on a command line.
"""
import argparse, hashlib, http.client, json, os, subprocess, sys, tempfile, time, urllib.parse

SERVER = "https://dataverse.tdl.org"
MIME = {".gz": "application/gzip", ".md": "text/markdown"}


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


class Dv:
    def __init__(self, token_file):
        token = open(token_file).read().strip()
        fd, self.header = tempfile.mkstemp(prefix="tdr_hdr_", dir=os.path.dirname(os.path.abspath(token_file)))
        os.write(fd, ("X-Dataverse-key: %s\n" % token).encode()); os.close(fd)

    def close(self):
        os.remove(self.header)

    def call(self, method, path, form=None, data=None):
        cmd = ["curl", "--silent", "--show-error", "--write-out", "\n%{http_code}", "-X", method, "-H", "@" + self.header]
        if form is not None:
            cmd += ["-F", "jsonData=" + json.dumps(form)]
        if data is not None:
            cmd += ["-H", "Content-Type: application/json", "--data-binary", json.dumps(data)]
        r = subprocess.run(cmd + [SERVER + path], capture_output=True)
        body, _, code = r.stdout.decode().rpartition("\n")
        if r.returncode or not code.startswith("2"):
            raise RuntimeError("TDR %s %s: curl %d, HTTP %s: %s %s" % (method, path[:80], r.returncode, code,
                                                                      r.stderr.decode()[-300:], body[-500:]))
        return json.loads(body) if body.strip().startswith("{") else body


class Slice:
    """a file-like view of bytes [start, start + n) of a file, read in chunks"""
    def __init__(self, f, start, n):
        self.f, self.left = f, n
        f.seek(start)

    def read(self, k=1 << 20):
        k = min(k, self.left)
        if k <= 0:
            return b""
        b = self.f.read(k); self.left -= len(b)
        return b


def s3_put(url, f, start, n, tag=False):
    """PUT bytes [start, start+n) of f to a presigned S3 URL; returns the ETag"""
    u = urllib.parse.urlsplit(url)
    for attempt in range(4):
        try:
            c = http.client.HTTPSConnection(u.netloc, timeout=600)
            headers = {"Content-Length": str(n)}
            if tag:
                headers["x-amz-tagging"] = "dv-state=temp"
            c.request("PUT", u.path + "?" + u.query, body=Slice(f, start, n), headers=headers)
            r = c.getresponse(); body = r.read()
            if r.status == 200:
                return r.getheader("ETag")
            err = "HTTP %d %s" % (r.status, body[:200])
        except OSError as e:
            err = str(e)
        print("    part failed (%s); retry %d in 30 s" % (err, attempt + 1), flush=True); time.sleep(30)
    raise RuntimeError("S3 upload failed: %s" % err)


def upload(dv, pid, path):
    size, name = os.path.getsize(path), os.path.basename(path)
    q = urllib.parse.quote(pid, safe=":/")
    u = dv.call("GET", "/api/datasets/:persistentId/uploadurls?persistentId=%s&size=%d" % (q, size))["data"]
    with open(path, "rb") as f:
        if "url" in u:                                   # one presigned PUT
            s3_put(u["url"], f, 0, size, tag=True)
        else:                                            # multipart
            ps, etags = u["partSize"], {}
            try:
                for k in sorted(u["urls"], key=int):
                    start = (int(k) - 1) * ps
                    print("    part %s/%d" % (k, len(u["urls"])), flush=True)
                    etags[k] = s3_put(u["urls"][k], f, start, min(ps, size - start))
                dv.call("PUT", u["complete"], data=etags)
            except Exception:
                dv.call("DELETE", u["abort"]); raise
    meta = {"storageIdentifier": u["storageIdentifier"], "fileName": name,
            "mimeType": MIME.get(os.path.splitext(name)[1], "application/octet-stream"),
            "checksum": {"@type": "MD5", "@value": md5(path)}}
    dv.call("POST", "/api/datasets/:persistentId/add?persistentId=%s" % q, form=meta)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir"); ap.add_argument("--token-file", required=True); ap.add_argument("--pid", required=True)
    ap.add_argument("--dry-run", action="store_true"); ap.add_argument("--replace", action="store_true")
    a = ap.parse_args()
    dv = Dv(a.token_file)
    try:
        q = urllib.parse.quote(a.pid, safe=":/")
        ds = dv.call("GET", "/api/datasets/:persistentId/?persistentId=%s" % q)["data"]["latestVersion"]
        if ds.get("versionState") != "DRAFT":
            sys.exit("TDR: the latest version is %s, not a draft" % ds.get("versionState"))
        have = {f["dataFile"]["filename"]: (f["dataFile"].get("md5") or f["dataFile"]["checksum"]["value"], f["dataFile"]["id"])
                for f in ds.get("files", [])}
        for name in sorted(os.listdir(a.dir)):
            p = os.path.join(a.dir, name)
            if not os.path.isfile(p) or name.endswith((".part", ".files")):
                continue
            if name in have:
                if have[name][0] == md5(p):
                    print("already there: %s" % name); continue
                if not a.replace:
                    print("DIFFERS from the draft's copy (not touched; --replace replaces it): %s" % name); continue
                print("%s the draft's copy of %s" % ("would replace" if a.dry_run else "replacing", name), flush=True)
                if not a.dry_run:
                    dv.call("DELETE", "/api/files/%d" % have[name][1])
            print("%s %s (%.2f GB)" % ("would upload" if a.dry_run else "uploading", name, os.path.getsize(p) / 1e9), flush=True)
            if not a.dry_run:
                t = time.time(); upload(dv, a.pid, p); print("    done in %.0f s" % (time.time() - t), flush=True)
    finally:
        dv.close()


if __name__ == "__main__":
    main()

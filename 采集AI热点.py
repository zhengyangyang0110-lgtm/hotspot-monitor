"""将 AIHOT 过去 24 小时精选合并到指定日报草稿，输出到新文件。"""
import argparse
import gzip
import json
import re
from datetime import datetime, timezone, timedelta
from pathlib import Path
from urllib.request import Request, urlopen

HOME_PAGE = "https://aihot.news/?page=1"
API = "https://aihot.news/api/v1/agent/latest"

def collect():
    req = Request(API, headers={"Accept-Encoding": "gzip"})
    with urlopen(req, timeout=20) as response:
        body = response.read()
        if response.headers.get("Content-Encoding") == "gzip":
            body = gzip.decompress(body)
    articles = []
    for block in re.split(r"(?m)^\d+\. ", body.decode())[1:]:
        headline = re.match(r"\[([^\n]+)\]\((https://aihot\.news/items/[\w-]+)\)", block)
        source = re.search(r"(?m)^\s*(.+?) · 发布于 (\d\d-\d\d \d\d:\d\d) ·", block)
        original = re.search(r"(?m)^\s*原文：(https?://\S+)", block)
        if headline and source:
            articles.append(dict(title=headline[1], url=headline[2], source=source[1],
                                 published=source[2], original=original[1] if original else ""))
    if not articles:
        raise ValueError("AIHOT 未返回可识别的精选条目")
    return articles

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    report = json.loads(args.input.read_text())
    entries = collect()
    old = report.get("aihot", {}).get("items", [])
    unique = {entry["url"]: entry for entry in old}
    unique.update({entry["url"]: entry for entry in entries})
    now = datetime.now(timezone(timedelta(hours=8))).isoformat(timespec="seconds")
    report["aihot"] = {"checked_at": now, "items": list(unique.values())}
    report["updated_at"] = now
    if not any(source["url"] == HOME_PAGE for source in report["sources"]):
        report["sources"].append(dict(label="AI热点资讯 · AIHOT", url=HOME_PAGE))
    with args.output.open("x", encoding="utf-8") as out:
        json.dump(report, out, ensure_ascii=False, indent=2)

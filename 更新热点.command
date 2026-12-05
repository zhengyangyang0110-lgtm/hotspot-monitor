#!/usr/bin/env python3
"""双击采集四个频道，重建本地工作台。"""
import fcntl
import json
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parent
SCRIPTS = ROOT / 'music-hotspot-workbench' / 'scripts'
sys.dont_write_bytecode = True
sys.path.insert(0, str(SCRIPTS))
import hotspots
import prepare
from 采集AI热点 import collect as collect_ai

HOT_URL = 'https://www.iesdouyin.com/web/api/v2/hotsearch/billboard/word/'


def douyin():
    data = json.loads(hotspots.download(HOT_URL, 'Mozilla/5.0'))
    rows = data['word_list']
    if data['status_code'] != 0 or not rows:
        raise ValueError('榜单未返回词条')
    return {'as_of': data['active_time'], 'items': [
        {'title': row['word'], 'rank': rank, 'heat': row['hot_value'],
         'url': 'https://www.douyin.com/search/' + quote(row['word'])}
        for rank, row in enumerate(rows, 1)]}


def update():
    now = datetime.now(hotspots.BEIJING)
    stamp = now.isoformat(timespec='seconds')
    archive = ROOT / '日报归档' / (now.date().isoformat() + '.json')
    old = json.loads(archive.read_text()) if archive.exists() else {}
    with ThreadPoolExecutor(max_workers=3) as pool:
        jobs = {'douyin': pool.submit(douyin), 'aihot': pool.submit(collect_ai)}
        raw = hotspots.collect(now, {}, {}, include_supporting=True)
        report = prepare.prepare(raw)
        for key, job in jobs.items():
            try:
                value = job.result()
                report[key] = {'checked_at': stamp, **(value if key == 'douyin' else {'items': value})}
            except (OSError, ValueError, KeyError, TypeError) as error:
                report[key] = {**old.get(key, {}), 'note': '本次采集失败：' + str(error)}
    report['sources'].extend([{'label': 'AIHOT 精选', 'url': 'https://aihot.news/'},
                              {'label': '抖音热榜快照', 'url': HOT_URL}])
    candidates = {}
    for key in ('weekly', 'daily'):
        source = raw['memes'][key]
        for row in source.get('entries', []):
            if now - timedelta(days=14) <= datetime.fromisoformat(row['date']) <= now:
                for name in row['candidates']:
                    candidates.setdefault(name, dict(title=name, url=row['url'], published=row['date'], source=source['name']))
    report['meme_candidates'] = list(candidates.values())
    if old:
        for key in ('topics', 'videos'):
            report[key] = old[key]
        if not report['music']['charts'] and old['music']['charts']:
            report['music'] = dict(old['music'], note='本轮采集失败，沿用当日已有音乐快照。')
        if any(raw['memes'][key]['status'] == 'unavailable' for key in ('weekly', 'daily')):
            for item in old.get('meme_candidates', []):
                candidates.setdefault(item['title'], item)
            report['meme_candidates'] = list(candidates.values())
    with tempfile.TemporaryDirectory() as temp:
        draft = Path(temp) / 'report.json'
        draft.write_text(json.dumps(report, ensure_ascii=False))
        subprocess.run([sys.executable, str(SCRIPTS / 'workbench.py'), 'publish',
                        '--workspace', str(ROOT), '--input', str(draft)], check=True)
        index = ROOT / '.index.html.tmp'
        try:
            index.write_bytes((ROOT / '热点监控工作台.html').read_bytes())
            index.replace(ROOT / 'index.html')
        finally:
            index.unlink(missing_ok=True)


if __name__ == '__main__':
    with (ROOT / '.refresh.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        update()

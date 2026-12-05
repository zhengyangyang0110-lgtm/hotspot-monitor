# 热点监控平台

[打开公开工作台](https://zhengyangyang0110-lgtm.github.io/hotspot-monitor/)

通过顶部标签切换 AI 热点、最近热梗、视频热点和音乐热点。右上角可以选择日报日期，各频道保留该期的来源和核验状态。

## 项目文件

| 内容 | 位置 |
| --- | --- |
| GitHub Pages 首页与可离线打开的工作台 | `index.html`、`热点监控工作台.html` |
| 四频道页面模板与外观设置 | `工作台模板.html`、`工作台风格.json` |
| 按日期保存的完整数据 | `日报归档/` |
| 四频道采集入口与 AIHOT 采集器 | `更新热点.command`、`采集AI热点.py` |
| 基础采集、日报整理与页面生成工具，以及配套技能说明、来源表和原始模板 | `music-hotspot-workbench/` |

## 更新与发布

在 macOS 或 Linux 上安装 Python 3.9 或更高版本。在仓库目录运行以下命令，会联网采集并更新当日归档和两个 HTML 入口。

```sh
python3 更新热点.command
```

只需从已有归档重建页面时，执行以下命令。

```sh
python3 music-hotspot-workbench/scripts/workbench.py rebuild --workspace .
cp 热点监控工作台.html index.html
```

维护者将更新后的归档和页面提交并推送到主分支后，GitHub Pages 会发布新版。

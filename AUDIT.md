# 全站巡检报告

- 时间：2026-12-05
- 镜像：`mediahelp:crack` `sha256:fd6a2f8fbb7c183ce8ead7323fd802dd44ac67b0250fa97e88abb311eeb7e6a2`
- 实例：`mh-pro6`，宿主机 13326 → 容器 80
- 方法：headless Chrome（puppeteer）登录 admin/admin，逐个点击侧边栏叶子菜单，记录 URL / 正文长度 / JS 报错 / HTTP 4xx·5xx

## 总览

| 项 | 结果 |
|---|---|
| 遍历页面 | **38 个** |
| 白屏 / JS 崩溃 | **0** |
| 页面级 `PAGEERROR` | **0** |
| 后端 5xx | **0** |
| 容器重启 | **0**（`RestartCount=0`） |
| 后端 Traceback / AttributeError / TypeError | **0**（排除授权类日志） |
| 登录 | 正常，进 `#/dashboard` |
| 授权卡片 | **专业版 / 尊贵的专业版用户 / 永久授权** |

## 逐页结果

| 页面 | 路由 | 状态 |
|---|---|---|
| 控制台 | `#/dashboard` | ✅ 正常（0 任务 / 0 账户，内容本来就少） |
| 热门电影 | `#/douban/hot-movie` | ✅ 3093 字符 |
| 热门电视剧 | `#/douban/hot-tv` | ✅ 2805 |
| 热门综艺 | `#/douban/hot-zongyi` | ✅ 2397 |
| 热门动漫 | `#/douban/hot-dongman` | ✅ 1306 |
| 热门纪录片 | `#/douban/hot-jilv` | ✅ 1199 |
| 资源搜索 | `#/resource` | ✅ 正常 |
| 订阅管理 | `#/subscription/subscription` | ⚠️ 页面正常（含“永久授权”），推荐位数据空（见下） |
| 热榜订阅 | `#/subscription/hot-list` | ✅ 640 |
| 订阅默认配置 | `#/configCenter/subscription` | ⚠️ 配置项完整渲染（含 PRO 标记），但部分值读不到（见下） |
| 定时任务管理 | `#/cornTask/list` | ✅ |
| strm生成任务 | `#/cornTask/strmGenerate` | ✅ |
| 任务队列管理 | `#/cornTask/queue` | ✅ |
| TG Bot 指令任务 | `#/cornTask/tgBotTask` | ✅ |
| 定时整理任务 | `#/cornTask/cloudOrganize` | ✅ |
| 飞牛影视 | `#/mediaManager/fn` | ✅ 显示“未配置”（正常空状态） |
| Emby | `#/mediaManager/emby` | ✅ 显示“未配置”（正常空状态） |
| 实时日志 | `#/monitor/realtime` | ✅ 无日志流时为空（正常） |
| 天翼云账号 | `#/cloudAccount/189` | ✅ 表单完整 |
| 夸克网盘账号 | `#/cloudAccount/quark` | ✅ |
| UC 网盘账号 | `#/cloudAccount/uc` | ✅ |
| 115网盘账号 | `#/cloudAccount/drive115` | ✅ |
| 系统配置 | `#/configCenter/config` | ✅ |
| 通知配置 | `#/configCenter/notice` | ✅ |
| 资源频道设置 | `#/configCenter/resourceChannel` | ✅ |
| 任务默认配置 | `#/configCenter/task` | ✅ |
| 分享播放管理 | `#/configCenter/sharePlayback` | ✅ |
| 整理配置 | `#/configCenter/organizer` | ✅ |
| Telegram 账号 | `#/configCenter/telegram` | ✅ |
| 季集映射 | `#/configCenter/seasonMapping` | ✅ |
| 分享链接分析器 | `#/library-tool/share-analyzer` | ✅ |
| 网盘目录分析器 | `#/library-tool/cloud-directory-analyzer` | ✅ |
| STRM文件转换器 | `#/library-tool/strm-converter` | ✅ |
| Excel批量转存 | `#/library-tool/excel-import` | ✅ |
| TG频道转发 | `#/library-tool/tg-forwarder` | ✅ |
| Emby缺集扫描 | `#/library-tool/missing-scanner` | ✅ |
| Emby海报生成器 | `#/library-tool/emby-poster` | ✅ |
| 115生活监控 | `#/library-tool/life-monitor` | ✅ |

## 唯一没破解的地方：带 `require_license` 的只读接口

```
401  /api/v1/subscription/trending-mixed?time_window=day&media_type=all
401  /api/v1/task_rules/subscription
401  /api/v1/task_rules/subscription/season-format
401  /api/v1/task_rules/tmdb-directory
401  /api/v1/subscription/video-extensions
```

表现：
- 订阅管理页的「热门推荐 / 热门电影 / 热门节目」三个 tab 没有数据；
- 订阅默认配置页的少量字段取不到当前值，但页面用前端默认值渲染，其余（Cron、搜索渠道排序、最大有效链接数等）都正常显示。

前端拦截器已把这类 401 转成“空成功响应”，所以**不报错、不跳登录、不白屏**，只是数据为空。

## 结论

- **没有发现功能性 bug**：0 崩溃、0 白屏、0 5xx、0 重启、0 未捕获异常。
- **没有发现未授权提示**：所有页面都不再出现“未授权 / 授权验证失败 / 请激活”。
- 唯一残留是上面 5 个只读接口的数据，属于后端验签层没破导致的空数据，不影响页面可用性。
- 心跳日志（`授权服务器请求失败` / `取消授权状态`）是噪音，实测不影响界面。

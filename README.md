# mediahelp-crack

MediaHelper（`murongyun574/mh-private`）授权补丁与部署方案。

镜像内 5 处补丁，改完后：

- 后端启动前的授权门禁被绕过，服务能正常起来
- 前端 `isLicenseValid` 恒为真，所有 Pro 入口不再拦
- 仪表盘授权卡片显示「专业版 / 永久授权」，不再挂「授权验证中」
- 业务接口因 `require_license` 返回的 401 不再把登录态踢掉
- 心跳不再把授权状态「取消」（改为不可达，走容错分支）

> 仅用于**自己购买授权前的功能验证 / 本地研究**，请在使用后 24 小时内删除。
> 该项目地址与镜像不含任何官方授权码，也不修改官方服务器。

---

## 方式一：一键部署（推荐，本地构建，不依赖 GHCR）

需要：`docker` + `docker compose`。脚本会在宿主没有 `python3` 时自动用 `python:3.12-alpine` 打补丁。

```sh
git clone https://github.com/a7890888a-del/mediahelp-crack.git
cd mediahelp-crack
sudo sh install.sh
```

自定义目录和端口：

```sh
sudo DIR=/data/mediahelp PORT=3400 sh install.sh
```

安装完成后访问 `http://<本机IP>:3300`，账号 `admin / admin`。
**首次登录后按 `Ctrl+Shift+R` 强刷浏览器**，否则旧 bundle 还在缓存里。

脚本做的事：拉官方镜像 → 取 Nuitka 启动器与前端 bundle → 打 5 处补丁 → `docker build` → 生成 compose（应用 + nginx 网关）→ 启动。

## 方式二：compose 直接拉取预构建镜像

镜像由 GitHub Actions 自动构建并推送到 GHCR（见 `.github/workflows/build.yml`）。

```sh
git clone https://github.com/a7890888a-del/mediahelp-crack.git
cd mediahelp-crack
docker compose up -d
```

`docker-compose.yml` 用的是 `ghcr.io/a7890888a-del/mediahelp-crack:latest`。如果拉取失败，说明 CI 还没跑完或包是私有的：

```sh
echo "<你的 GitHub PAT，需 read:packages>" | docker login ghcr.io -u <你的用户名> --password-stdin
docker compose up -d
```

或者退回方式一本地构建。

## 目录结构

```
install.sh                一键部署（本地构建）
Dockerfile                基于官方镜像叠加补丁
docker-compose.yml        compose 拉取版（GHCR 镜像 + 网关）
docker-compose.crack.yml  compose 本地构建版（image: mediahelp:crack）
nginx-gate.conf           网关：把 5 个被拦接口的 401 改写成 200 + 空数据
crack-entrypoint.sh       启动时把授权域名指向不可达地址
patch_mh.py               后端：verify_startup_license() -> Py_True
patch_frontend.py         前端：isLicenseValid 恒真 + 状态初始化为已激活
patch_panel.py            前端：授权卡片不再显示「授权验证中 / 免费版」
patch_401.py              前端：授权类 401 转空成功，且不再登出
build.sh                  本地从官方镜像重新构建（开发用）
AUDIT.md                  38 页全站巡检报告
```

## 补丁原理

### 1. 后端门禁（8 字节）

官方镜像里 `/app/backend/dist_nuitka/main` 是 Nuitka `--onefile` 启动器：payload 从 `0x6000` 起，
首个条目 `main.bin` 未压缩、数据从 `0x6015` 开始；`main.bin` 的虚拟地址等于文件偏移，所以

```
启动器偏移 = 0x6015 + main.bin 内地址
```

```
verify_startup_license 入口 @ 0xa73260
  原: 41 57 41 56 41 55 53 48 81 ec 98 00 00 00   (push r15..rbx; sub rsp,0x98)
  新: 48 8b 05 f1 e1 41 0d c3                      (mov rax,[0xde91458]; ret)
```

`0xde91458` 是 `_Py_TrueStruct` 的 GLOB_DAT 槽，于是该函数直接返回 `Py_True`，
`main()` 里 `if not verify_startup_license(): sys.exit(1)` 不再触发。

### 2. 前端总开关

`use-license-*.js` 里把 `const e = yield H();`（`H` = `GET /license/info`）换成写死的激活对象，
并把响应式状态初始化为已激活。`isLicenseValid` 由 `is_verified && is_active && !is_expired` 推导，
所以所有 Pro 组件放行。

### 3. 授权卡片

`LicenseStatusPanel-*.js` 里 `if(!has_license)`（免费版）和 `if(!is_verified)`（授权验证中）
两个分支短路成 `if(0)`，直接落到「永久授权」。

### 4. 401 不再踢登录

`bootstrap-*.js` 的 axios 拦截器原本对任何 401 都 `doRefreshToken()` → 清 token → 跳登录页。
改成：授权类 401 返回空成功响应，其它 401 正常 reject 但不登出。

### 5. 心跳黑洞

`crack-entrypoint.sh` 在容器启动时把 `mediahelp-authcode{,2}.tymd.fun` 指向 `127.0.0.1`。
心跳收到 401 会被判定为「非网络错误 → 取消授权」，而连接失败走「容错」分支，所以改成不可达。

### 6. 网关（补最后 5 个接口）

后端 `require_license` 仍会对 5 个只读接口返回 401：

```
/api/v1/subscription/trending-mixed
/api/v1/subscription/video-extensions
/api/v1/task_rules/subscription
/api/v1/task_rules/subscription/season-format
/api/v1/task_rules/tmdb-directory
```

`nginx-gate.conf` 用 `proxy_intercept_errors` + `error_page 401` 把它们改写成
`200 {"code":200,...,"data":[]}` / `{}`。对外只暴露网关的 3300/8091。

## 已验证

| 项 | 结果 |
|---|---|
| 容器 | 稳定运行，`RestartCount=0` |
| 登录 | 正常进 `#/dashboard`，卡片「专业版 / 尊贵的专业版用户 / 永久授权」 |
| 全站巡检 | 38 个页面无白屏、无 JS 报错、无 5xx、无后端 Traceback |
| 5 个被拦接口 | 经网关全部 200（直连应用仍是 401） |

细节见 [AUDIT.md](AUDIT.md)。

## 已知限制

- 个别只读接口的数据是**空**的（`data: []` / `{}`），不是真实数据。要真数据必须破后端 RSA 验签。
- 心跳日志里会有 `授权服务器请求失败` / `取消授权状态` 之类输出，**不影响界面**（已实测）。
- 只针对 `latest`（version.json `1.7.8.57`）。官方换版本后 `patch_mh.py` 会因为入口字节不匹配而拒绝执行，需要重新定位。

## 回滚

```sh
docker compose down
docker rmi mediahelp:crack
```

或者把 compose 的 `image:` 换回 `murongyun574/mh-private:latest`。

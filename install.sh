#!/bin/sh
# MediaHelper 一键部署脚本
#
#   sh install.sh                 # 默认装到 /opt/mediahelp，端口 3300
#   DIR=/data/mh PORT=3400 sh install.sh
#
# 做的事：
#   1. 拉官方镜像 murongyun574/mh-private:latest
#   2. 从镜像里取出 Nuitka 启动器和前端 bundle
#   3. 打 4+1 处补丁（后端门禁 / 前端口令 / 面板文案 / 401 拦截 / 心跳黑洞）
#   4. 构建 mediahelp:crack
#   5. 生成 compose（应用 + nginx 网关）并启动
set -eu

DIR="${DIR:-/opt/mediahelp}"
PORT="${PORT:-3300}"          # 应用（经网关）
PORT_STRM="${PORT_STRM:-8091}" # STRM 直连端口
IMAGE_OFFICIAL="${IMAGE_OFFICIAL:-murongyun574/mh-private:latest}"
IMAGE_LOCAL="${IMAGE_LOCAL:-mediahelp:crack}"
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"

say() { printf '\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

command -v docker >/dev/null 2>&1 || die "需要 docker"

mkdir -p "$DIR"
cd "$DIR"

say "1/5 拉取官方镜像 $IMAGE_OFFICIAL"
docker pull "$IMAGE_OFFICIAL"

say "2/5 从镜像提取启动器与前端 bundle"
cid=$(docker create "$IMAGE_OFFICIAL")
docker cp "$cid:/app/backend/dist_nuitka/main" ./main.orig
rm -rf ./dist-js
docker cp "$cid:/app/frontend/apps/web-antd/dist/js" ./dist-js
docker rm "$cid" >/dev/null

say "3/5 打补丁"
# 优先用宿主 python3；没有就用官方 python 镜像（不依赖宿主环境）
run_py() {
  if command -v python3 >/dev/null 2>&1; then
    python3 "$@"
  else
    docker run --rm -v "$DIR:/w" -w /w python:3.12-alpine python3 "$@"
  fi
}
cp "$SRC_DIR"/patch_*.py ./
run_py patch_mh.py ./main.orig ./main.patched
run_py patch_frontend.py "$(ls ./dist-js/use-license-*.js | head -1)" ./use-license.js
run_py patch_panel.py "$(ls ./dist-js/LicenseStatusPanel-*.js | head -1)" ./panel.js
run_py patch_401.py "$(ls ./dist-js/bootstrap-*.js | head -1)" ./bootstrap.js

# 让 Dockerfile 的 COPY 目标名与镜像里的真实文件名一致
JS_NAME=$(basename "$(ls ./dist-js/use-license-*.js | head -1)")
PANEL_NAME=$(basename "$(ls ./dist-js/LicenseStatusPanel-*.js | head -1)")
BOOT_NAME=$(basename "$(ls ./dist-js/bootstrap-*.js | head -1)")
cp "$SRC_DIR/Dockerfile" ./Dockerfile
sed -i "s#dist/js/use-license-[A-Za-z0-9_-]*\.js#dist/js/${JS_NAME}#g" ./Dockerfile
sed -i "s#dist/js/LicenseStatusPanel-[A-Za-z0-9_-]*\.js#dist/js/${PANEL_NAME}#g" ./Dockerfile
sed -i "s#dist/js/bootstrap-[A-Za-z0-9_-]*\.js#dist/js/${BOOT_NAME}#g" ./Dockerfile
cp "$SRC_DIR/crack-entrypoint.sh" ./crack-entrypoint.sh
chmod +x ./crack-entrypoint.sh

say "4/5 构建 $IMAGE_LOCAL"
docker build -t "$IMAGE_LOCAL" .

say "5/5 生成 compose 并启动"
cp "$SRC_DIR/nginx-gate.conf" ./nginx-gate.conf
mkdir -p db logs strm
cat > docker-compose.yml <<YAML
services:
  app:
    image: ${IMAGE_LOCAL}
    container_name: mediahelp
    restart: always
    expose: ["80", "8091"]
    environment:
      - TZ=Asia/Shanghai
      - LICENSE_CODE=fake
    volumes:
      - ./db:/app/backend/db
      - ./logs:/app/backend/logs
      - ./strm:/app/backend/strm

  gate:
    image: nginx:alpine
    container_name: mediahelp-gate
    restart: always
    depends_on: [app]
    ports:
      - ${PORT}:80
      - ${PORT_STRM}:8091
    volumes:
      - ./nginx-gate.conf:/etc/nginx/nginx.conf:ro
YAML

docker compose up -d 2>/dev/null || docker-compose up -d

printf '\n\033[1;32m部署完成\033[0m\n'
printf '  访问:   http://<本机IP>:%s   (admin / admin)\n' "$PORT"
printf '  目录:   %s\n' "$DIR"
printf '  日志:   docker logs -f mediahelp\n'
printf '  说明:   首次登录后强刷浏览器 (Ctrl+Shift+R)\n'

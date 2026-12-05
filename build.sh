#!/bin/sh
# Build mediahelp:crack from the official image.
# Needs docker + python3 on the machine that will host the container.
set -e
cd "$(dirname "$0")"

IMAGE="${IMAGE:-murongyun574/mh-private:latest}"
OUT="${OUT:-mediahelp:crack}"

echo "== 1/7 pull official image =="
docker pull "$IMAGE"

echo "== 2/7 extract payload from the image =="
cid=$(docker create "$IMAGE")
docker cp "$cid:/app/backend/dist_nuitka/main" ./main.orig
rm -rf ./dist-js
docker cp "$cid:/app/frontend/apps/web-antd/dist/js" ./dist-js
docker rm "$cid" >/dev/null

echo "== 3/7 patch backend gate =="
python3 patch_mh.py ./main.orig ./main.patched

echo "== 4/7 patch frontend license hook =="
SRC_JS=$(ls ./dist-js/use-license-*.js | head -1)
echo "found $SRC_JS"
python3 patch_frontend.py "$SRC_JS" ./use-license.js
sed -i "s#dist/js/use-license-[A-Za-z0-9_-]*\.js#dist/js/$(basename "$SRC_JS")#g" Dockerfile

echo "== 5/7 patch dashboard license card =="
SRC_PANEL=$(ls ./dist-js/LicenseStatusPanel-*.js | head -1)
echo "found $SRC_PANEL"
python3 patch_panel.py "$SRC_PANEL" ./panel.js
sed -i "s#dist/js/LicenseStatusPanel-[A-Za-z0-9_-]*\.js#dist/js/$(basename "$SRC_PANEL")#g" Dockerfile

echo "== 6/7 patch 401 interceptor (no logout on license 401) =="
SRC_BOOT=$(ls ./dist-js/bootstrap-*.js | head -1)
echo "found $SRC_BOOT"
python3 patch_401.py "$SRC_BOOT" ./bootstrap.js
sed -i "s#dist/js/bootstrap-[A-Za-z0-9_-]*\.js#dist/js/$(basename "$SRC_BOOT")#g" Dockerfile
grep -n "use-license\|LicenseStatusPanel\|bootstrap" Dockerfile

echo "== 7/7 build $OUT =="
docker build -t "$OUT" .

echo
echo "done. start it with:"
echo "  docker run -d --name mediahelp -p 3300:80 -p 8091:8091 \\"
echo "    -e TZ=Asia/Shanghai -e LICENSE_CODE=fake \\"
echo "    -v ./db:/app/backend/db -v ./logs:/app/backend/logs -v ./strm:/app/backend/strm \\"
echo "    $OUT"

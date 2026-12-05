#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Neutralise license-gated 401 responses in the axios interceptor.

File: /app/frontend/apps/web-antd/dist/js/bootstrap-<hash>.js

Two problems with `require_license` on the backend:
  * it answers 401 for license-gated APIs (e.g. /api/v1/subscription/trending-mixed)
  * the axios interceptor logs the user out on any 401 -> the "click Pro, get
    bounced to the login page" loop

Patch:
  * 401 with an "授权验证失败 / 授权验证异常" payload -> resolve with an empty
    successful response, so pages render "no data" instead of an error;
  * everything else keeps the original reject, but without the logout call.

Usage: python patch_401.py <bootstrap-*.js> [out]
"""
import sys

OLD = "if(!r||s.__isRetryRequest)throw yield t(),o;"
NEW = (
    "if(!r||s.__isRetryRequest){"
    'const _m=(i&&i.data&&i.data.message)||"";'
    'if(/授权验证失败|授权验证异常/.test(_m))'
    'return Promise.resolve({data:{code:200,message:"success",data:[]},'
    "status:200,statusText:\"OK\",headers:{},config:s});"
    "throw o;}"
)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else src
    js = open(src, encoding="utf-8", errors="surrogateescape").read()

    if js.count(OLD) == 1:
        js = js.replace(OLD, NEW)
        print("patched original interceptor")
    elif js.count("if(!r||s.__isRetryRequest)throw o;") == 1:
        js = js.replace("if(!r||s.__isRetryRequest)throw o;", NEW)
        print("patched already-neutralised interceptor")
    else:
        raise SystemExit("interceptor pattern not found - upstream changed")

    open(dst, "w", encoding="utf-8", errors="surrogateescape").write(js)
    print("written:", dst, len(js), "bytes")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Patch the dashboard license card component.

File: /app/frontend/apps/web-antd/dist/js/LicenseStatusPanel-<hash>.js

It renders, in order:
    if (!has_license)  -> "免费版"
    if (is_expired)    -> "授权已过期"
    if (!is_verified)  -> "授权验证中 / 正在验证授权状态..."   <-- what users see
    if (is_permanent)  -> "永久授权"
    ...

The state comes from useLicense().licenseStatus, which the other patch forces to
an active license. But if that reactive object is not the one this component
observes (or arrives before init), the card is stuck on "授权验证中".
So we also short-circuit the two blocking branches.

Usage: python patch_panel.py <LicenseStatusPanel-*.js> [out]
"""
import sys

SUBS = [
    ('if(!o)return{type:"free"', 'if(0)return{type:"free"'),
    ('if(!l)return{type:"unverified"', 'if(0)return{type:"unverified"'),
]


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else src
    js = open(src, encoding="utf-8").read()
    for old, new in SUBS:
        c = js.count(old)
        print("pattern %-42r hits=%d" % (old, c))
        if c != 1:
            raise SystemExit("pattern not found - upstream component changed")
        js = js.replace(old, new)
    open(dst, "w", encoding="utf-8").write(js)
    print("written:", dst, len(js), "bytes")


if __name__ == "__main__":
    main()

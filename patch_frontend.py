#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Patch the MediaHelper frontend license hook.

File: /app/frontend/apps/web-antd/dist/js/use-license-<hash>.js

1. The reactive state is initialised to NULL and only filled after
   GET /license/info resolves. The dashboard therefore shows
   "授权验证中 / 正在验证授权状态..." until then (and forever if that call is
   blocked). Initialise it directly to an active license.

2. `const e = yield H();` (H = GET /license/info) is replaced with the same
   permanent active-license object, so every later refresh keeps it active.

`isLicenseValid` — the single switch every Pro component checks — is derived
from is_verified && is_active && !is_expired, so both changes unlock Pro.

Usage: python patch_frontend.py <use-license.js> [out]
"""
import sys

OLD_INIT = "const a=p(null),n=p(null),h=p(!1),M=p(null);"
NEW_INIT = (
    'const a=p({has_license:!0,is_verified:!0,is_active:!0,is_expired:!1,'
    'is_permanent:!0,expires_at:null,days_until_expiry:null,description:"cracked",'
    'bound_device_name:"local",last_verified_at:null,verification_failures:0,'
    'last_error_message:null,message:"license active"}),'
    'n=p({status:"healthy",message:"license active",has_license_code:!0,'
    'can_connect_auth_server:!0,last_check_time:null,details:null}),'
    'h=p(!1),M=p(null);')

OLD_CALL = "const e=yield H();"
NEW_CALL = ('const e={has_license:!0,is_verified:!0,is_active:!0,is_expired:!1,'
            'is_permanent:!0,expires_at:null,days_until_expiry:null,'
            'description:"cracked",bound_device_name:"local",last_verified_at:null,'
            'verification_failures:0,last_error_message:null,'
            'message:"license active"};')


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else src
    js = open(src, encoding="utf-8").read()

    n1 = js.count(OLD_INIT)
    n2 = js.count(OLD_CALL)
    print("state-init sites:", n1, " license-info sites:", n2)
    if n1 != 1 or n2 != 1:
        raise SystemExit("patterns not found (init=%d, call=%d)" % (n1, n2))

    js = js.replace(OLD_INIT, NEW_INIT).replace(OLD_CALL, NEW_CALL)
    open(dst, "w", encoding="utf-8").write(js)
    print("written:", dst, len(js), "bytes")


if __name__ == "__main__":
    main()

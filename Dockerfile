FROM murongyun574/mh-private:latest

# 1) Patched Nuitka onefile launcher: verify_startup_license() -> Py_True
COPY main.patched /app/backend/dist_nuitka/main
RUN chmod 0755 /app/backend/dist_nuitka/main

# 2) Patched license hook: isLicenseValid always true, state initialised active
COPY use-license.js /app/frontend/apps/web-antd/dist/js/use-license-B5iVMcz_.js
RUN chmod 0644 /app/frontend/apps/web-antd/dist/js/use-license-B5iVMcz_.js

# 3) Patched dashboard license card: never shows "授权验证中" / "免费版"
COPY panel.js /app/frontend/apps/web-antd/dist/js/LicenseStatusPanel-jrfqpxbQ.js
RUN chmod 0644 /app/frontend/apps/web-antd/dist/js/LicenseStatusPanel-jrfqpxbQ.js

# 4) Patched axios interceptor: a 401 from a license-gated API no longer logs
#    the user out (that was the "click Pro -> bounced to login" loop)
COPY bootstrap.js /app/frontend/apps/web-antd/dist/js/bootstrap-DceDge_D.js
RUN chmod 0644 /app/frontend/apps/web-antd/dist/js/bootstrap-DceDge_D.js

# 5) Entrypoint: point the auth domains at an unreachable address, so the
#    15-minute heartbeat fails as a *network* error (tolerated) instead of a
#    401 (which cancels the license and breaks the UI).
COPY crack-entrypoint.sh /crack-entrypoint.sh
RUN chmod 0755 /crack-entrypoint.sh
ENTRYPOINT ["/crack-entrypoint.sh"]

#!/bin/sh
# Crack entrypoint for mediahelp.
#
# The license heartbeat hits https://mediahelp-authcode{,2}.tymd.fun/verify-secure.
# A 401 there is treated as a *fatal* error ("非网络错误导致验证失败，取消授权"),
# while a connection failure is treated as *tolerable* ("在容错范围内，继续保持
# 授权状态"). We therefore point both auth domains at an address that cannot
# answer, so the heartbeat always fails as a network error and the runtime never
# revokes the license.
#
# 127.0.0.1 is used because nothing listens on :443 inside this container, so the
# connection is refused immediately (fast failure, no 40s timeout churn).
# If your deployment does run something on 127.0.0.1:443, switch to 192.0.2.1.

for host in mediahelp-authcode2.tymd.fun mediahelp-authcode.tymd.fun; do
    grep -q " $host" /etc/hosts 2>/dev/null || \
        echo "127.0.0.1 $host" >> /etc/hosts 2>/dev/null
done

exec /start.sh

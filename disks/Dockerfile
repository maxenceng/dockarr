# smartctl, for bin/check-disks
FROM alpine:3.25.0
RUN apk add --no-cache smartmontools
# Kept by bin/cleanup.
LABEL dockarr.keep=true
ENTRYPOINT ["smartctl"]

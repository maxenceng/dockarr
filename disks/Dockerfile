# smartctl, for bin/check-disks
FROM alpine:3.25.1
RUN apk add --no-cache smartmontools
# Kept by bin/cleanup.
LABEL dockarr.keep=true
ENTRYPOINT ["smartctl"]

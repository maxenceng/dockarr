# restic plus sqlite3, for consistent copies of databases that are in use
FROM restic/restic:0.20.0
RUN apk add --no-cache sqlite
COPY snapshot.sh /snapshot.sh
ENTRYPOINT []

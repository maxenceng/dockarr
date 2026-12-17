# n8n with ffmpeg, for workflows that convert audio or video (N8N_FFMPEG=true). N8N_IMAGE comes from docker-compose.yml.
ARG N8N_IMAGE
FROM mwader/static-ffmpeg:9.1-1 AS ffmpeg
FROM ${N8N_IMAGE}
COPY --from=ffmpeg /ffmpeg /ffprobe /usr/local/bin/
# Running ffmpeg takes the Execute Command node, which n8n turns off by default. The other one stays off.
ENV NODES_EXCLUDE='["n8n-nodes-base.localFileTrigger"]'
# The only place where workflows may read and write files. Emptied when the container is replaced.
USER root
RUN mkdir -p /home/node/.n8n-files/audio && chown -R node:node /home/node/.n8n-files
USER node

###### BUILD STAGE ######
# https://v2.vuejs.org/v2/cookbook/dockerize-vuejs-app.html

FROM node:20-alpine AS build-stage
WORKDIR /app

# install-layer
COPY package.json ./
RUN npm install --include=optional

# build-layer
COPY . .
RUN npm run build

# update version info
RUN apk add git
RUN scripts/build_info.sh

###### DISTRIBUTION STAGE ######

FROM nginx:1.31.11-alpine3.24-slim AS dist-stage

# sass (used in start.sh)
# TEMP: busybox and musl are taken from the official Alpine 3.25 repo because the
# CVE fixes (busybox CVE-2026-140044, CVE-2026-124747, CVE-2025-60876; musl
# CVE-2026-107891) are not available for Alpine 3.24. Remove the extra apk add
# once the base image moves to an nginx *-alpine3.25-slim tag.
RUN apk update && apk upgrade --no-cache && apk add --no-cache libsass sassc \
    && apk add --no-cache --upgrade \
        --repository=https://dl-cdn.alpinelinux.org/alpine/v3.25/main \
        busybox musl musl-utils \
    && rm -f /tmp/* && rm -rf /var/cache/apk/*
COPY --from=build-stage /app/src/scss src/scss
COPY --from=build-stage /app/src/components src/components
COPY --from=build-stage /app/src/views src/views
COPY --from=build-stage /app/node_modules/bootstrap/scss src/~bootstrap/scss
COPY --from=build-stage /app/node_modules/bootstrap-vue-next/src src/~bootstrap-vue-next/src
COPY --from=build-stage /app/node_modules/prismjs/themes src/~prismjs/themes

# nginx
COPY nginx/default.conf /etc/nginx/conf.d/default.conf
COPY nginx/start.sh /start.sh

# app files (static)
COPY --from=build-stage /app/dist /usr/share/nginx/html

CMD ["/start.sh"]

# One image for both services: the game server (default command) and the API.
FROM node:24-slim
ENV NODE_ENV=production
WORKDIR /app
COPY package.json package-lock.json ./
COPY shared/package.json shared/
COPY server/package.json server/
RUN npm ci --omit=dev --no-fund --no-audit
COPY shared shared
COPY server/src server/src
COPY server/migrations server/migrations
USER node
EXPOSE 2567 2568
CMD ["node", "server/src/index.ts"]

# ==============================================================================
# Многоэтапный образ Node.js для NestJS — Node 24 LTS (Debian slim)
# ==============================================================================
# Context: корень проекта (.)
# Stages:
#   node-base    — общая база: рабочая папка, пользователь, порт
#   development  — dev-среда: все зависимости, код монтируется с хоста
#   build        — генерация клиента Prisma и компиляция TypeScript в dist/
#   migrate      — prod-миграции: CLI Prisma и папка prisma/
#   production   — prod-образ: dist/ и только рабочие зависимости
#
# Почему slim, а не alpine: часть пакетов Node с нативным кодом не имеет
# готовых сборок под Alpine (musl) и ломается или собирается из исходников.
# ==============================================================================

FROM node:24.24.0-trixie-slim AS node-base

WORKDIR /app
RUN chown node:node /app
USER node

EXPOSE 3000

# ==============================================================================
# База для стадий, где нужен CLI Prisma: ему требуется openssl.
# Самому приложению он не нужен
# ==============================================================================
FROM node-base AS prisma-base

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
USER node

# ==============================================================================
# Development образ: код приходит с хоста, node_modules живут в томе
# ==============================================================================
FROM prisma-base AS development

ENV NODE_ENV=development

COPY --chown=node:node package.json package-lock.json ./
RUN npm ci

# 9229 — отладчик Node
EXPOSE 9229

CMD ["npm", "run", "start:docker"]

# ==============================================================================
# Сборка: TypeScript -> dist/
# ==============================================================================
FROM prisma-base AS build

COPY --chown=node:node package.json package-lock.json ./
RUN npm ci

COPY --chown=node:node . ./
# Сгенерированный клиент не хранится в git, поэтому создаём его до сборки
RUN npx prisma generate && npm run build

# ==============================================================================
# Миграции в production: одноразовый контейнер, в образ приложения не попадает
# ==============================================================================
FROM build AS migrate

CMD ["node_modules/.bin/prisma", "migrate", "deploy"]

# ==============================================================================
# Production образ: один на приложение и worker
# ==============================================================================
FROM node-base AS production

ENV NODE_ENV=production

# Только рабочие зависимости: без TypeScript, тестов и линтера.
# @prisma/client числит prisma и typescript необязательными соседями, и одного
# --omit=dev мало: npm их оставляет. Поэтому убираем devDependencies и чистим ещё раз
COPY --chown=node:node package.json package-lock.json ./
RUN npm ci --omit=dev \
    && npm pkg delete devDependencies \
    && npm prune \
    && npm cache clean --force

COPY --chown=node:node --from=build /app/dist ./dist

# node напрямую, а не через npm: иначе сигнал остановки не дойдёт до приложения
CMD ["node", "dist/main.js"]

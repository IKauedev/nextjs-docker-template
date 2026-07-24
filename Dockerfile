# syntax=docker/dockerfile:1

##########################################################
# Stage 1 - deps: instala apenas as dependências de produção/dev
# necessárias para o build, aproveitando o cache de camadas do
# Docker (só reinstala se package*.json mudar).
##########################################################
FROM node:20-alpine AS deps
WORKDIR /app

# libc6-compat é recomendado pela Vercel para compatibilidade de
# pacotes nativos em imagens Alpine.
RUN apk add --no-cache libc6-compat

COPY package.json package-lock.json* ./
RUN npm ci

##########################################################
# Stage 2 - builder: compila a aplicação Next.js em modo produção.
##########################################################
FROM node:20-alpine AS builder
WORKDIR /app

COPY --from=deps /app/node_modules ./node_modules
COPY . .

# Desativa a telemetria do Next.js durante o build da imagem.
ENV NEXT_TELEMETRY_DISABLED=1

RUN npm run build

##########################################################
# Stage 3 - runner: imagem final, mínima, que apenas executa o
# servidor standalone gerado pelo Next.js (output: "standalone").
##########################################################
FROM node:20-alpine AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME=0.0.0.0

# Cria um usuário/grupo sem privilégios para rodar a aplicação
# (boa prática de segurança: nunca rodar como root em produção).
RUN addgroup --system --gid 1001 nodejs \
  && adduser --system --uid 1001 nextjs

# Assets públicos (imagens, fontes, favicon, etc.)
COPY --from=builder --chown=nextjs:nodejs /app/public ./public

# Saída "standalone": contém um server.js mínimo e apenas os
# node_modules realmente usados pela aplicação em runtime.
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
# Assets estáticos gerados pelo build (JS/CSS com hash, etc.).
# Precisam ser copiados manualmente pois não fazem parte do standalone.
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs

EXPOSE 3000

# Verifica periodicamente se o servidor Next.js está respondendo.
# Usa 127.0.0.1 (em vez de "localhost") porque o wget do BusyBox
# resolve "localhost" para ::1 (IPv6) primeiro, e o servidor Next.js
# não fica escutando em ::1 dentro do Alpine, causando falso negativo.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:3000/ || exit 1

CMD ["node", "server.js"]

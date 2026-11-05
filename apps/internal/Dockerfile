# ==============================================================================
# Dockerfile - Application Backoffice (apps/internal)
# Monorepo Turborepo / Next.js Standalone
# Port d'écoute : 3055
# ==============================================================================

# Étape 1 : Image de base Alpine avec Node.js 22 et pnpm (requis par pnpm 11)
FROM node:22-alpine AS base
RUN apk update && apk add --no-cache libc6-compat
ENV PNPM_HOME="/pnpm"
ENV PATH="$PNPM_HOME:$PATH"
RUN corepack enable && corepack prepare pnpm@11.15.1 --activate

# Étape 2 : Élagage du Monorepo via Turborepo
FROM base AS pruner
WORKDIR /app
RUN npm install -g turbo@^2
COPY . .
RUN turbo prune @cime/internal --docker

# Étape 3 : Installation des dépendances et compilation Next.js
FROM base AS builder
WORKDIR /app

# Copie des fichiers de configuration de dépendances élagués
COPY --from=pruner /app/out/json/ .
COPY --from=pruner /app/out/pnpm-lock.yaml ./pnpm-lock.yaml
RUN pnpm install --frozen-lockfile

# Copie du code source complet élagué
COPY --from=pruner /app/out/full/ .

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

ARG NEXT_PUBLIC_SCHOOL_NAME="Campus des Métiers & de l'Excellence"
ARG SCHOOL_NAME="Campus des Métiers & de l'Excellence"
ENV NEXT_PUBLIC_SCHOOL_NAME=$NEXT_PUBLIC_SCHOOL_NAME
ENV SCHOOL_NAME=$SCHOOL_NAME

# Compilation de l'application interne (génération standalone)
RUN pnpm --filter @cime/internal build

# Étape 4 : Image d'exécution de production minimale
FROM node:22-alpine AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3055
ENV HOSTNAME="0.0.0.0"
ENV NEXT_TELEMETRY_DISABLED=1

RUN addgroup --system --gid 1001 nodejs
RUN adduser --system --uid 1001 nextjs

# Copie des fichiers standalone et des assets statiques
COPY --from=builder --chown=nextjs:nodejs /app/apps/internal/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/apps/internal/.next/static ./apps/internal/.next/static
COPY --from=builder --chown=nextjs:nodejs /app/apps/internal/public ./apps/internal/public

USER nextjs

EXPOSE 3055

CMD ["node", "apps/internal/server.js"]

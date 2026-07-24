# nextjs-docker-template

Template de referência para dockerizar aplicações [Next.js](https://nextjs.org) (App Router), pronto para uso em produção. Inclui um `Dockerfile` multi-stage otimizado com o modo `standalone`, `docker-compose.yml` para desenvolvimento/execução local e um pipeline de CI no GitHub Actions que valida o build da imagem a cada mudança.

## Descrição

Este repositório foi criado com `create-next-app` (TypeScript, App Router, ESLint) e serve como ponto de partida para qualquer novo projeto Next.js que precise rodar em containers Docker de forma leve, segura e reprodutível.

Principais características:

- **Build multi-stage** (`deps` → `builder` → `runner`), reduzindo drasticamente o tamanho final da imagem.
- **`output: "standalone"`** habilitado no `next.config.ts`, gerando um servidor Node.js autocontido em `.next/standalone`.
- **Usuário não-root** (`nextjs`) na imagem final, seguindo boas práticas de segurança em containers.
- **Healthcheck** nativo (`HEALTHCHECK` no Dockerfile e `healthcheck` no compose) via `wget`.
- **CI no GitHub Actions** que builda a imagem (sem publicar) em todo push/PR para `main`, usando cache do GitHub Actions (`type=gha`).

## Estrutura do projeto

```
.
├── .github/
│   └── workflows/
│       └── docker-build.yml   # CI: valida o build da imagem Docker
├── app/                       # Código-fonte da aplicação (App Router)
├── public/                    # Arquivos estáticos públicos
├── .dockerignore              # Arquivos ignorados no build da imagem
├── .gitignore                 # Arquivos ignorados pelo Git
├── docker-compose.yml         # Orquestração local do serviço "app"
├── Dockerfile                 # Build multi-stage de produção
├── LICENSE                    # Licença MIT
├── next.config.ts             # Configuração do Next.js (output: "standalone")
├── package.json
└── README.md
```

## Pré-requisitos

- [Node.js 20+](https://nodejs.org/) e npm (apenas para desenvolvimento local sem Docker)
- [Docker](https://www.docker.com/) 24+
- [Docker Compose](https://docs.docker.com/compose/) v2+ (`docker compose`)

## Desenvolvimento local (sem Docker)

```bash
npm install
npm run dev
```

Acesse [http://localhost:3000](http://localhost:3000).

## Build manual da imagem Docker

```bash
docker build -t nextjs-docker-template .
docker run --rm -p 3000:3000 nextjs-docker-template
```

Acesse [http://localhost:3000](http://localhost:3000).

## Executando com Docker Compose

```bash
docker compose up --build
```

Isso irá:

1. Construir a imagem a partir do `Dockerfile` (build multi-stage).
2. Subir o serviço `app` na porta `3000`.
3. Monitorar a saúde do container via `healthcheck` (`wget` contra `http://127.0.0.1:3000/`).

Para derrubar os containers:

```bash
docker compose down
```

### Adicionando um banco de dados

Se a aplicação passar a usar Route Handlers/API Routes com persistência de dados, o `docker-compose.yml` já contém, comentado, um exemplo de serviço PostgreSQL (`db`). Basta:

1. Descomentar o serviço `db` e o volume `db_data` no `docker-compose.yml`.
2. Adicionar a variável `DATABASE_URL` ao serviço `app` (ex: `postgres://postgres:postgres@db:5432/app`).
3. Adicionar `depends_on: [db]` ao serviço `app`.
4. Instalar um cliente/ORM (Prisma, Drizzle, etc.) conforme a necessidade do projeto.

## Sobre o modo `standalone`

O Next.js, quando configurado com `output: "standalone"` (em `next.config.ts`), gera em `.next/standalone` um pacote mínimo e autocontido da aplicação: um `server.js` pronto para rodar com `node server.js`, junto apenas dos `node_modules` efetivamente usados em runtime (via *tracing* de dependências).

Isso traz duas vantagens diretas para o Docker:

- **Imagem final menor**: não é preciso copiar `node_modules` inteiro nem o código-fonte para o estágio final — apenas `.next/standalone`, `.next/static` e `public`.
- **Menos superfície de ataque**: o estágio `runner` não contém ferramentas de build, cache do npm ou dependências de desenvolvimento.

Por isso o Dockerfile deste template copia três artefatos específicos do estágio `builder` para o `runner`:

```
.next/standalone  -> ./              (server.js + node_modules mínimos)
.next/static      -> ./.next/static  (JS/CSS com hash, não incluído no standalone)
public            -> ./public        (assets públicos)
```

## Como customizar este template

- **Variáveis de ambiente**: adicione-as em `environment:` no `docker-compose.yml` ou via `--build-arg`/`ENV` no `Dockerfile` conforme a necessidade (evite commitar segredos reais — use `.env` local, ignorado pelo Git).
- **Porta diferente de 3000**: ajuste `PORT` no `Dockerfile`/`docker-compose.yml` e o mapeamento `ports:`.
- **Gerenciador de pacotes diferente** (pnpm/yarn/bun): troque `npm ci`/`npm run build` no `Dockerfile` pelos comandos equivalentes e ajuste o lockfile copiado no estágio `deps`.
- **Node.js gerenciado externamente** (ex: Vercel, plataformas serverless): o `Dockerfile` continua útil para ambientes self-hosted (VPS, Kubernetes, ECS, etc.); para deploy na Vercel, o `output: "standalone"` é ignorado automaticamente.

## CI (GitHub Actions)

O workflow `.github/workflows/docker-build.yml` roda em todo `push` e `pull_request` direcionado à branch `main`:

1. Faz checkout do código.
2. Configura o Docker Buildx.
3. Builda a imagem Docker (sem publicar), usando cache do GitHub Actions (`cache-from`/`cache-to: type=gha`) para acelerar builds subsequentes.

O objetivo é garantir que nenhuma mudança quebre o build da imagem antes de chegar à `main`. Para publicar a imagem em um registry (Docker Hub, GHCR, ECR, etc.), adicione um step de login e altere `push: false` para `push: true` no job, incluindo as tags desejadas.

## Licença

Distribuído sob a licença MIT. Veja [LICENSE](./LICENSE) para mais detalhes.

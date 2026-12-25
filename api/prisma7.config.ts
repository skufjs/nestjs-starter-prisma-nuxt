import { defineConfig } from 'prisma/config';

const { DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME, DB_PASSWORD } = process.env;

/**
 * Только для команд Prisma (миграции, генерация клиента). Само приложение
 * этот файл не использует. Адрес базы собираем из тех же переменных DB_*.
 */
export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
  datasource: {
    url: `postgresql://${encodeURIComponent(DB_USERNAME ?? '')}:${encodeURIComponent(DB_PASSWORD ?? '')}@${DB_HOST}:${DB_PORT ?? 5432}/${DB_DATABASE}`,
  },
});

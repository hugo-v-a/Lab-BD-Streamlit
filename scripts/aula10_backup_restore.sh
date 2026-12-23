#!/usr/bin/env bash
# Aula 10: backup lógico, falha simulada, restauração e validação.
# Uso: DATABASE_URL="postgresql://..." bash scripts/aula10_backup_restore.sh
# O pg_dump precisa ser da mesma versão do servidor, ou mais novo.
set -euo pipefail
: "${DATABASE_URL:?defina DATABASE_URL}"
export PGCLIENTENCODING=UTF8

sql() { psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 "$@"; }
assinatura() { sql -At -c "SELECT COUNT(*) || ' linhas, md5 ' || md5(string_agg(t::text, '|' ORDER BY id)) FROM backup_teste.leitura t" | tr -d '\r'; }

mkdir -p backups

echo "1. Criar e popular o schema de testes"
sql <<'SQL'
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS backup_teste CASCADE;
CREATE SCHEMA backup_teste;
CREATE TABLE backup_teste.leitura (
    id     SERIAL PRIMARY KEY,
    sensor TEXT NOT NULL,
    valor  NUMERIC(6,2) NOT NULL CHECK (valor >= 0)
);
INSERT INTO backup_teste.leitura (sensor, valor)
SELECT 'sensor-' || n % 5, n * 0.5 FROM generate_series(1, 1000) AS n;
SQL
antes=$(assinatura)
echo "   $antes"

echo "2. Gerar o backup"
pg_dump "$DATABASE_URL" --schema=backup_teste --no-owner --file=backups/backup_teste.sql
pg_dump "$DATABASE_URL" --schema=backup_teste --no-owner --format=custom --file=backups/backup_teste.dump

echo "3. Simular a perda dos dados"
sql -c "SET client_min_messages = warning" -c "DROP SCHEMA backup_teste CASCADE"

echo "4. Restaurar com psql"
sql -o /dev/null -f backups/backup_teste.sql

echo "5. Validar"
depois=$(assinatura)
echo "   $depois"
[ "$antes" = "$depois" ] || { echo "Os dados restaurados são diferentes"; exit 1; }

echo "6. Repetir com pg_restore (formato custom)"
sql -c "SET client_min_messages = warning" -c "DROP SCHEMA backup_teste CASCADE"
pg_restore --dbname="$DATABASE_URL" --no-owner --exit-on-error backups/backup_teste.dump
[ "$antes" = "$(assinatura)" ] || { echo "Os dados restaurados são diferentes"; exit 1; }

sql -c "SET client_min_messages = warning" -c "DROP SCHEMA backup_teste CASCADE"
echo "Backup restaurado e conferido pelos dois métodos."

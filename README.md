# Laboratório de Banco de Dados

Práticas de PostgreSQL e uma aplicação web de controle financeiro, feitas na disciplina de Laboratório de Banco de Dados da UNEMAT (2026/2).

**[Abrir o Controle Financeiro](https://controle-financeiro-hugo.streamlit.app)**

![Dashboard do Controle Financeiro com dados fictícios](docs/dashboard.jpg)

## Controle Financeiro Pessoal

Aplicação em Streamlit com PostgreSQL: cadastro e login, registro de entradas e saídas, saldo, gráficos e histórico.

- As senhas são guardadas como hash scrypt com salt.
- Todas as consultas são parametrizadas e filtradas pelo usuário logado.
- As regras (tipo válido, valor positivo, e-mail único) também estão no banco.

Código em [`controle-financeiro/`](controle-financeiro).

## Práticas

| Aula | Tema | Arquivo |
|---|---|---|
| 1 | DDL e restrições | [`aula01_ddl.sql`](sql/aula01_ddl.sql), [`aula01_tarefa_academico.sql`](sql/aula01_tarefa_academico.sql) |
| 2 | DML | [`aula02_dml.sql`](sql/aula02_dml.sql) |
| 3 | Usuários e permissões | [`aula03_dcl.sql`](sql/aula03_dcl.sql) |
| 4 | Joins, agregações e subconsultas | [`aula04_consultas.sql`](sql/aula04_consultas.sql) |
| 5 | Primeira conexão do Streamlit com o banco | [`controle-financeiro/app.py`](controle-financeiro/app.py) |
| 6 | Índices e `EXPLAIN` | [`aula06_indices.sql`](sql/aula06_indices.sql) |
| 7 | Transações e rollback | [`aula07_transacoes.sql`](sql/aula07_transacoes.sql) |
| 8 | Concorrência e isolamento | [`aula08_concorrencia.py`](scripts/aula08_concorrencia.py) |
| 10 | Backup e restauração | [`aula10_backup_restore.sh`](scripts/aula10_backup_restore.sh) |
| 11 | Row-Level Security e SQL Injection | [`aula11_seguranca.sql`](sql/aula11_seguranca.sql), [`aula11_sql_injection.py`](scripts/aula11_sql_injection.py) |
| 12 | Projeto final | [`controle-financeiro/`](controle-financeiro) |

Exceto as consultas da Aula 4 e a tarefa do banco acadêmico, os scripts conferem os próprios resultados e param se algo sair diferente do esperado.

## Como rodar

### Controle Financeiro

1. Execute [`controle-financeiro/schema.sql`](controle-financeiro/schema.sql) no banco.
2. Copie `.streamlit/secrets.toml.example` para `.streamlit/secrets.toml` e preencha os dados de conexão.
3. Instale e abra:

```bash
pip install -r requirements.txt
streamlit run controle-financeiro/app.py
```

### Práticas

Os scripts SQL usam o `psql`, e os de Python usam o `requirements.txt`. `aula01_ddl.sql` apaga e recria o banco `lab_database`, onde rodam os demais, em ordem. A tarefa da Aula 1 faz o mesmo com o banco `academico`.

```bash
psql "postgresql://usuario@host/postgres" -f sql/aula01_ddl.sql

export DATABASE_URL="postgresql://usuario@host/lab_database"
psql "$DATABASE_URL" -f sql/aula02_dml.sql
python scripts/aula08_concorrencia.py
bash scripts/aula10_backup_restore.sh
```

Para testar o Controle Financeiro em um banco de teste:

```bash
python scripts/testar_app.py
```

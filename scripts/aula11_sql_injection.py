"""Aula 11: SQL Injection e consultas parametrizadas.

Uso: DATABASE_URL="postgresql://..." python scripts/aula11_sql_injection.py
"""
import os

import psycopg2

entrada = "' OR '1'='1"
conn = psycopg2.connect(os.environ["DATABASE_URL"])
try:
    with conn.cursor() as cur:
        cur.execute("CREATE TEMP TABLE conta_demo (email TEXT, segredo TEXT)")
        cur.execute("INSERT INTO conta_demo VALUES ('ana@email.com', 'A'), ('bruno@email.com', 'B')")

        # ERRADO: a entrada vira parte do comando SQL
        cur.execute(f"SELECT * FROM conta_demo WHERE email = '{entrada}'")
        vazados = cur.fetchall()
        assert len(vazados) == 2
        print(f"Concatenando texto: {len(vazados)} contas vazaram.")

        # CERTO: o driver envia a entrada como valor
        cur.execute("SELECT * FROM conta_demo WHERE email = %s", (entrada,))
        assert cur.fetchall() == []
        print("Consulta parametrizada: nenhuma conta vazou.")
finally:
    conn.close()

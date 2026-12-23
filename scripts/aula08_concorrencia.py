"""Aula 8: dois usuários alterando o mesmo registro ao mesmo tempo.

Uso: DATABASE_URL="postgresql://..." python scripts/aula08_concorrencia.py
"""
import os
import threading

import psycopg2
from psycopg2 import errors
from psycopg2.extensions import (
    ISOLATION_LEVEL_READ_COMMITTED,
    ISOLATION_LEVEL_READ_UNCOMMITTED,
    ISOLATION_LEVEL_REPEATABLE_READ,
)

LER = "SELECT quantidade FROM estoque_demo WHERE id = 1"
GRAVAR = "UPDATE estoque_demo SET quantidade = %s WHERE id = 1"


def conectar(nivel=ISOLATION_LEVEL_READ_COMMITTED):
    conn = psycopg2.connect(os.environ["DATABASE_URL"])
    conn.set_isolation_level(nivel)
    return conn


def valor(conn, sql=LER):
    with conn.cursor() as cur:
        cur.execute(sql)
        return cur.fetchone()[0]


def executar(conn, sql, params=None):
    with conn.cursor() as cur:
        cur.execute(sql, params)


def reiniciar(admin):
    executar(admin, "DROP TABLE IF EXISTS estoque_demo")
    executar(admin, "CREATE TABLE estoque_demo (id INTEGER PRIMARY KEY, quantidade INTEGER NOT NULL)")
    executar(admin, "INSERT INTO estoque_demo VALUES (1, 10), (2, 10)")
    admin.commit()


def final(admin):
    resultado = valor(admin)
    admin.commit()
    return resultado


def lost_update(admin, a, b):
    lido_a, lido_b = valor(a), valor(b)
    executar(a, GRAVAR, (lido_a - 3,))
    a.commit()
    executar(b, GRAVAR, (lido_b - 4,))
    b.commit()
    assert final(admin) == 6
    print("Lost update: 10 - 3 - 4 deveria dar 3, mas ficou 6. A venda de A sumiu.")


def select_for_update(admin, a, b):
    lido_a = valor(a, LER + " FOR UPDATE")

    def vender_b():
        lido_b = valor(b, LER + " FOR UPDATE")  # espera A terminar
        executar(b, GRAVAR, (lido_b - 4,))
        b.commit()

    thread = threading.Thread(target=vender_b)
    thread.start()
    thread.join(0.5)
    assert thread.is_alive(), "B deveria estar bloqueado"
    executar(a, GRAVAR, (lido_a - 3,))
    a.commit()
    thread.join()
    assert final(admin) == 3
    print("SELECT ... FOR UPDATE: B esperou o COMMIT de A e o estoque ficou 3.")


def dirty_read(admin, a, b):
    b.set_isolation_level(ISOLATION_LEVEL_READ_UNCOMMITTED)
    executar(a, GRAVAR, (999,))
    assert valor(b) == 10
    a.rollback()
    b.commit()
    print("Dirty read: não acontece no PostgreSQL, nem em READ UNCOMMITTED.")


def phantom_read(admin, a, b):
    contar = "SELECT COUNT(*) FROM estoque_demo"
    for nivel, nome, esperado in (
        (ISOLATION_LEVEL_READ_COMMITTED, "READ COMMITTED", 3),
        (ISOLATION_LEVEL_REPEATABLE_READ, "REPEATABLE READ", 2),
    ):
        a.set_isolation_level(nivel)
        antes = valor(a, contar)
        executar(b, "INSERT INTO estoque_demo VALUES (3, 10)")
        b.commit()
        depois = valor(a, contar)
        a.commit()
        assert (antes, depois) == (2, esperado)
        print(f"Phantom read em {nome}: a mesma contagem deu {antes} e depois {depois}.")
        reiniciar(admin)


def repeatable_read(admin, a, b):
    a.set_isolation_level(ISOLATION_LEVEL_REPEATABLE_READ)
    b.set_isolation_level(ISOLATION_LEVEL_REPEATABLE_READ)
    lido_a, lido_b = valor(a), valor(b)
    executar(a, GRAVAR, (lido_a - 3,))
    a.commit()
    try:
        executar(b, GRAVAR, (lido_b - 4,))
        raise AssertionError("B deveria ter falhado")
    except errors.SerializationFailure:
        b.rollback()
    executar(b, GRAVAR, (valor(b) - 4,))  # nova tentativa, com o valor atual
    b.commit()
    assert final(admin) == 3
    print("REPEATABLE READ: B recebeu erro de serialização, tentou de novo e o estoque ficou 3.")


def deadlock(admin, a, b):
    somar = "UPDATE estoque_demo SET quantidade = quantidade + 1 WHERE id = %s"
    executar(a, somar, (1,))
    executar(b, somar, (2,))
    vitimas = []

    def cruzar(conn, nome, alvo):
        try:
            executar(conn, somar, (alvo,))
            conn.commit()
        except errors.DeadlockDetected:
            conn.rollback()
            vitimas.append(nome)

    threads = [threading.Thread(target=cruzar, args=args) for args in ((a, "A", 2), (b, "B", 1))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert len(vitimas) == 1
    print(f"Deadlock: o PostgreSQL cancelou {vitimas[0]}. Travar sempre na mesma ordem evita o problema.")


if __name__ == "__main__":
    admin = conectar()
    try:
        for cenario in (lost_update, select_for_update, dirty_read, phantom_read, repeatable_read, deadlock):
            reiniciar(admin)
            a, b = conectar(), conectar()
            try:
                cenario(admin, a, b)
            finally:
                a.close()
                b.close()
    finally:
        admin.rollback()
        executar(admin, "DROP TABLE IF EXISTS estoque_demo")
        admin.commit()
        admin.close()

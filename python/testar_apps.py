"""Testa os dois apps Streamlit contra um PostgreSQL de teste.

Atenção: apaga e recria as tabelas clientes, usuarios e movimentacoes.
Uso: DATABASE_URL="postgresql://..." python python/testar_apps.py
"""
import os
from pathlib import Path

import psycopg2
from psycopg2.extensions import parse_dsn
from streamlit.testing.v1 import AppTest

RAIZ = Path(__file__).resolve().parent.parent
dsn = parse_dsn(os.environ["DATABASE_URL"])


def abrir(arquivo):
    at = AppTest.from_file(str(RAIZ / arquivo), default_timeout=20)
    for chave, campo, padrao in (
        ("DB_HOST", "host", "localhost"), ("DB_NAME", "dbname", "postgres"), ("DB_USER", "user", "postgres"),
        ("DB_PASSWORD", "password", ""), ("DB_PORT", "port", "5432"), ("DB_SSLMODE", "sslmode", "prefer"),
    ):
        at.secrets[chave] = dsn.get(campo, padrao)
    return rodar(at)


def rodar(at):
    at.run()
    assert not at.exception, at.exception
    return at


def campo(lista, rotulo):
    return next(c for c in lista if c.label == rotulo)


def preencher(at, botao, **campos):
    for rotulo, valor in campos.items():
        campo(at.text_input, rotulo.replace("_", " ")).input(valor)
    campo(at.button, botao).click()
    return rodar(at)


def sql(comando):
    conn = psycopg2.connect(os.environ["DATABASE_URL"])
    try:
        with conn, conn.cursor() as cur:
            cur.execute(comando)
            return cur.fetchall() if cur.description else None
    finally:
        conn.close()


sql("DROP TABLE IF EXISTS clientes, movimentacoes, usuarios")
sql((RAIZ / "sql/aula05_projeto.sql").read_text(encoding="utf-8"))
sql((RAIZ / "controle-financeiro/schema.sql").read_text(encoding="utf-8"))

# Cadastro de clientes
at = abrir("app.py")
preencher(at, "Cadastrar", Nome="Ana", CPF="123", Email="ana@email.com")
assert at.warning
preencher(at, "Cadastrar", Nome="Ana", CPF="123.456.789-00", Email="ana@email.com")
assert at.success and at.markdown[-1].value == "Ana - ana@email.com"
preencher(at, "Cadastrar", Nome="Clone", CPF="12345678900", Email="x@email.com")
assert at.error and sql("SELECT COUNT(*) FROM clientes") == [(1,)]

# Controle financeiro: cadastro
FIN = "controle-financeiro/app.py"
at = abrir(FIN)
conta = {"Nome_completo": "Ana Paula", "E-mail_de_cadastro": "Ana@email.com", "Senha_de_cadastro": "segredo123"}
preencher(at, "Cadastrar", **{**conta, "Senha_de_cadastro": "curta"})
assert at.warning
preencher(at, "Cadastrar", **conta)
assert at.success
preencher(at, "Cadastrar", **conta)
assert at.error
assert "segredo123" not in sql("SELECT senha FROM usuarios")[0][0]

# Login
at = abrir(FIN)
preencher(at, "Entrar", **{"E-mail": "ana@email.com", "Senha": "errada"})
assert at.error
preencher(at, "Entrar", **{"E-mail": "ana@email.com", "Senha": "segredo123"})
assert at.sidebar.title[0].value == "Ana Paula"

# Movimentações do teste final do slide: +3000 e -250
at.sidebar.radio[0].set_value("Nova movimentação")
rodar(at)
for tipo, categoria, valor in (("entrada", "Salário", 3000.0), ("saida", "Alimentação", 250.0)):
    campo(at.selectbox, "Tipo").select(tipo)
    campo(at.selectbox, "Categoria").select(categoria)
    at.number_input[0].set_value(valor)
    campo(at.button, "Salvar").click()
    rodar(at)
    assert at.success
at.sidebar.radio[0].set_value("Dashboard")
rodar(at)
assert [m.value for m in at.metric] == ["R$ 3.000,00", "R$ 250,00", "R$ 2.750,00"]
assert len(at.dataframe[0].value) == 2

# Outro usuário não vê os dados da Ana
at = abrir(FIN)
preencher(at, "Cadastrar", **{**conta, "E-mail_de_cadastro": "bruno@email.com"})
preencher(at, "Entrar", **{"E-mail": "bruno@email.com", "Senha": "segredo123"})
assert [m.value for m in at.metric] == ["R$ 0,00"] * 3 and at.info

print("Apps: cadastro, login, movimentações, dashboard e isolamento entre usuários ok.")

import hashlib
import hmac
import os
from contextlib import closing
from datetime import date

import pandas as pd
import plotly.express as px
import psycopg2
import streamlit as st

CATEGORIAS = ["Salário", "Alimentação", "Transporte", "Moradia", "Lazer", "Saúde", "Educação", "Outros"]
TIPOS = {"entrada": "Entrada", "saida": "Saída"}
CORES = {"Entrada": "#2a9d6f", "Saída": "#d1495b"}


def conectar():
    return psycopg2.connect(
        host=st.secrets["DB_HOST"],
        database=st.secrets["DB_NAME"],
        user=st.secrets["DB_USER"],
        password=st.secrets["DB_PASSWORD"],
        port=st.secrets["DB_PORT"],
        sslmode=st.secrets.get("DB_SSLMODE", "require"),
    )


def executar(sql, params):
    with closing(conectar()) as conn, conn, conn.cursor() as cur:  # commit no fim, rollback se der erro
        cur.execute(sql, params)
        return cur.fetchall() if cur.description else None


def gerar_hash(senha, salt=None):
    salt = salt or os.urandom(16)
    chave = hashlib.scrypt(senha.encode(), salt=salt, n=2**14, r=8, p=1)
    return f"{salt.hex()}${chave.hex()}"


def senha_confere(senha, guardado):
    salt = bytes.fromhex(guardado.split("$")[0])
    return hmac.compare_digest(gerar_hash(senha, salt), guardado)


def autenticar(email, senha):
    linhas = executar("SELECT id, nome, senha FROM usuarios WHERE email = %s", (email,))
    if linhas and senha_confere(senha, linhas[0][2]):
        return linhas[0][:2]
    return None


def reais(valor):
    return f"R$ {valor:,.2f}".translate(str.maketrans(",.", ".,"))


def tela_login():
    with st.form("login"):
        email = st.text_input("E-mail").strip().lower()
        senha = st.text_input("Senha", type="password")
        if st.form_submit_button("Entrar"):
            usuario = autenticar(email, senha)
            if usuario:
                st.session_state.usuario = usuario
                st.rerun()
            st.error("E-mail ou senha inválidos.")


def tela_cadastro():
    with st.form("cadastro"):
        nome = st.text_input("Nome completo", max_chars=100).strip()
        email = st.text_input("E-mail de cadastro", max_chars=120).strip().lower()
        senha = st.text_input("Senha de cadastro", type="password", help="Mínimo de 8 caracteres")
        if st.form_submit_button("Cadastrar"):
            if not nome or "@" not in email or len(senha) < 8:
                st.warning("Informe nome, e-mail válido e senha com pelo menos 8 caracteres.")
                return
            try:
                executar(
                    "INSERT INTO usuarios (nome, email, senha) VALUES (%s, %s, %s)",
                    (nome, email, gerar_hash(senha)),
                )
                st.success("Conta criada. Faça login para continuar.")
            except psycopg2.errors.UniqueViolation:
                st.error("Este e-mail já está cadastrado.")


def tela_nova_movimentacao(usuario_id):
    st.subheader("Nova movimentação")
    with st.form("movimentacao", clear_on_submit=True):
        tipo = st.selectbox("Tipo", list(TIPOS), format_func=TIPOS.get)
        categoria = st.selectbox("Categoria", CATEGORIAS)
        descricao = st.text_input("Descrição")
        valor = st.number_input("Valor", min_value=0.01, max_value=99_999_999.99, value=None, step=10.0)
        data = st.date_input("Data", value=date.today(), format="DD/MM/YYYY")
        if st.form_submit_button("Salvar"):
            if valor is None:
                st.warning("Informe o valor.")
                return
            executar(
                """
                INSERT INTO movimentacoes (usuario_id, tipo, categoria, descricao, valor, data_movimentacao)
                VALUES (%s, %s, %s, %s, %s, %s)
                """,
                (usuario_id, tipo, categoria, descricao, valor, data),
            )
            st.success("Movimentação registrada.")


def tela_dashboard(usuario_id):
    st.subheader("Dashboard")
    ((entradas, saidas),) = executar(
        """
        SELECT COALESCE(SUM(valor) FILTER (WHERE tipo = 'entrada'), 0),
               COALESCE(SUM(valor) FILTER (WHERE tipo = 'saida'), 0)
        FROM movimentacoes WHERE usuario_id = %s
        """,
        (usuario_id,),
    )
    col1, col2, col3 = st.columns(3)
    col1.metric("Entradas", reais(entradas))
    col2.metric("Saídas", reais(saidas))
    col3.metric("Saldo", reais(entradas - saidas))

    df = pd.DataFrame(
        executar(
            """
            SELECT data_movimentacao, tipo, categoria, descricao, valor
            FROM movimentacoes WHERE usuario_id = %s
            ORDER BY data_movimentacao DESC, id DESC
            """,
            (usuario_id,),
        ),
        columns=["Data", "Tipo", "Categoria", "Descrição", "Valor"],
    )
    if df.empty:
        st.info("Nenhuma movimentação cadastrada.")
        return
    df["Valor"] = df["Valor"].astype(float)
    df["Tipo"] = df["Tipo"].map(TIPOS)

    por_categoria = df.groupby(["Categoria", "Tipo"], as_index=False)["Valor"].sum()
    esquerda, direita = st.columns([2, 1])
    esquerda.plotly_chart(
        px.bar(por_categoria, x="Categoria", y="Valor", color="Tipo", barmode="group",
               color_discrete_map=CORES, title="Por categoria")
    )
    direita.plotly_chart(
        px.pie(df, names="Tipo", values="Valor", color="Tipo", color_discrete_map=CORES,
               title="Entradas e saídas")
    )
    st.dataframe(
        df,
        hide_index=True,
        column_config={
            "Data": st.column_config.DateColumn(format="DD/MM/YYYY"),
            "Valor": st.column_config.NumberColumn(format="R$ %.2f"),
        },
    )


st.set_page_config(page_title="Controle Financeiro", page_icon="💰", layout="wide")

if "usuario" not in st.session_state:
    st.title("Controle Financeiro Pessoal")
    entrar, criar = st.tabs(["Login", "Criar conta"])
    with entrar:
        tela_login()
    with criar:
        tela_cadastro()
else:
    usuario_id, nome = st.session_state.usuario
    st.sidebar.title(nome)
    pagina = st.sidebar.radio("Navegação", ["Dashboard", "Nova movimentação"], label_visibility="collapsed")
    if st.sidebar.button("Sair"):
        st.session_state.clear()
        st.rerun()
    if pagina == "Dashboard":
        tela_dashboard(usuario_id)
    else:
        tela_nova_movimentacao(usuario_id)

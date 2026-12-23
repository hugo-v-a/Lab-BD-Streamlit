from contextlib import closing

import psycopg2
import streamlit as st


def conectar():
    return psycopg2.connect(
        host=st.secrets["DB_HOST"],
        database=st.secrets["DB_NAME"],
        user=st.secrets["DB_USER"],
        password=st.secrets["DB_PASSWORD"],
        port=st.secrets["DB_PORT"],
    )


st.title("Sistema de Cadastro")

with closing(conectar()) as conn, conn.cursor() as cursor:
    with st.form("cadastro", clear_on_submit=True):
        nome = st.text_input("Nome").strip()
        cpf = "".join(c for c in st.text_input("CPF") if c in "0123456789")
        email = st.text_input("Email").strip()
        enviado = st.form_submit_button("Cadastrar")

    if enviado:
        if not nome or len(cpf) != 11:
            st.warning("Informe o nome e um CPF com 11 dígitos.")
        else:
            try:
                cursor.execute(
                    "INSERT INTO clientes (nome, cpf, email) VALUES (%s, %s, %s)",
                    (nome, cpf, email),
                )
                conn.commit()
                st.success("Cadastrado com sucesso!")
            except psycopg2.errors.UniqueViolation:
                conn.rollback()
                st.error("Este CPF já está cadastrado.")

    cursor.execute("SELECT nome, email FROM clientes ORDER BY nome")
    for nome, email in cursor.fetchall():
        st.write(f"{nome} - {email}")

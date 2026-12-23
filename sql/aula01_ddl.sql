-- Aula 1: DDL. Cria o banco lab_database, usado nas aulas seguintes.
-- Atenção: apaga e recria o lab_database.
\encoding UTF8
\set ON_ERROR_STOP on

DROP DATABASE IF EXISTS lab_database;
CREATE DATABASE lab_database;
\c lab_database

CREATE TABLE cliente (
    id_cliente    SERIAL PRIMARY KEY,
    nome          VARCHAR(100) NOT NULL,
    cpf           VARCHAR(14)  UNIQUE NOT NULL,
    email         VARCHAR(100),
    data_cadastro DATE DEFAULT CURRENT_DATE
);

CREATE TABLE pedido (
    id_pedido   SERIAL PRIMARY KEY,
    id_cliente  INTEGER NOT NULL,
    valor       NUMERIC(10,2) NOT NULL,
    data_pedido DATE DEFAULT CURRENT_DATE,
    CONSTRAINT fk_cliente FOREIGN KEY (id_cliente) REFERENCES cliente (id_cliente)
);

-- ALTER TABLE: muda a estrutura sem recriar a tabela.
ALTER TABLE cliente ADD COLUMN telefone VARCHAR(20);
ALTER TABLE cliente DROP COLUMN telefone;
ALTER TABLE pedido ADD CONSTRAINT ck_pedido_valor CHECK (valor > 0);

-- DROP TABLE
CREATE TABLE rascunho (id INTEGER);
DROP TABLE rascunho;

-- Funções de apoio usadas para testar os exercícios.
-- espera_erro: só passa se o comando falhar com o SQLSTATE informado (aceita % como curinga).
CREATE FUNCTION espera_erro(comando TEXT, codigo TEXT) RETURNS TEXT
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE comando;
    RAISE EXCEPTION 'deveria ter falhado: %', comando USING ERRCODE = 'ZZ999';
EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE NOT LIKE codigo THEN RAISE; END IF;
    RETURN 'bloqueado: ' || SQLERRM;
END $$;

-- confere: interrompe o script se a condição não for verdadeira.
CREATE FUNCTION confere(condicao BOOLEAN, descricao TEXT) RETURNS TEXT
LANGUAGE plpgsql AS $$
BEGIN
    IF condicao IS NOT TRUE THEN RAISE EXCEPTION 'falhou: %', descricao; END IF;
    RETURN 'ok: ' || descricao;
END $$;

-- O que acontece quando as regras são violadas?
INSERT INTO cliente (nome, cpf) VALUES ('Teste', '000.000.000-00');
SELECT espera_erro($$INSERT INTO cliente (nome, cpf) VALUES ('Outro', '000.000.000-00')$$, '23505') AS cpf_duplicado;
SELECT espera_erro($$INSERT INTO pedido (id_cliente, valor) VALUES (999, 10)$$, '23503') AS cliente_inexistente;
SELECT espera_erro($$INSERT INTO cliente (nome, cpf) VALUES (NULL, '111.111.111-11')$$, '23502') AS nome_nulo;

-- TRUNCATE: esvazia as tabelas e reinicia os IDs para a Aula 2.
TRUNCATE cliente, pedido RESTART IDENTITY;

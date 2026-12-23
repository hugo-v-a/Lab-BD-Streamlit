-- Aula 5: tabela usada pelo app.py da raiz (cadastro de clientes).
CREATE TABLE IF NOT EXISTS clientes (
    id    SERIAL PRIMARY KEY,
    nome  VARCHAR(100) NOT NULL,
    cpf   VARCHAR(11)  NOT NULL UNIQUE,
    email VARCHAR(120)
);

-- Aula 12: rodar no SQL Editor do Neon antes de abrir o app.
CREATE TABLE usuarios (
    id    SERIAL PRIMARY KEY,
    nome  VARCHAR(100) NOT NULL,
    email VARCHAR(120) UNIQUE NOT NULL,
    senha VARCHAR(255) NOT NULL  -- hash scrypt com salt, nunca a senha
);

CREATE TABLE movimentacoes (
    id                SERIAL PRIMARY KEY,
    usuario_id        INTEGER NOT NULL REFERENCES usuarios (id),
    tipo              VARCHAR(10) NOT NULL CHECK (tipo IN ('entrada', 'saida')),
    categoria         VARCHAR(50) NOT NULL,
    descricao         TEXT,
    valor             NUMERIC(10,2) NOT NULL CHECK (valor > 0),
    data_movimentacao DATE NOT NULL DEFAULT CURRENT_DATE
);

-- O dashboard sempre filtra por usuário e ordena por data.
CREATE INDEX idx_mov_usuario_data ON movimentacoes (usuario_id, data_movimentacao DESC);

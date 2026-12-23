-- Aula 1, tarefa para casa: banco acadêmico.
-- Atenção: apaga e recria o banco academico.
\encoding UTF8
\set ON_ERROR_STOP on

DROP DATABASE IF EXISTS academico;
CREATE DATABASE academico;
\c academico

CREATE TABLE aluno (
    id_aluno SERIAL PRIMARY KEY,
    nome     VARCHAR(100) NOT NULL,
    registro VARCHAR(20)  NOT NULL UNIQUE
);

CREATE TABLE disciplina (
    id_disciplina SERIAL PRIMARY KEY,
    nome          VARCHAR(100) NOT NULL,
    codigo        VARCHAR(20)  NOT NULL UNIQUE
);

-- Relacionamento N:N. A chave composta impede matricular o aluno duas vezes na mesma disciplina.
CREATE TABLE matricula (
    id_aluno       INTEGER NOT NULL REFERENCES aluno (id_aluno),
    id_disciplina  INTEGER NOT NULL REFERENCES disciplina (id_disciplina),
    data_matricula DATE NOT NULL DEFAULT CURRENT_DATE,
    PRIMARY KEY (id_aluno, id_disciplina)
);

INSERT INTO aluno (nome, registro) VALUES ('Ana Paula', '2026001'), ('Lucas Silva', '2026002');
INSERT INTO disciplina (nome, codigo) VALUES ('Laboratório de Banco de Dados', 'BBG-028'), ('Estrutura de Dados', 'BBG-010');
INSERT INTO matricula (id_aluno, id_disciplina) VALUES (1, 1), (1, 2), (2, 1);

SELECT a.nome AS aluno, d.nome AS disciplina
FROM matricula m
JOIN aluno a USING (id_aluno)
JOIN disciplina d USING (id_disciplina)
ORDER BY a.nome, d.nome;

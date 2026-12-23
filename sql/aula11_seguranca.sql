-- Aula 11: integridade, privilégios e Row-Level Security. Rodar no lab_database, depois da Aula 1.
\encoding UTF8
\set ON_ERROR_STOP on

DROP SCHEMA IF EXISTS suporte CASCADE;
CREATE SCHEMA suporte;
SET search_path = suporte, public;

-- 1. Regras no banco e comportamento do ON DELETE
CREATE TABLE empresa (
    id   SERIAL PRIMARY KEY,
    nome TEXT NOT NULL UNIQUE
);
CREATE TABLE tecnico (
    id   SERIAL PRIMARY KEY,
    nome TEXT NOT NULL
);
CREATE TABLE chamado (
    id          SERIAL PRIMARY KEY,
    empresa_id  INTEGER NOT NULL REFERENCES empresa ON DELETE RESTRICT,  -- empresa com chamados não some
    tecnico_id  INTEGER REFERENCES tecnico ON DELETE SET NULL,           -- chamado fica sem técnico
    responsavel NAME NOT NULL DEFAULT CURRENT_USER,
    titulo      TEXT NOT NULL,
    status      TEXT NOT NULL DEFAULT 'aberto' CHECK (status IN ('aberto', 'fechado')),
    aberto_em   DATE NOT NULL DEFAULT CURRENT_DATE,
    fechado_em  DATE,
    CHECK ((status = 'fechado') = (fechado_em IS NOT NULL)),             -- regra de negócio
    CHECK (fechado_em >= aberto_em)
);
CREATE TABLE comentario (
    id         SERIAL PRIMARY KEY,
    chamado_id INTEGER NOT NULL REFERENCES chamado ON DELETE CASCADE,    -- some junto com o chamado
    texto      TEXT NOT NULL
);

INSERT INTO empresa (nome) VALUES ('Padaria Central'), ('Mercado Sul');
INSERT INTO tecnico (nome) VALUES ('Rita'), ('Caio');
INSERT INTO chamado (empresa_id, tecnico_id, responsavel, titulo) VALUES
    (1, 1, 'lab_ana',   'Impressora parada'),
    (1, 2, 'lab_ana',   'Sem internet'),
    (2, 1, 'lab_bruno', 'Trocar senha');
INSERT INTO comentario (chamado_id, texto) VALUES (1, 'Aguardando peça'), (3, 'Usuário avisado');

SELECT espera_erro($$UPDATE chamado SET status = 'fechado' WHERE id = 1$$, '23514') AS fechado_sem_data;

BEGIN;  -- desfeito no fim, para manter os dados do exercício de RLS
SELECT espera_erro($$DELETE FROM empresa WHERE id = 1$$, '23%') AS on_delete_restrict;  -- 23001 no PostgreSQL 18, 23503 nos anteriores
DELETE FROM tecnico WHERE nome = 'Rita';
SELECT confere(COUNT(*) = 2, 'SET NULL manteve os chamados sem técnico') FROM chamado WHERE tecnico_id IS NULL;
DELETE FROM chamado WHERE id = 1;
SELECT confere(COUNT(*) = 0, 'CASCADE apagou os comentários') FROM comentario WHERE chamado_id = 1;
ROLLBACK;

-- 2. Menor privilégio: cada papel recebe só o que usa
CREATE ROLE lab_atendente;
CREATE ROLE lab_ana        LOGIN IN ROLE lab_atendente;
CREATE ROLE lab_bruno      LOGIN IN ROLE lab_atendente;
CREATE ROLE lab_supervisor LOGIN;
GRANT lab_atendente, lab_ana, lab_bruno, lab_supervisor TO CURRENT_USER;

GRANT USAGE ON SCHEMA suporte TO lab_atendente, lab_supervisor;
GRANT SELECT, INSERT, UPDATE, DELETE ON chamado TO lab_atendente;
GRANT USAGE ON SEQUENCE chamado_id_seq TO lab_atendente;
GRANT SELECT ON chamado TO lab_supervisor;
REVOKE DELETE ON chamado FROM lab_atendente;

-- 3. RLS: o GRANT decide quem acessa a tabela; a política decide quais linhas
SET ROLE lab_ana;
SELECT confere(COUNT(*) = 3, 'sem RLS, Ana vê os chamados de todos') FROM chamado;
RESET ROLE;

ALTER TABLE chamado ENABLE ROW LEVEL SECURITY;
CREATE POLICY atendente_proprios ON chamado TO lab_atendente
    USING (responsavel = CURRENT_USER)          -- linhas que enxerga e altera
    WITH CHECK (responsavel = CURRENT_USER);    -- linhas que pode gravar
CREATE POLICY supervisor_le_tudo ON chamado FOR SELECT TO lab_supervisor
    USING (TRUE);

SET ROLE lab_ana;
SELECT id, responsavel, titulo FROM chamado;
SELECT confere(COUNT(*) = 2, 'com RLS, Ana vê só os seus') FROM chamado;
INSERT INTO chamado (empresa_id, titulo) VALUES (2, 'Mouse com defeito');
SELECT espera_erro($$INSERT INTO chamado (empresa_id, responsavel, titulo) VALUES (2, 'lab_bruno', 'Falso')$$, '42501') AS gravar_em_nome_de_outro;
UPDATE chamado SET titulo = 'invadido' WHERE responsavel = 'lab_bruno';  -- não alcança nenhuma linha
SELECT espera_erro($$DELETE FROM chamado$$, '42501') AS delete_revogado;

SET ROLE lab_supervisor;
SELECT confere(COUNT(*) = 4, 'supervisor vê todos') FROM chamado;
SELECT confere(COUNT(*) = 0, 'Ana não alterou o chamado do Bruno') FROM chamado WHERE titulo = 'invadido';
SELECT espera_erro($$UPDATE chamado SET titulo = 'x'$$, '42501') AS supervisor_alterando;
RESET ROLE;

-- 4. Auditoria
SELECT grantee, table_name, string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privilegios
FROM information_schema.role_table_grants
WHERE table_schema = 'suporte' AND grantee LIKE 'lab\_%'
GROUP BY grantee, table_name
ORDER BY grantee;
SELECT policyname, roles, cmd, qual, with_check FROM pg_policies WHERE schemaname = 'suporte';

-- Limpeza
DROP SCHEMA suporte CASCADE;
DROP ROLE lab_ana, lab_bruno, lab_supervisor, lab_atendente;

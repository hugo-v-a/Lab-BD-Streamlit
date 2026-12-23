-- Aula 3: DCL. Três perfis com permissões distintas no lab_database, depois da Aula 2.
\encoding UTF8
\set ON_ERROR_STOP on

-- Papéis agrupam permissões; usuários recebem papéis.
CREATE ROLE lab_leitura;
CREATE ROLE lab_vendas;
CREATE ROLE lab_gerencia;

GRANT USAGE ON SCHEMA public TO lab_leitura, lab_vendas, lab_gerencia;
GRANT SELECT ON cliente, pedido, produto, item_pedido TO lab_leitura;
GRANT lab_leitura TO lab_vendas, lab_gerencia;                  -- herdam a leitura
GRANT INSERT ON pedido, item_pedido TO lab_vendas;
GRANT UPDATE (estoque) ON produto TO lab_vendas;                -- só uma coluna
GRANT INSERT, UPDATE, DELETE ON cliente, pedido, produto, item_pedido TO lab_gerencia;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO lab_vendas, lab_gerencia;

-- Usuários. A senha é definida fora do script: \password lab_estagiario
CREATE ROLE lab_estagiario LOGIN IN ROLE lab_leitura;
CREATE ROLE lab_vendedor   LOGIN IN ROLE lab_vendas;
CREATE ROLE lab_gerente    LOGIN IN ROLE lab_gerencia;

-- Permite testar com SET ROLE sem abrir outra conexão.
GRANT lab_estagiario, lab_vendedor, lab_gerente TO CURRENT_USER;

SET ROLE lab_estagiario;
SELECT COUNT(*) AS clientes_visiveis FROM cliente;
SELECT espera_erro($$DELETE FROM pedido$$, '42501') AS estagiario_apagando;

SET ROLE lab_vendedor;
UPDATE produto SET estoque = estoque WHERE id_produto = 1;
SELECT espera_erro($$UPDATE produto SET nome = 'X' WHERE id_produto = 1$$, '42501') AS vendedor_renomeando;

SET ROLE lab_gerente;
UPDATE produto SET nome = nome WHERE id_produto = 1;
SELECT espera_erro($$DROP TABLE produto$$, '42501') AS gerente_apagando_tabela;

RESET ROLE;
REVOKE UPDATE (estoque) ON produto FROM lab_vendas;
SET ROLE lab_vendedor;
SELECT espera_erro($$UPDATE produto SET estoque = 0 WHERE id_produto = 1$$, '42501') AS depois_do_revoke;
RESET ROLE;

SELECT grantee, table_name, string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privilegios
FROM information_schema.role_table_grants
WHERE grantee LIKE 'lab\_%'
GROUP BY grantee, table_name
ORDER BY grantee, table_name;

-- Limpeza: papéis pertencem ao servidor inteiro, não ao banco.
GRANT lab_leitura, lab_vendas, lab_gerencia TO CURRENT_USER;
DROP OWNED BY lab_leitura, lab_vendas, lab_gerencia, lab_estagiario, lab_vendedor, lab_gerente;
DROP ROLE lab_estagiario, lab_vendedor, lab_gerente, lab_vendas, lab_gerencia, lab_leitura;

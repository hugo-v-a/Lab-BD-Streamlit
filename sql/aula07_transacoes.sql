-- Aula 7: transações. Uma venda grava pedido, item e baixa de estoque: ou tudo, ou nada. Rodar no lab_database, depois da Aula 2.
\encoding UTF8
\set ON_ERROR_STOP on

SELECT estoque AS estoque_antes FROM produto WHERE nome = 'Notebook' \gset
SELECT COUNT(*) AS pedidos_antes FROM pedido \gset

-- 1. Falha proposital: vende mais do que há em estoque.
-- O CHECK recusa a baixa, e o ROLLBACK desfaz também o pedido e o item já inseridos.
\set ON_ERROR_STOP off
BEGIN;
INSERT INTO pedido (id_cliente, valor) VALUES (4, 339660.00) RETURNING id_pedido \gset
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario)
SELECT :id_pedido, id_produto, 99, 3431.00 FROM produto WHERE nome = 'Notebook';
UPDATE produto SET estoque = estoque - 99 WHERE nome = 'Notebook';  -- ERRO esperado: viola o CHECK
SELECT 'a transação abortada recusa novos comandos';                -- ERRO esperado
ROLLBACK;
\set ON_ERROR_STOP on

SELECT confere(COUNT(*) = :pedidos_antes, 'rollback desfez o pedido') FROM pedido;
SELECT confere(estoque = :estoque_antes, 'rollback preservou o estoque') FROM produto WHERE nome = 'Notebook';

-- 2. Venda válida, com SAVEPOINT desfazendo apenas uma parte.
-- (No fim, o ROLLBACK devolve o banco ao estado da Aula 2; num sistema real seria COMMIT.)
BEGIN;
INSERT INTO pedido (id_cliente, valor) VALUES (4, 3400.00) RETURNING id_pedido \gset
INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario)
SELECT :id_pedido, id_produto, 1, 3400.00 FROM produto WHERE nome = 'Notebook';
UPDATE produto SET estoque = estoque - 1 WHERE nome = 'Notebook';
SAVEPOINT antes_do_brinde;
UPDATE produto SET estoque = estoque - 1 WHERE nome = 'Mouse';
ROLLBACK TO SAVEPOINT antes_do_brinde;
SELECT confere(estoque = :estoque_antes - 1, 'venda baixou o estoque') FROM produto WHERE nome = 'Notebook';
SELECT confere(estoque = 50, 'savepoint desfez só o brinde') FROM produto WHERE nome = 'Mouse';
ROLLBACK;

-- 3. COMMIT: transferência entre contas, com a soma preservada.
CREATE TABLE conta (titular TEXT PRIMARY KEY, saldo NUMERIC(10,2) NOT NULL CHECK (saldo >= 0));
INSERT INTO conta VALUES ('Ana', 500), ('Lucas', 100);
BEGIN;
UPDATE conta SET saldo = saldo - 200 WHERE titular = 'Ana';
UPDATE conta SET saldo = saldo + 200 WHERE titular = 'Lucas';
COMMIT;
SELECT * FROM conta ORDER BY titular;
SELECT confere(SUM(saldo) = 600 AND MIN(saldo) = 300, 'transferência preservou o total') FROM conta;
DROP TABLE conta;

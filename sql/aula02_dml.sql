-- Aula 2: DML. Rodar no lab_database, uma vez, depois da Aula 1.
\encoding UTF8
\set ON_ERROR_STOP on

-- INSERT
INSERT INTO cliente (nome, cpf, email) VALUES
    ('Ana Paula',    '123.456.789-00', 'ana@email.com'),
    ('Lucas Silva',  '987.654.321-00', 'lucas@email.com'),
    ('Carla Souza',  '145.457.987-11', 'carla@email.com'),
    ('Gabriel Lima', '789.456.123-22', 'gabriel@email.com'),
    ('Bruno Alves',  '980.234.567-04', 'bruno@email.com');

INSERT INTO pedido (id_cliente, valor) VALUES
    (1, 200.00), (2, 1200.00), (3, 80.00), (1, 3500.00), (5, 250.00);

SELECT espera_erro($$INSERT INTO pedido (id_cliente, valor) VALUES (999, 50)$$, '23503') AS cliente_inexistente;
SELECT espera_erro($$INSERT INTO cliente (nome, cpf) VALUES ('Clone', '123.456.789-00')$$, '23505') AS cpf_duplicado;

-- SELECT
-- 1. Clientes cadastrados hoje
SELECT * FROM cliente WHERE data_cadastro = CURRENT_DATE;
-- 2. Pedidos acima de R$ 500
SELECT * FROM pedido WHERE valor > 500 ORDER BY valor DESC;
-- 3. Clientes em ordem alfabética
SELECT nome FROM cliente ORDER BY nome;
-- 4. Desafio: clientes que ainda não fizeram pedidos
SELECT c.id_cliente, c.nome
FROM cliente c
LEFT JOIN pedido p USING (id_cliente)
WHERE p.id_pedido IS NULL;
-- LIKE, BETWEEN, AND/OR e LIMIT
SELECT nome, email FROM cliente WHERE nome LIKE '%Silva' OR email LIKE 'ana@%';
SELECT * FROM pedido WHERE valor BETWEEN 100 AND 1500 AND id_cliente <> 2 ORDER BY valor LIMIT 2;

-- UPDATE (sempre com WHERE: sem ele, todas as linhas mudam)
UPDATE cliente SET email = 'novo@email.com' WHERE id_cliente = 4;
UPDATE pedido SET valor = 300 WHERE id_pedido = 5;
UPDATE pedido SET valor = valor + 10 WHERE valor < 100;

-- DELETE
INSERT INTO pedido (id_cliente, valor) VALUES (4, 15) RETURNING id_pedido \gset
DELETE FROM pedido WHERE id_pedido = :id_pedido;
SELECT espera_erro($$DELETE FROM cliente WHERE id_cliente = 3$$, '23503') AS cliente_com_pedidos;

-- Tarefa para casa: produto e item_pedido
CREATE TABLE produto (
    id_produto SERIAL PRIMARY KEY,
    nome       VARCHAR(100) NOT NULL UNIQUE,
    estoque    INTEGER NOT NULL CHECK (estoque >= 0)
);

CREATE TABLE item_pedido (
    id_item        SERIAL PRIMARY KEY,
    id_pedido      INTEGER NOT NULL REFERENCES pedido (id_pedido),
    id_produto     INTEGER NOT NULL REFERENCES produto (id_produto),
    quantidade     INTEGER NOT NULL CHECK (quantidade > 0),
    preco_unitario NUMERIC(10,2) NOT NULL CHECK (preco_unitario > 0)
);

INSERT INTO produto (nome, estoque) VALUES
    ('Mouse', 50), ('Teclado', 30), ('Monitor', 10), ('Notebook', 5), ('Webcam', 20), ('Headset', 15);

INSERT INTO item_pedido (id_pedido, id_produto, quantidade, preco_unitario) VALUES
    (1, 2, 2, 100.00),
    (2, 3, 1, 1200.00),
    (3, 1, 2, 45.00),
    (4, 4, 1, 3400.00), (4, 2, 1, 100.00),
    (5, 1, 2, 45.00), (5, 5, 1, 210.00);

SELECT confere(NOT EXISTS (
    SELECT 1 FROM pedido p JOIN item_pedido i USING (id_pedido)
    GROUP BY p.id_pedido HAVING SUM(i.quantidade * i.preco_unitario) <> p.valor
), 'soma dos itens bate com o valor dos pedidos');

-- Clientes que mais compraram
SELECT c.nome, SUM(i.quantidade * i.preco_unitario) AS total
FROM cliente c
JOIN pedido p USING (id_cliente)
JOIN item_pedido i USING (id_pedido)
GROUP BY c.id_cliente
ORDER BY total DESC;

-- Produto mais vendido
SELECT pr.nome, SUM(i.quantidade) AS unidades
FROM produto pr
JOIN item_pedido i USING (id_produto)
GROUP BY pr.id_produto
ORDER BY unidades DESC
LIMIT 1;

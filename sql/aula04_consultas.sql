-- Aula 4: consultas avançadas sobre as vendas da Aula 2. Rodar no lab_database, depois da Aula 2.
\encoding UTF8
\set ON_ERROR_STOP on

-- INNER JOIN: o que cada cliente comprou?
SELECT c.nome AS cliente, p.id_pedido, pr.nome AS produto, i.quantidade, i.preco_unitario
FROM cliente c
JOIN pedido p USING (id_cliente)
JOIN item_pedido i USING (id_pedido)
JOIN produto pr USING (id_produto)
ORDER BY p.id_pedido, pr.nome;

-- LEFT JOIN: total por cliente, inclusive quem nunca comprou
SELECT c.nome, COUNT(p.id_pedido) AS pedidos, COALESCE(SUM(p.valor), 0) AS total
FROM cliente c
LEFT JOIN pedido p USING (id_cliente)
GROUP BY c.id_cliente
ORDER BY total DESC;

-- RIGHT JOIN: produtos que nunca foram vendidos
SELECT pr.nome
FROM item_pedido i
RIGHT JOIN produto pr USING (id_produto)
WHERE i.id_item IS NULL;

-- Agregações: resumo das vendas
SELECT COUNT(*) AS pedidos, SUM(valor) AS faturamento, ROUND(AVG(valor), 2) AS ticket_medio,
       MAX(valor) AS maior, MIN(valor) AS menor
FROM pedido;

-- GROUP BY + HAVING: produtos com mais de R$ 250 em vendas
SELECT pr.nome, SUM(i.quantidade * i.preco_unitario) AS receita
FROM item_pedido i
JOIN produto pr USING (id_produto)
GROUP BY pr.id_produto
HAVING SUM(i.quantidade * i.preco_unitario) > 250
ORDER BY receita DESC;

-- Subconsulta: pedidos acima da média
SELECT id_pedido, valor
FROM pedido
WHERE valor > (SELECT AVG(valor) FROM pedido)
ORDER BY valor DESC;

-- Subconsulta correlacionada: maior pedido de cada cliente
SELECT c.nome, p.id_pedido, p.valor
FROM pedido p
JOIN cliente c USING (id_cliente)
WHERE p.valor = (SELECT MAX(p2.valor) FROM pedido p2 WHERE p2.id_cliente = p.id_cliente)
ORDER BY p.valor DESC;

-- CASE: classificação dos clientes
SELECT c.nome,
       CASE
           WHEN SUM(p.valor) >= 1000 THEN 'Ouro'
           WHEN SUM(p.valor) > 0     THEN 'Prata'
           ELSE 'Sem compras'
       END AS categoria
FROM cliente c
LEFT JOIN pedido p USING (id_cliente)
GROUP BY c.id_cliente
ORDER BY c.nome;

-- Aula 6: índices e otimização, medidos em 200 mil vendas fictícias. Rodar no lab_database, depois da Aula 1.
\encoding UTF8
\set ON_ERROR_STOP on

DROP TABLE IF EXISTS venda;
SELECT setseed(0.42);
CREATE TABLE venda AS
SELECT n AS id_venda,
       (random() * 9999)::INTEGER + 1 AS id_cliente,
       DATE '2024-01-01' + (random() * 1000)::INTEGER AS data_venda,
       ROUND((random() * 990 + 10)::NUMERIC, 2) AS valor
FROM generate_series(1, 200000) AS n;
ALTER TABLE venda ADD PRIMARY KEY (id_venda);
ANALYZE venda;

-- Devolve o plano como texto, para conferir se o índice foi usado.
CREATE OR REPLACE FUNCTION plano(consulta TEXT) RETURNS TEXT
LANGUAGE plpgsql AS $$
DECLARE linha TEXT; saida TEXT := '';
BEGIN
    FOR linha IN EXECUTE 'EXPLAIN ' || consulta LOOP saida := saida || linha || E'\n'; END LOOP;
    RETURN saida;
END $$;

-- 1. Sem índice: lê a tabela inteira (Seq Scan)
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM venda WHERE id_cliente = 42;
SELECT confere(plano('SELECT * FROM venda WHERE id_cliente = 42') LIKE '%Seq Scan%', 'sem índice usa Seq Scan');

CREATE INDEX idx_venda_cliente_data ON venda (id_cliente, data_venda);

-- Com índice B-Tree: vai direto às linhas
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM venda WHERE id_cliente = 42;
SELECT confere(plano('SELECT * FROM venda WHERE id_cliente = 42') LIKE '%idx_venda_cliente_data%', 'com índice usa o B-Tree');

-- 2. Função na coluna impede o uso do índice; intervalo permite
CREATE INDEX idx_venda_data ON venda (data_venda);
EXPLAIN ANALYZE SELECT COUNT(*) FROM venda WHERE to_char(data_venda, 'YYYY-MM') = '2025-03';
EXPLAIN ANALYZE SELECT COUNT(*) FROM venda WHERE data_venda >= '2025-03-01' AND data_venda < '2025-04-01';
SELECT confere(plano($$SELECT COUNT(*) FROM venda WHERE to_char(data_venda, 'YYYY-MM') = '2025-03'$$) NOT LIKE '%Index Cond%', 'função na coluna não filtra pelo índice');
SELECT confere(plano($$SELECT COUNT(*) FROM venda WHERE data_venda >= '2025-03-01' AND data_venda < '2025-04-01'$$) LIKE '%Index Cond%', 'intervalo filtra pelo índice');

-- 3. Filtro pouco seletivo: o índice existe, mas ler tudo sai mais barato
SELECT confere(plano($$SELECT * FROM venda WHERE data_venda >= '2024-02-01'$$) LIKE '%Seq Scan%', 'filtro pouco seletivo volta ao Seq Scan');

-- Índices ocupam espaço e deixam INSERT/UPDATE mais lentos
SELECT pg_size_pretty(pg_relation_size('venda')) AS tabela, pg_size_pretty(pg_indexes_size('venda')) AS indices;

DROP TABLE venda;
DROP FUNCTION plano(TEXT);

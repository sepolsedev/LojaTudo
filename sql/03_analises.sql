-- 1. Faturamento total por mês e ano.
SELECT t.ano, t.mes,
       ROUND(SUM(f.quantidade * f.valor_unitario), 2) AS faturamento
FROM dw.fato_vendas AS f
JOIN dw.dim_tempo AS t ON t.id_tempo = f.id_tempo
GROUP BY t.ano, t.mes
ORDER BY t.ano, t.mes;


-- 2. Cinco produtos mais vendidos em quantidade e seu faturamento.
SELECT p.id_produto, p.nome_produto,
       SUM(f.quantidade) AS unidades_vendidas,
       ROUND(SUM(f.quantidade * f.valor_unitario), 2) AS valor_gerado
FROM dw.fato_vendas AS f
JOIN dw.dim_produto AS p ON p.id_produto = f.id_produto
GROUP BY p.id_produto, p.nome_produto
ORDER BY unidades_vendidas DESC, valor_gerado DESC, p.id_produto
LIMIT 5;


-- 3. Média do gasto total por cliente em cada cidade.
-- Considera apenas clientes com mais de uma compra distinta.
WITH gasto_por_cliente AS (
    SELECT c.id_cliente, c.cidade, c.estado,
           SUM(f.quantidade * f.valor_unitario) AS gasto_total
    FROM dw.dim_cliente AS c
    JOIN dw.fato_vendas AS f ON f.id_cliente = c.id_cliente
    GROUP BY c.id_cliente, c.cidade, c.estado
    HAVING COUNT(DISTINCT f.id_venda) > 1
)
SELECT cidade, estado,
       COUNT(*) AS clientes_com_mais_de_uma_compra,
       ROUND(AVG(gasto_total), 2) AS gasto_medio_por_cliente
FROM gasto_por_cliente
GROUP BY cidade, estado
ORDER BY cidade, estado;


-- 4. Categoria com maior crescimento percentual de faturamento.
-- Compara o trimestre da venda válida mais recente com o anterior.
WITH referencia AS (
    SELECT DATE_TRUNC('quarter', MAX(t.data_venda))::date AS inicio
    FROM dw.fato_vendas AS f
    JOIN dw.dim_tempo AS t ON t.id_tempo = f.id_tempo
),
totais AS (
    SELECT p.categoria,
           COALESCE(SUM(f.quantidade * f.valor_unitario) FILTER (
               WHERE t.data_venda < r.inicio
           ), 0) AS faturamento_anterior,
           COALESCE(SUM(f.quantidade * f.valor_unitario) FILTER (
               WHERE t.data_venda >= r.inicio
           ), 0) AS faturamento_ultimo
    FROM dw.fato_vendas AS f
    JOIN dw.dim_produto AS p ON p.id_produto = f.id_produto
    JOIN dw.dim_tempo AS t ON t.id_tempo = f.id_tempo
    CROSS JOIN referencia AS r
    WHERE t.data_venda >= r.inicio - INTERVAL '3 months'
      AND t.data_venda < r.inicio + INTERVAL '3 months'
    GROUP BY p.categoria
),
crescimento AS (
    SELECT categoria, faturamento_anterior, faturamento_ultimo,
           100 * (faturamento_ultimo - faturamento_anterior)
               / faturamento_anterior AS percentual
    FROM totais
    WHERE faturamento_anterior > 0
      AND faturamento_ultimo > faturamento_anterior
)
SELECT categoria, faturamento_anterior, faturamento_ultimo,
       ROUND(percentual, 2) AS crescimento_percentual
FROM crescimento
ORDER BY percentual DESC, categoria
LIMIT 1;


-- 5. Clientes cadastrados sem compras válidas no Data Warehouse.
SELECT c.nome, c.email
FROM dw.dim_cliente AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM dw.fato_vendas AS f
    WHERE f.id_cliente = c.id_cliente
)
ORDER BY c.nome, c.id_cliente;
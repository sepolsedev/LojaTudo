\set ON_ERROR_STOP on

BEGIN;

-- ============================================================
-- EXTRACT: importar os CSVs para staging.
-- ============================================================
TRUNCATE staging.clientes, staging.produtos, staging.vendas;

\copy staging.clientes (id_cliente, nome, email, cidade, estado, data_cadastro) FROM 'dados/clientes.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy staging.produtos (id_produto, nome_produto, categoria, preco) FROM 'dados/produtos.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy staging.vendas (id_venda, data_venda, id_cliente, id_produto, quantidade, valor_unitario) FROM 'dados/vendas.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ============================================================
-- TRANSFORM: limpar textos, datas e valores.
-- ============================================================

-- Função temporária. Datas inválidas ou vazias retornam NULL.
CREATE FUNCTION pg_temp.data_limpa(valor text)
RETURNS date
LANGUAGE sql
AS $$
    WITH normalizada AS (
        SELECT CASE
            WHEN TRIM(valor) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN TRIM(valor)
            WHEN TRIM(valor) ~ '^[0-9]{2}[-/][0-9]{2}[-/][0-9]{4}$'
                THEN SUBSTRING(TRIM(valor), 7, 4) || '-' ||
                     SUBSTRING(TRIM(valor), 4, 2) || '-' ||
                     SUBSTRING(TRIM(valor), 1, 2)
        END AS data_iso
    )
    SELECT CASE
        WHEN pg_input_is_valid(data_iso, 'date') THEN data_iso::date
    END
    FROM normalizada;
$$;

-- Aceita as duas grafias decimais observadas, como 3899.90 e 249,00.
CREATE FUNCTION pg_temp.valor_limpo(valor text)
RETURNS numeric
LANGUAGE sql
AS $$
    SELECT CASE
        WHEN TRIM(valor) ~ '^[0-9]+([.,][0-9]+)?$'
            THEN REPLACE(TRIM(valor), ',', '.')::numeric
    END;
$$;

CREATE TEMP TABLE clientes_limpos ON COMMIT DROP AS
SELECT NULLIF(TRIM(id_cliente), '') AS id_cliente,
       NULLIF(TRIM(nome), '') AS nome,
       LOWER(NULLIF(TRIM(email), '')) AS email,
       COALESCE(NULLIF(UPPER(TRIM(cidade)), ''), 'NÃO INFORMADA') AS cidade,
       NULLIF(UPPER(TRIM(estado)), '') AS estado,
       pg_temp.data_limpa(data_cadastro) AS data_cadastro
FROM staging.clientes;

CREATE TEMP TABLE produtos_limpos ON COMMIT DROP AS
SELECT NULLIF(TRIM(id_produto), '') AS id_produto,
       NULLIF(TRIM(nome_produto), '') AS nome_produto,
       CASE
           WHEN UPPER(TRIM(categoria)) IN ('INFORMATICA', 'INFORMÁTICA')
               THEN 'INFORMÁTICA'
           ELSE COALESCE(NULLIF(UPPER(TRIM(categoria)), ''), 'SEM CATEGORIA')
       END AS categoria,
       pg_temp.valor_limpo(preco) AS preco
FROM staging.produtos;

CREATE TEMP TABLE vendas_limpas ON COMMIT DROP AS
SELECT NULLIF(TRIM(id_venda), '') AS id_venda,
       pg_temp.data_limpa(data_venda) AS data_venda,
       NULLIF(TRIM(id_cliente), '') AS id_cliente,
       NULLIF(TRIM(id_produto), '') AS id_produto,
       CASE
           WHEN pg_input_is_valid(TRIM(quantidade), 'integer')
               THEN TRIM(quantidade)::integer
       END AS quantidade,
       pg_temp.valor_limpo(valor_unitario) AS valor_unitario
FROM staging.vendas;

CREATE TEMP TABLE vendas_classificadas ON COMMIT DROP AS
SELECT v.*,
       NULLIF(CONCAT_WS(', ',
           CASE WHEN v.id_venda IS NULL THEN 'ID da venda ausente' END,
           CASE WHEN v.data_venda IS NULL THEN 'data ausente ou inválida' END,
           CASE WHEN v.quantidade IS NULL OR v.quantidade <= 0
                THEN 'quantidade ausente ou inválida' END,
           CASE WHEN v.valor_unitario IS NULL
                THEN 'valor unitário ausente ou inválido' END,
           CASE WHEN NOT EXISTS (
                    SELECT 1 FROM clientes_limpos AS c
                    WHERE c.id_cliente = v.id_cliente
                ) THEN 'cliente ausente ou não cadastrado' END,
           CASE WHEN NOT EXISTS (
                    SELECT 1 FROM produtos_limpos AS p
                    WHERE p.id_produto = v.id_produto
                ) THEN 'produto ausente ou não cadastrado' END
       ), '') AS motivo
FROM vendas_limpas AS v;

-- ============================================================
-- LOAD: carregar as dimensões e os itens válidos.
-- ============================================================
TRUNCATE dw.fato_vendas, dw.dim_cliente, dw.dim_produto, dw.dim_tempo;

-- Mantém o cadastro mais recente de cada cliente.
INSERT INTO dw.dim_cliente (
    id_cliente, nome, email, cidade, estado, data_cadastro
)
SELECT DISTINCT ON (id_cliente)
       id_cliente, nome, email, cidade, estado, data_cadastro
FROM clientes_limpos
ORDER BY id_cliente,
         data_cadastro DESC NULLS LAST,
         nome, email, cidade, estado;

INSERT INTO dw.dim_produto (id_produto, nome_produto, categoria, preco)
SELECT id_produto, nome_produto, categoria, preco
FROM produtos_limpos;

INSERT INTO dw.dim_tempo (data_venda, ano, mes, trimestre)
SELECT DISTINCT data_venda,
       EXTRACT(YEAR FROM data_venda)::integer,
       EXTRACT(MONTH FROM data_venda)::integer,
       EXTRACT(QUARTER FROM data_venda)::integer
FROM vendas_classificadas
WHERE motivo IS NULL;

INSERT INTO dw.fato_vendas (
    id_venda, id_cliente, id_produto, id_tempo, quantidade, valor_unitario
)
SELECT v.id_venda, v.id_cliente, v.id_produto, t.id_tempo,
       v.quantidade, v.valor_unitario
FROM vendas_classificadas AS v
JOIN dw.dim_tempo AS t ON t.data_venda = v.data_venda
WHERE v.motivo IS NULL;

-- Conferência: itens importados = itens carregados + itens rejeitados.
SELECT
    (SELECT COUNT(*) FROM dw.dim_cliente) AS clientes_carregados,
    (SELECT COUNT(*) FROM dw.dim_produto) AS produtos_carregados,
    (SELECT COUNT(*) FROM staging.vendas) AS itens_importados,
    (SELECT COUNT(*) FROM dw.fato_vendas) AS itens_carregados,
    (SELECT COUNT(*) FROM vendas_classificadas WHERE motivo IS NOT NULL)
        AS itens_rejeitados;

SELECT id_venda, motivo
FROM vendas_classificadas
WHERE motivo IS NOT NULL
ORDER BY id_venda;

COMMIT;
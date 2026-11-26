BEGIN;

CREATE SCHEMA staging;
CREATE SCHEMA dw;

-- Recebe os dados brutos dos CSVs na ordem dos cabeçalhos.
CREATE TABLE staging.clientes (
    id_cliente text,
    nome text,
    email text,
    cidade text,
    estado text,
    data_cadastro text
);

CREATE TABLE staging.produtos (
    id_produto text,
    nome_produto text,
    categoria text,
    preco text
);

CREATE TABLE staging.vendas (
    id_venda text,
    data_venda text,
    id_cliente text,
    id_produto text,
    quantidade text,
    valor_unitario text
);

-- Dimensões do Data Warehouse.
CREATE TABLE dw.dim_cliente (
    id_cliente text PRIMARY KEY,
    nome text NOT NULL,
    email text,
    cidade text NOT NULL,
    estado text,
    data_cadastro date
);

CREATE TABLE dw.dim_produto (
    id_produto text PRIMARY KEY,
    nome_produto text NOT NULL,
    categoria text NOT NULL,
    preco numeric CHECK (preco >= 0)
);

CREATE TABLE dw.dim_tempo (
    id_tempo integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    data_venda date NOT NULL UNIQUE,
    ano integer NOT NULL,
    mes integer NOT NULL CHECK (mes BETWEEN 1 AND 12),
    trimestre integer NOT NULL CHECK (trimestre BETWEEN 1 AND 4)
);

-- Cada linha representa um item de venda.
CREATE TABLE dw.fato_vendas (
    id_fato bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_venda text NOT NULL,
    id_cliente text NOT NULL REFERENCES dw.dim_cliente (id_cliente),
    id_produto text NOT NULL REFERENCES dw.dim_produto (id_produto),
    id_tempo integer NOT NULL REFERENCES dw.dim_tempo (id_tempo),
    quantidade integer NOT NULL CHECK (quantidade > 0),
    valor_unitario numeric NOT NULL CHECK (valor_unitario >= 0)
);

-- Usuários e permissões.
CREATE USER user_etl;
CREATE USER user_analista;

GRANT CONNECT ON DATABASE lojatudo TO user_etl, user_analista;

GRANT USAGE ON SCHEMA staging, dw TO user_etl;
GRANT SELECT, INSERT, TRUNCATE
    ON ALL TABLES IN SCHEMA staging, dw TO user_etl;

GRANT USAGE ON SCHEMA dw TO user_analista;
GRANT SELECT ON ALL TABLES IN SCHEMA dw TO user_analista;

COMMIT;
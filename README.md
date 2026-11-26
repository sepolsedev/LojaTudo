# LojaTudo – Data Warehouse de Vendas

Atividade Prática de *Armazenamento, manipulação e transformação de dados* (Prof. Cláudio Neves).
Os dados brutos em CSV são limpos e carregados em um Data Warehouse (Modelo Estrela) no PostgreSQL.

## Estrutura

| Pasta / arquivo | Fase | Conteúdo |
|---|---|---|
| `diagramas/` | 1 – Modelagem | DER normalizado (OLTP) e Modelo Estrela (OLAP), em PNG e PDF |
| `sql/01_estrutura.sql` | 2 – Implementação e Segurança | Schemas `staging` e `dw`, tabelas com PK/FK/NOT NULL, usuários `user_etl` e `user_analista` |
| `sql/02_etl.sql` | 3 – ETL | Importação dos CSVs, limpeza (TRIM, UPPER, datas, nulos) e carga com INSERT INTO ... SELECT |
| `sql/03_analises.sql` | 4 – Análise de Negócio | As 5 consultas comentadas |
| `evidencias/` | 4 | Prints das respostas das 5 perguntas |
| `dados/` | — | CSVs de origem (clientes, produtos, vendas) |

## Como executar (PostgreSQL)

1. Crie o banco: `CREATE DATABASE lojatudo;`
2. Como `postgres`, execute `sql/01_estrutura.sql`.
3. Como `user_etl`, execute `sql/02_etl.sql` (no psql, a partir desta pasta raiz; no DBeaver, importe os CSVs pelo assistente e comente as linhas `\copy`).
4. Como `user_analista` (somente leitura), execute `sql/03_analises.sql`.

## Perguntas respondidas

1. Faturamento total por mês e ano
2. Os 5 produtos mais vendidos em quantidade e o valor gerado por eles
3. Média de gasto por cliente, por cidade (clientes com mais de 1 compra)
4. Categoria com maior crescimento no último trimestre fechado em relação ao anterior
5. Clientes cadastrados que nunca compraram

# Guia de execução

Ordem para rodar tudo do zero no MySQL Workbench. Sempre conectado como `root`.

## Antes de começar

- MySQL 8 (as roles e o CHECK precisam da versão 8).
- Para popular o banco: `SET GLOBAL local_infile = 1;` e `OPT_LOCAL_INFILE=1` na conexão (detalhes em `1-banco_original/COMO_POPULAR.md`).

## Passo a passo

| # | Arquivo | O que fazer | O que esperar |
|---|---|---|---|
| 1 | `1-banco_original/criar_banco.sql` | executar tudo | banco `museutrezemaio2` criado |
| 2 | `1-banco_original/popular_banco.sql` | executar tudo | 1000 itens e 300 exemplares |
| 3 | `3-testes/antes.sql` | executar tudo | situação original (ver `RESULTADOS.md`) |
| 4 | `melhorias.sql` | executar tudo | sem erros; a massa de teste demora alguns segundos |
| 5 | `3-testes/depois.sql` | executar **uma linha por vez** | as linhas "DEVE DAR ERRO" falham de propósito |
| 6 | testes com os usuários | conexões novas, comandos abaixo | permissões de cada usuário |

Pelo terminal, dentro desta pasta:

```
mysql -uroot -p --default-character-set=utf8mb4 < melhorias.sql
```

## O que o melhorias.sql faz

O arquivo tem 4 partes marcadas com `-- >>> m1`, `m2`, `m3`, `massa` e `m4`. Dá para rodar uma parte por vez, mas na ordem.

| Parte | O que cria |
|---|---|
| m1 | PK composta nas junções e CHECK em item_acervo, livro, revista, colaborador e usuario |
| m2 | view `vw_inconsistencia_status`, correção dos 99 itens em transação, 6 triggers e a procedure `sp_alterar_status_item` |
| m3 | views `vw_catalogo_publico` e `vw_itens_sem_exemplar`, 3 roles e 3 usuários |
| massa | 100.000 linhas na tabela `acesso`, só para o EXPLAIN da m4 |
| m4 | 3 índices e a remoção de um índice repetido em `exemplar` |

## Testes da m3 com os usuários

Abrir uma conexão para cada usuário (ou `mysql -u<usuario> -p`).

| Usuário | Senha | Comando | Esperado |
|---|---|---|---|
| `relatorio_museu` | `Rel#Museu2026` | `SELECT COUNT(*) FROM museutrezemaio2.vw_catalogo_publico;` | funciona |
| `relatorio_museu` | | `SELECT email, senha FROM museutrezemaio2.usuario;` | erro 1142 |
| `app_museu` | `App#Museu2026` | `UPDATE museutrezemaio2.item_acervo SET idioma = 'Português' WHERE id_item_acervo = 1;` | funciona |
| `app_museu` | | `DELETE FROM museutrezemaio2.item_acervo WHERE id_item_acervo = 1;` | erro 1142 |
| `app_museu` | | `DROP TABLE museutrezemaio2.acesso;` | erro 1142 |
| `dba_museu` | `Dba#Museu2026` | qualquer comando no banco | funciona |

As senhas são de teste. Em uso real, trocar no `melhorias.sql` antes de rodar.

## Cuidados

- O `depois.sql` altera alguns dados (status do item 1, item da procedure). Para repetir o teste, comece do zero.
- Se o Workbench der erro 1175, o `melhorias.sql` já tem `SET SQL_SAFE_UPDATES = 0` no começo.
- A massa de teste pode ser apagada depois com `TRUNCATE TABLE acesso;`.

## Recomeçar do zero

1. Rodar `resetar_banco.sql` (apaga o banco, as roles e os usuários).
2. Voltar ao passo 1.

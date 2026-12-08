# Resultados dos testes

Rodado em 08/12/2026 num MySQL 8.4 limpo: `criar_banco.sql`, `popular_banco.sql`, `antes.sql`, `melhorias.sql`, `depois.sql` e os testes com os 3 usuários, nessa ordem. O `melhorias.sql` terminou sem nenhum erro.

## Resumo

| Melhoria | Antes | Depois |
|---|---|---|
| m1 Integridade | aceita assunto repetido e status inválido | recusa (erros 1062 e 3819) |
| m2 status e ativo | 99 itens contraditórios | 0 itens, mantidos por triggers |
| m3 Catálogo e acessos | só o root; 499 notas privadas expostas | view com 0 notas privadas; usuários com permissão mínima |
| m4 Índices | `type = ALL`, lendo a tabela toda | `range`, `fulltext` e `ref` |

## m1 - Integridade

| Teste | Antes | Depois |
|---|---|---|
| inserir assunto repetido no item 1 | aceitou (1 par repetido) | erro 1062, chave duplicada |
| status `'Perdido'` | aceitou | erro 3819 (`chk_item_status`) |
| `numero_paginas = -5` | não testado | erro 3819 (`chk_item_paginas`) |
| ISBN `'123'` | não testado | erro 3819 (`chk_livro_isbn`) |
| status `'Restauração'` (válido) | aceitou | aceitou |

Antes de aplicar, os dados atuais já estavam todos dentro das regras (as 9 verificações deram 0), então os `ALTER TABLE` não falharam.

## m2 - status e ativo

| Teste | Antes | Depois |
|---|---|---|
| inativos com `ativo = 1` | 62 | 0 |
| disponíveis com `ativo = 0` | 37 | 0 |
| linhas em `vw_inconsistencia_status` | 99 | 0 |
| `CALL sp_alterar_status_item(801, 'Inativo')` | | status Inativo, `ativo_filha = 0`, `exemplares_ativos = 0` |
| `CALL sp_alterar_status_item(801, 'Ativo')` | | status Ativo, `ativo_filha = 1` |
| `CALL sp_alterar_status_item(801, 'Perdido')` | | erro 3819, nada muda |
| `UPDATE livro SET ativo = 0` no item 1 | | status do item vira `Inativo` |
| `UPDATE exemplar SET ativo = 1` em item inativo | | erro 1644, "Não é possível ter exemplar ativo de um item inativo." |

## m3 - Catálogo e acessos

| Teste | Antes | Depois |
|---|---|---|
| usuários além do root | nenhum | `app_museu`, `relatorio_museu`, `dba_museu` |
| notas privadas visíveis | 499 | 0 na view |
| itens em `vw_catalogo_publico` | | 935 (198 com nota pública) |
| itens em `vw_itens_sem_exemplar` | | 733 |

Testes feitos logado como cada usuário:

| Usuário | Comando | Resultado |
|---|---|---|
| `relatorio_museu` | SELECT nas duas views | funcionou |
| `relatorio_museu` | SELECT em `usuario` | erro 1142 |
| `relatorio_museu` | SELECT em `item_acervo` | erro 1142 |
| `app_museu` | UPDATE em `item_acervo` | funcionou (1 linha) |
| `app_museu` | DELETE em `item_acervo` | erro 1142 |
| `app_museu` | DROP TABLE `acesso` | erro 1142 |
| `dba_museu` | SELECT em `usuario` | funcionou |

O `relatorio_museu` só tem permissão nas views e mesmo assim consegue lê-las, porque a view roda com a permissão de quem a criou (padrão do MySQL).

## m4 - Índices

Com 100.000 linhas em `acesso` (massa de teste) e 1000 em `item_acervo`.

| Consulta | Antes | Depois |
|---|---|---|
| título com `LIKE '%Abolição%'` | `ALL`, 1000 linhas | - |
| busca com `MATCH ... AGAINST` | - | `fulltext`, índice `ftx_item_titulo` |
| tipo = 'Livro' e status = 'Restauração' | `ALL`, 1000 linhas | `ref`, índice `idx_item_tipo_status`, 43 linhas |
| acessos dos últimos 30 dias | - | `range`, índice `idx_acesso_data_hora` |

A busca antiga (`LIKE`) e a nova (`MATCH`) acharam os mesmos 48 itens.

## Observações

- Os testes rodaram uma vez, num banco limpo. Rodar o `melhorias.sql` duas vezes seguidas não foi testado.
- O `depois.sql` muda o status dos itens 1 e 801 durante os testes e termina os dois como `Ativo`.

# Roteiro para o professor — Banco do Museu Treze de Maio

**Slides do pitch:** abra `apresentacao/slides.html` no navegador (setas para passar, `N` mostra as notas de quem fala, `F` tela cheia, Ctrl+P salva em PDF). Os painéis mostram a saída real do MySQL. Leonardo fala nos slides 1 a 5 e João nos 6 a 10.

Sem Workbench: o ambiente é MySQL 8.0 em Docker. Dois jeitos de mostrar:

- **Terminal (recomendado):** `bash apresentacao/rodar_demo.sh` zera tudo, roda as 5 partes e grava `3-testes/evidencias/demo_apresentacao.txt` (cada comando aparece acima do seu resultado; os `ERROR` são o banco barrando).
- **Visual:** `cd docker && docker compose up -d` e abra **http://localhost:8080** (Adminer). Servidor `db`, usuário `root`, senha `museu_root_2026`, banco `museutrezemaio2`. Menu *Comando SQL* para colar consultas.

Para mostrar o "antes" ao vivo: `cd docker && ./museu.sh resetar && ./museu.sh subir` (banco original, sem melhorias).

## 1. Como o banco se comporta naturalmente (original)
O banco foi gerado pelo Hibernate; as regras de negócio vivem no Java. Direto no SQL, ele aceita tudo:

| Tentativa | Resultado no original |
|---|---|
| Mesmo assunto ligado 2x ao mesmo item | aceito (`vezes = 2`) — junções sem PK |
| `status = 'Perdido'`, `'ativo'`, páginas `-5`, ISBN `'123'`, mês `13` | aceitos |
| usuário com senha `123456` em texto puro e perfil `QUALQUER` | aceito |
| 99 itens contraditórios (37 disponíveis com `ativo=0`, 62 inativos com `ativo=1`) | existem hoje |
| notas privadas (`visibilidade_notas=0`) | 499 legíveis por qualquer `SELECT` |
| `DELETE` físico | permitido (contraria a exclusão lógica) |
| usuários do servidor | só `root`: aplicação com poder total |

## 2. Melhorias: o que fizeram e por quê

**m1 — Integridade** (PK composta nas junções + 11 CHECKs). *Por quê:* regra no banco vale para qualquer caminho (app, script, Workbench); a validação Java só vale para quem passa pela aplicação. *Evitou:* duplicatas (erro 1062) e valores inválidos (erro 3819 com o nome da constraint), inclusive senha em texto puro. Detalhe técnico: `BINARY` nos CHECKs, porque a collation `ai_ci` aceitaria `'ativo'` e `'Restauracao'`.

**m2 — Consistência status × ativo** (view de diagnóstico, correção em transação, 6 triggers, procedure). *Por quê:* duas "fontes da verdade" discordavam em 99 itens e não dá para remover uma coluna sem quebrar o Hibernate. Regra adotada: status manda. *Resultado:* 99 → 0, e continua 0 depois de inativar 19 itens num único UPDATE. A procedure faz rollback em erro. Detalhe técnico: o MySQL proíbe trigger alterar a tabela que disparou o comando (erro 1442); o trigger só atualiza a filha se ela estiver diferente.

**m3 — Catálogo e acessos** (views + papéis/usuários de menor privilégio). *Por quê:* notas privadas e hashes de senha ficavam abertos a qualquer conexão. *Resultado:* catálogo com 935 itens e só as 198 notas públicas; `relatorio_museu` recebe erro 1142 em `item_acervo` e `usuario`; `app_museu` atualiza e chama a procedure, mas recebe 1142 em `DELETE` de item e `DROP TABLE`.

**m4 — Índices (bônus de desempenho).** Índices em `acesso(data_hora)`, FULLTEXT no título, `(tipo,status)`, e remoção do UNIQUE redundante de `exemplar`. *Resultado:* os `EXPLAIN` passam de varredura completa (`type=ALL`) para uso de índice: acessos dos últimos 30 dias lê ~14.770 linhas em vez de 99.820 (`range`); busca por título lê 1 linha em vez de 1.000 (`fulltext`); `tipo`+`status` lê 42 em vez de 1.000 (`ref`); `LIKE` e `MATCH` dão a mesma contagem (48/48).

## 3. Limitações para citar
- Depende de MySQL ≥ 8.0.16 (antes disso o CHECK é ignorado sem erro).
- Com `ddl-auto=update` o Hibernate precisa de ALTER/CREATE; em produção usar `validate` e o `dba_museu` para mudar estrutura.
- O CHECK de senha supõe BCrypt puro (`$2a$...`); com prefixo `{bcrypt}` seria recusado.

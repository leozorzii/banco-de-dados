# Trabalho extensionista — Banco do Museu Treze de Maio (MySQL 8)

Análise do banco `museutrezemaio2` (Spring Boot + Hibernate) e 4 melhorias aplicadas com o conteúdo da disciplina: restrições de integridade, views, triggers, procedures, transações, gerenciamento de acessos e índices.

## Estrutura

```
trabalho-museu/
├── 1-banco_original/   ANTES: criar_banco.sql, popular_banco.sql, dados, dicionário (arquivos do professor, sem alteração)
├── 2-melhorias/        DEPOIS: melhorias.sql (m1 a m4 em um arquivo) e resetar_banco.sql
├── 3-testes/           antes.sql e depois.sql (como era e como fica, com o resultado esperado) + evidencias/
├── apresentacao/       slides.html (pitch), roteiro e demonstração
└── docker/             MySQL 8 em Docker, só para testar (não faz parte da entrega)
```

Vai usar em sala de aula? Veja o passo a passo em [SALA_DE_AULA.md](SALA_DE_AULA.md).

## Como aplicar (Workbench)

1. Rodar `1-banco_original/criar_banco.sql` e depois `popular_banco.sql` (ver `COMO_POPULAR.md`). Este é o banco **antes**.
2. Rodar `3-testes/antes.sql` para registrar a situação original.
3. Rodar `2-melhorias/melhorias.sql` inteiro, conectado como `root`. Este é o banco **depois**.
4. Rodar `3-testes/depois.sql` (as linhas marcadas "DEVE DAR ERRO" falham de propósito; rode uma por vez).
5. Para recomeçar: `2-melhorias/resetar_banco.sql` e voltar ao passo 1.

Pelo terminal, dentro de `2-melhorias/`: `mysql -uroot -p --default-character-set=utf8mb4 < melhorias.sql`.

## As melhorias

| # | Situação identificada | Solução | Conteúdo da aula | Validação |
|---|---|---|---|---|
| 1 | O banco aceita par repetido nas junções, status `Perdido`, páginas `-5`, ISBN `123`, senha em texto puro | PK composta nas junções e 11 CHECKs | Restrições de integridade | Os mesmos comandos dão erro 1062/3819 |
| 2 | `status` e `ativo` se contradizem em 99 itens (37 disponíveis com `ativo = 0`, 62 inativos com `ativo = 1`) | View de diagnóstico, correção em transação, triggers e procedure `sp_alterar_status_item` | Views, transações, triggers, procedures | View passa de 99 para 0 linhas e continua 0 após novas alterações |
| 3 | 499 notas privadas ficam legíveis e qualquer conexão vê todas as tabelas, inclusive `usuario` | View `vw_catalogo_publico` e roles `app`, `relatório` e `admin` com o mínimo de permissão | Views, gerenciamento de acessos | `relatorio_museu` e `app_museu` recebem erro 1142 onde não devem acessar |
| 4 | Consultas por data, título e tipo/status leem a tabela inteira | Índice comum, FULLTEXT e índice composto; remove índice repetido | Índices | `EXPLAIN` antes (`ALL`) e depois (`range`, `fulltext`, `ref`) |

Benefícios: dados consistentes para qualquer caminho de acesso (aplicação, script ou Workbench), notas privadas protegidas, menor risco de exclusão ou alteração indevida e consultas mais rápidas conforme o acervo crescer.

Limitações: precisa de MySQL 8.0.16 ou mais novo (antes o CHECK é ignorado); o CHECK da senha aceita só hash BCrypt puro (`$2a$...`); com `ddl-auto=update` o Hibernate precisa de permissão de ALTER, por isso `app_museu` não a tem (usar `dba_museu` para mudar estrutura).

## Docker (opcional, para testar)

Precisa do Docker Desktop. Dentro de `docker/` (no PowerShell use `.\museu.ps1`, no Git Bash `./museu.sh`):

| Passo | Comando |
|---|---|
| Subir e popular o banco | `./museu.sh subir` |
| Testes antes | `./museu.sh antes` |
| Aplicar melhorias.sql | `./museu.sh aplicar` |
| Testes depois | `./museu.sh testar` |
| Zerar tudo | `./museu.sh resetar` |
| Sequência completa (ensaio) | `./museu.sh tudo` |

As saídas ficam em `3-testes/evidencias/`. Os testes de depois alteram dados: para repetir, `resetar`, `subir` e `aplicar`.

Conexão pelo Workbench: host `127.0.0.1`, porta `3307`, usuário `root`, senha `museu_root_2026` (arquivo `docker/.env`). Também há o Adminer em http://localhost:8080. Os usuários da m3 são `@'localhost'`; para usá-los de fora do container, rode `docker/extra_usuarios_remotos.sql` depois da m3.

`docker/init/02_popular_banco.sql` é o `popular_banco.sql` original com uma única troca: `LOAD DATA LOCAL INFILE` vira `LOAD DATA INFILE '/dados/dados_museu.json'` (servidor lê o arquivo montado no container).

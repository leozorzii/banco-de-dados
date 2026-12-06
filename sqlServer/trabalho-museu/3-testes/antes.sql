-- TESTES ANTES das melhorias (banco original, sem m1 a m4)
-- usa ROLLBACK, então não altera os dados
-- depois das melhorias, rode o depois.sql
USE museutrezemaio2;

-- MELHORIA 1 - Integridade
-- antes: o banco aceita assunto repetido no mesmo item e status inválido
-- depois: dá erro (veja depois.sql)
START TRANSACTION;
SELECT id_assunto FROM item_acervo_assunto WHERE id_item_acervo = 1 LIMIT 1 INTO @a;
INSERT INTO item_acervo_assunto (id_item_acervo, id_assunto) VALUES (1, @a);
SELECT COUNT(*) AS assuntos_repetidos          -- esperado: 1 (repetiu)
FROM (SELECT 1 FROM item_acervo_assunto GROUP BY id_item_acervo, id_assunto HAVING COUNT(*) > 1) d;
UPDATE item_acervo SET status = 'Perdido' WHERE id_item_acervo = 1;
SELECT status FROM item_acervo WHERE id_item_acervo = 1;   -- esperado: Perdido (aceitou)
ROLLBACK;

-- confere se os dados atuais violam as regras da m1 (tudo deve dar 0, senão o ALTER falha)
SELECT
 (SELECT COUNT(*) FROM (SELECT 1 FROM item_acervo_assunto GROUP BY id_item_acervo, id_assunto HAVING COUNT(*)>1) d)      AS dup_assunto,
 (SELECT COUNT(*) FROM (SELECT 1 FROM item_acervo_colaborador GROUP BY id_item_acervo, id_colaborador HAVING COUNT(*)>1) d) AS dup_colab,
 (SELECT COUNT(*) FROM item_acervo WHERE BINARY status NOT IN ('Ativo','Inativo','Restauração'))         AS status_invalido,
 (SELECT COUNT(*) FROM item_acervo WHERE BINARY tipo   NOT IN ('Livro','Revista','Jornal'))              AS tipo_invalido,
 (SELECT COUNT(*) FROM item_acervo WHERE numero_paginas NOT BETWEEN 0 AND 99999)                         AS paginas_invalidas,
 (SELECT COUNT(*) FROM livro   WHERE isbn IS NOT NULL AND REPLACE(isbn,'-','') NOT REGEXP '^([0-9]{9}[0-9X]|[0-9]{13})$') AS isbn_invalido,
 (SELECT COUNT(*) FROM revista WHERE issn IS NOT NULL AND issn NOT REGEXP '^[0-9]{4}-?[0-9]{3}[0-9X]$') AS issn_invalido,
 (SELECT COUNT(*) FROM revista WHERE mes NOT BETWEEN 1 AND 12)                                           AS mes_invalido,
 (SELECT COUNT(*) FROM colaborador WHERE BINARY tipo NOT IN ('Autor','Colaborador','Editor','Ilustrador','Organizador','Tradutor','Outro')) AS colab_tipo_invalido;

-- MELHORIA 2 - Status e ativo
-- antes: 99 itens com status e ativo contraditórios
-- depois: 0 itens
SELECT
  SUM(i.status = 'Inativo'  AND COALESCE(l.ativo, r.ativo, j.ativo) = 1) AS inativo_com_ativo1,      -- esperado: 62
  SUM(i.status <> 'Inativo' AND COALESCE(l.ativo, r.ativo, j.ativo) = 0) AS disponivel_com_ativo0    -- esperado: 37
FROM item_acervo i
LEFT JOIN livro   l ON l.id_item_acervo = i.id_item_acervo
LEFT JOIN revista r ON r.id_item_acervo = i.id_item_acervo
LEFT JOIN jornal  j ON j.id_item_acervo = i.id_item_acervo;

-- MELHORIA 3 - Acessos
-- antes: só existe o root e as notas privadas ficam visíveis
-- depois: usuários com permissão mínima e view só com notas públicas
SELECT user, host FROM mysql.user WHERE user NOT LIKE 'mysql.%';          -- esperado: só root
SELECT COUNT(*) AS notas_privadas_expostas     -- esperado: 499
FROM item_acervo
WHERE visibilidade_notas = 0 AND notas IS NOT NULL;

-- MELHORIA 4 - Índices
-- antes: as consultas leem a tabela toda (type = ALL)
-- depois: usam índice (veja depois.sql)
-- (a tabela acesso só tem dados depois da massa de teste do melhorias.sql; veja o EXPLAIN no depois.sql)
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE titulo LIKE '%Abolição%';
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE tipo = 'Livro' AND status = 'Restauração';

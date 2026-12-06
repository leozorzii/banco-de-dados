-- TESTES DEPOIS das melhorias (rode depois de m1 a m4, como root)
-- as linhas "DEVE DAR ERRO" falham de propósito: rode uma por vez
-- os testes mexem em alguns dados; para repetir, rode resetar_banco.sql e aplique tudo de novo
USE museutrezemaio2;
SET NAMES utf8mb4;

-- MELHORIA 1 - Integridade
-- antes: aceitava assunto repetido e status inválido
-- depois: o banco recusa
SELECT id_assunto FROM item_acervo_assunto WHERE id_item_acervo = 1 LIMIT 1 INTO @a;
INSERT INTO item_acervo_assunto (id_item_acervo, id_assunto) VALUES (1, @a);   -- DEVE DAR ERRO 1062
UPDATE item_acervo SET status = 'Perdido' WHERE id_item_acervo = 1;            -- DEVE DAR ERRO 3819
UPDATE item_acervo SET numero_paginas = -5 WHERE id_item_acervo = 1;           -- DEVE DAR ERRO 3819
UPDATE livro SET isbn = '123' WHERE id_item_acervo = 1;                        -- DEVE DAR ERRO 3819
-- valor válido continua funcionando
UPDATE item_acervo SET status = 'Restauração' WHERE id_item_acervo = 1;
SELECT status FROM item_acervo WHERE id_item_acervo = 1;                       -- esperado: Restauração
UPDATE item_acervo SET status = 'Ativo' WHERE id_item_acervo = 1;

-- MELHORIA 2 - Status e ativo
-- antes: 99 itens contraditórios
-- depois: 0, e os triggers mantêm assim
SELECT COUNT(*) AS inconsistencias FROM vw_inconsistencia_status;              -- esperado: 0
-- a procedure muda o status e os triggers ajustam o resto
SELECT e.id_acervo INTO @id
FROM exemplar e JOIN item_acervo i ON i.id_item_acervo = e.id_acervo
WHERE e.ativo = 1 AND i.status = 'Ativo' LIMIT 1;
CALL sp_alterar_status_item(@id, 'Inativo');   -- esperado: ativo_filha = 0 e exemplares_ativos = 0
CALL sp_alterar_status_item(@id, 'Ativo');     -- esperado: ativo_filha = 1
CALL sp_alterar_status_item(@id, 'Perdido');   -- DEVE DAR ERRO 3819 (nada muda)
-- inativar pela tabela filha muda o status do item
UPDATE livro SET ativo = 0 WHERE id_item_acervo = 1;
SELECT status FROM item_acervo WHERE id_item_acervo = 1;                       -- esperado: Inativo
UPDATE exemplar SET ativo = 1 WHERE id_acervo = 1;                             -- DEVE DAR ERRO 1644
UPDATE livro SET ativo = 1 WHERE id_item_acervo = 1;

-- MELHORIA 3 - Acessos
-- antes: só o root e as notas privadas visíveis
-- depois: view sem notas privadas e usuários com permissão mínima
SELECT COUNT(*) AS notas_privadas_na_view      -- esperado: 0
FROM vw_catalogo_publico v JOIN item_acervo i ON i.id_item_acervo = v.id
WHERE i.visibilidade_notas = 0 AND v.notas IS NOT NULL;
-- teste com os usuários (outra conexão ou: mysql -u<usuario> -p)
-- relatorio_museu (senha Rel#Museu2026):
--   SELECT COUNT(*) FROM museutrezemaio2.vw_catalogo_publico;     -- funciona
--   SELECT email, senha FROM museutrezemaio2.usuario;             -- erro 1142
-- app_museu (senha App#Museu2026):
--   UPDATE museutrezemaio2.item_acervo SET idioma = 'Português' WHERE id_item_acervo = 1;  -- funciona
--   DELETE FROM museutrezemaio2.item_acervo WHERE id_item_acervo = 1;                      -- erro 1142
--   DROP TABLE museutrezemaio2.acesso;                                                     -- erro 1142

-- MELHORIA 4 - Índices
-- antes: type = ALL (lia a tabela toda)
-- depois: usa índice
EXPLAIN SELECT COUNT(*) FROM acesso WHERE data_hora >= NOW() - INTERVAL 30 DAY;   -- range
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo
WHERE MATCH(titulo, subtitulo) AGAINST ('Abolição' IN NATURAL LANGUAGE MODE);      -- fulltext
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo
WHERE tipo = 'Livro' AND status = 'Restauração';                                  -- ref
-- a busca nova acha os mesmos itens da antiga
SELECT (SELECT COUNT(*) FROM item_acervo WHERE titulo LIKE '%Abolição%' OR subtitulo LIKE '%Abolição%') AS com_like,
       (SELECT COUNT(*) FROM item_acervo WHERE MATCH(titulo, subtitulo) AGAINST ('Abolição' IN NATURAL LANGUAGE MODE)) AS com_match;  -- 48 e 48

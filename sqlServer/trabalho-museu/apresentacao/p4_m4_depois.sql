USE museutrezemaio2;
SET NAMES utf8mb4;
SELECT '--- m4 DEPOIS: com índice' AS demo;
EXPLAIN SELECT COUNT(*) FROM acesso WHERE data_hora >= NOW() - INTERVAL 30 DAY;
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE MATCH(titulo, subtitulo) AGAINST ('Abolição' IN NATURAL LANGUAGE MODE);
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE tipo = 'Livro' AND status = 'Restauração';
SELECT (SELECT COUNT(*) FROM item_acervo WHERE titulo LIKE '%Abolição%' OR subtitulo LIKE '%Abolição%') AS com_like,
       (SELECT COUNT(*) FROM item_acervo WHERE MATCH(titulo, subtitulo) AGAINST ('Abolição' IN NATURAL LANGUAGE MODE)) AS com_match;

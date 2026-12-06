USE museutrezemaio2;
SET NAMES utf8mb4;
SELECT '--- m4 ANTES: sem índice (type = ALL)' AS demo;
EXPLAIN SELECT COUNT(*) FROM acesso WHERE data_hora >= NOW() - INTERVAL 30 DAY;
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE titulo LIKE '%Abolição%';
EXPLAIN SELECT id_item_acervo, titulo FROM item_acervo WHERE tipo = 'Livro' AND status = 'Restauração';

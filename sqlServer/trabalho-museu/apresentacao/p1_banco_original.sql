USE museutrezemaio2;
SET NAMES utf8mb4;
SELECT '--- 1.1 Quem existe no servidor? Só o root (a aplicação conecta com poder total)' AS demo;
SELECT user, host FROM mysql.user WHERE user NOT LIKE 'mysql.%';
SELECT '--- 1.2 Junção sem PK: o mesmo assunto pode ser ligado 2x ao mesmo item' AS demo;
START TRANSACTION;
SELECT id_assunto FROM item_acervo_assunto WHERE id_item_acervo = 1 LIMIT 1 INTO @a;
INSERT INTO item_acervo_assunto (id_item_acervo, id_assunto) VALUES (1, @a);
SELECT id_item_acervo, id_assunto, COUNT(*) AS vezes FROM item_acervo_assunto WHERE id_item_acervo=1 GROUP BY 1,2 HAVING COUNT(*)>1;
ROLLBACK;
SELECT '--- 1.3 Valores inválidos são aceitos (tudo com ROLLBACK, nada fica gravado)' AS demo;
START TRANSACTION;
UPDATE item_acervo SET status = 'Perdido' WHERE id_item_acervo = 1;
SELECT id_item_acervo, status FROM item_acervo WHERE id_item_acervo = 1;
UPDATE item_acervo SET status = 'ativo' WHERE id_item_acervo = 1;
SELECT status FROM item_acervo WHERE id_item_acervo = 1;
UPDATE item_acervo SET numero_paginas = -5 WHERE id_item_acervo = 1;
SELECT numero_paginas FROM item_acervo WHERE id_item_acervo = 1;
UPDATE livro SET isbn = '123' WHERE id_item_acervo = 1;
SELECT isbn FROM livro WHERE id_item_acervo = 1;
UPDATE revista SET mes = 13 WHERE id_item_acervo = (SELECT MIN(id_item_acervo) FROM (SELECT id_item_acervo FROM revista) r);
SELECT MAX(mes) AS maior_mes FROM revista;
INSERT INTO usuario (ativo,email,nome,senha,sobrenome,tipo) VALUES (1,'x@x.com','Teste','123456','Silva','QUALQUER');
SELECT email, senha, tipo FROM usuario;
ROLLBACK;
SELECT '--- 1.4 status x ativo: o mesmo item é "disponível" ou "excluído" conforme a coluna consultada' AS demo;
SELECT CASE WHEN i.status='Inativo' THEN 'status=Inativo, mas ativo=1' ELSE 'status disponível, mas ativo=0' END AS problema, COUNT(*) AS itens
FROM item_acervo i LEFT JOIN livro l ON l.id_item_acervo=i.id_item_acervo LEFT JOIN revista r ON r.id_item_acervo=i.id_item_acervo LEFT JOIN jornal j ON j.id_item_acervo=i.id_item_acervo
WHERE (i.status='Inativo' AND COALESCE(l.ativo,r.ativo,j.ativo)=1) OR (i.status<>'Inativo' AND COALESCE(l.ativo,r.ativo,j.ativo)=0)
GROUP BY 1;
SELECT i.id_item_acervo, i.titulo, i.status, COALESCE(l.ativo,r.ativo,j.ativo)+0 AS ativo_filha
FROM item_acervo i LEFT JOIN livro l ON l.id_item_acervo=i.id_item_acervo LEFT JOIN revista r ON r.id_item_acervo=i.id_item_acervo LEFT JOIN jornal j ON j.id_item_acervo=i.id_item_acervo
WHERE i.status='Inativo' AND COALESCE(l.ativo,r.ativo,j.ativo)=1 LIMIT 3;
SELECT '--- 1.5 Notas marcadas como privadas são lidas por qualquer conexão com SELECT' AS demo;
SELECT id_item_acervo, visibilidade_notas+0 AS publica, LEFT(notas,60) AS notas FROM item_acervo WHERE visibilidade_notas=0 AND notas IS NOT NULL LIMIT 3;
SELECT COUNT(*) AS notas_privadas_expostas FROM item_acervo WHERE visibilidade_notas=0 AND notas IS NOT NULL;
SELECT '--- 1.6 Exclusão física é permitida (o projeto diz que a exclusão é lógica)' AS demo;
START TRANSACTION;
DELETE FROM item_acervo_assunto WHERE id_item_acervo = 1;
SELECT COUNT(*) AS ligacoes_do_item1_depois_do_delete FROM item_acervo_assunto WHERE id_item_acervo=1;
ROLLBACK;

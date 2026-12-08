-- MELHORIAS DO BANCO DO MUSEU
USE museutrezemaio2;
SET NAMES utf8mb4;
SET SQL_SAFE_UPDATES = 0;   -- sem isso o Workbench dá erro 1175 nos UPDATE com JOIN

-- MELHORIA 1 - Integridade (chaves primárias e CHECK)
-- antes: aceita par repetido nas junções e valores inválidos
-- depois: recusa

-- PK composta nas tabelas de junção
ALTER TABLE item_acervo_assunto
  ADD CONSTRAINT pk_item_acervo_assunto PRIMARY KEY (id_item_acervo, id_assunto);

ALTER TABLE item_acervo_colaborador
  ADD CONSTRAINT pk_item_acervo_colaborador PRIMARY KEY (id_item_acervo, id_colaborador);

-- CHECK em item_acervo
-- BINARY porque a collation ignora maiúscula e acento, então 'ativo' passaria
ALTER TABLE item_acervo
  ADD CONSTRAINT chk_item_status  CHECK (BINARY status IN ('Ativo','Inativo','Restauração')),
  ADD CONSTRAINT chk_item_tipo    CHECK (BINARY tipo   IN ('Livro','Revista','Jornal')),
  ADD CONSTRAINT chk_item_paginas CHECK (numero_paginas BETWEEN 0 AND 99999);

ALTER TABLE livro
-- de 1 a 9999 por qye mysql nao aceita CURDATE() dentro de CHECK
  ADD CONSTRAINT chk_livro_ano  CHECK (ano_publicacao BETWEEN 1 AND 9999),
  ADD CONSTRAINT chk_livro_isbn CHECK (isbn IS NULL OR REPLACE(isbn,'-','') REGEXP '^([0-9]{9}[0-9X]|[0-9]{13})$');

ALTER TABLE revista
  ADD CONSTRAINT chk_revista_ano  CHECK (ano BETWEEN 1 AND 9999),
  ADD CONSTRAINT chk_revista_mes  CHECK (mes BETWEEN 1 AND 12),
  ADD CONSTRAINT chk_revista_issn CHECK (issn IS NULL OR issn REGEXP '^[0-9]{4}-?[0-9]{3}[0-9X]$');

ALTER TABLE colaborador
  ADD CONSTRAINT chk_colab_tipo CHECK (BINARY tipo IN ('Autor','Colaborador','Editor','Ilustrador','Organizador','Tradutor','Outro'));

-- usuario: tipo válido e senha em hash BCrypt (60 caracteres)
ALTER TABLE usuario
  ADD CONSTRAINT chk_usuario_tipo  CHECK (BINARY tipo IN ('ADMIN','BIBLIOTECARIO')),
  ADD CONSTRAINT chk_usuario_senha CHECK (CHAR_LENGTH(senha) = 60 AND senha REGEXP '^[$]2[aby][$][0-9]{2}[$]');


-- MELHORIA 2 - status e ativo (view, transação, triggers e procedure)
-- problema: item_acervo.status e o ativo das tabelas filhas se contradizem em 99 itens
-- solução: o status é o que vale. A view lista os errados, a transação corrige e os triggers mantêm
--   status 'Inativo' -> ativo = 0 na filha e nos exemplares
--   status 'Ativo' / 'Restauração' -> ativo = 1 na filha

-- 1 - view com os itens inconsistentes
CREATE OR REPLACE VIEW vw_inconsistencia_status AS
SELECT i.id_item_acervo, i.tipo, i.titulo, i.status,
       COALESCE(l.ativo, r.ativo, j.ativo) + 0 AS ativo_filha,
       (SELECT COUNT(*) FROM exemplar e
         WHERE e.id_acervo = i.id_item_acervo AND e.ativo = 1) AS exemplares_ativos,
       CASE
         WHEN i.status = 'Inativo' AND COALESCE(l.ativo, r.ativo, j.ativo) = 1 THEN 'Inativo, mas ativo = 1'
         WHEN i.status <> 'Inativo' AND COALESCE(l.ativo, r.ativo, j.ativo) = 0 THEN 'Disponível, mas ativo = 0'
         ELSE 'Inativo com exemplar ativo'
       END AS problema
FROM item_acervo i
LEFT JOIN livro   l ON l.id_item_acervo = i.id_item_acervo
LEFT JOIN revista r ON r.id_item_acervo = i.id_item_acervo
LEFT JOIN jornal  j ON j.id_item_acervo = i.id_item_acervo
WHERE (i.status =  'Inativo' AND COALESCE(l.ativo, r.ativo, j.ativo) = 1)
   OR (i.status <> 'Inativo' AND COALESCE(l.ativo, r.ativo, j.ativo) = 0)
   OR (i.status =  'Inativo' AND EXISTS (SELECT 1 FROM exemplar e
                                         WHERE e.id_acervo = i.id_item_acervo AND e.ativo = 1));

-- 2 - corrigir os dados atuais numa transação
START TRANSACTION;

UPDATE livro   f JOIN item_acervo i ON i.id_item_acervo = f.id_item_acervo
   SET f.ativo = (i.status <> 'Inativo');
UPDATE revista f JOIN item_acervo i ON i.id_item_acervo = f.id_item_acervo
   SET f.ativo = (i.status <> 'Inativo');
UPDATE jornal  f JOIN item_acervo i ON i.id_item_acervo = f.id_item_acervo
   SET f.ativo = (i.status <> 'Inativo');
UPDATE exemplar e JOIN item_acervo i ON i.id_item_acervo = e.id_acervo
   SET e.ativo = 0
 WHERE i.status = 'Inativo' AND e.ativo = 1;

SELECT COUNT(*) AS restantes FROM vw_inconsistencia_status;  -- tem que dar 0
COMMIT;   -- se nao der 0, 
-- usar ROLLBACK

-- 3 - TRIGGERS para manter status e ativo iguais daqui pra frente
DROP TRIGGER IF EXISTS trg_item_acervo_au;
DROP TRIGGER IF EXISTS trg_livro_au;
DROP TRIGGER IF EXISTS trg_revista_au;
DROP TRIGGER IF EXISTS trg_jornal_au;
DROP TRIGGER IF EXISTS trg_exemplar_bi;
DROP TRIGGER IF EXISTS trg_exemplar_bu;

DELIMITER $$

-- status do item mudou: atualiza a filha e os exemplares
CREATE TRIGGER trg_item_acervo_au
AFTER UPDATE ON item_acervo
FOR EACH ROW
BEGIN
  DECLARE v_alvo TINYINT;
  IF NOT (NEW.status <=> OLD.status) THEN
    SET v_alvo = (NEW.status <> 'Inativo');
    -- só atualiza se for diferente, senão dá erro 1442 quando o trigger da filha chama este
    IF (SELECT ativo FROM livro WHERE id_item_acervo = NEW.id_item_acervo) <> v_alvo THEN
      UPDATE livro SET ativo = v_alvo WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
    IF (SELECT ativo FROM revista WHERE id_item_acervo = NEW.id_item_acervo) <> v_alvo THEN
      UPDATE revista SET ativo = v_alvo WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
    IF (SELECT ativo FROM jornal WHERE id_item_acervo = NEW.id_item_acervo) <> v_alvo THEN
      UPDATE jornal SET ativo = v_alvo WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
    IF NEW.status = 'Inativo' THEN
      UPDATE exemplar SET ativo = 0 WHERE id_acervo = NEW.id_item_acervo AND ativo = 1;
    END IF;
  END IF;
END$$

-- ativo mudou na filha: atualiza o status do item
-- os IFs evitam um trigger chamar o outro sem parar
CREATE TRIGGER trg_livro_au
AFTER UPDATE ON livro
FOR EACH ROW
BEGIN
  IF NEW.ativo <> OLD.ativo THEN
    IF NEW.ativo = 0 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) <> 'Inativo' THEN
      UPDATE item_acervo SET status = 'Inativo' WHERE id_item_acervo = NEW.id_item_acervo;
    ELSEIF NEW.ativo = 1 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) = 'Inativo' THEN
      UPDATE item_acervo SET status = 'Ativo' WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
  END IF;
END$$

CREATE TRIGGER trg_revista_au
AFTER UPDATE ON revista
FOR EACH ROW
BEGIN
  IF NEW.ativo <> OLD.ativo THEN
    IF NEW.ativo = 0 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) <> 'Inativo' THEN
      UPDATE item_acervo SET status = 'Inativo' WHERE id_item_acervo = NEW.id_item_acervo;
    ELSEIF NEW.ativo = 1 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) = 'Inativo' THEN
      UPDATE item_acervo SET status = 'Ativo' WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
  END IF;
END$$

CREATE TRIGGER trg_jornal_au
AFTER UPDATE ON jornal
FOR EACH ROW
BEGIN
  IF NEW.ativo <> OLD.ativo THEN
    IF NEW.ativo = 0 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) <> 'Inativo' THEN
      UPDATE item_acervo SET status = 'Inativo' WHERE id_item_acervo = NEW.id_item_acervo;
    ELSEIF NEW.ativo = 1 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_item_acervo) = 'Inativo' THEN
      UPDATE item_acervo SET status = 'Ativo' WHERE id_item_acervo = NEW.id_item_acervo;
    END IF;
  END IF;
END$$

-- (c) bloqueia exemplar ativo de item inativo
CREATE TRIGGER trg_exemplar_bi
BEFORE INSERT ON exemplar
FOR EACH ROW
BEGIN
  IF NEW.ativo = 1 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_acervo) = 'Inativo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Não é possível ter exemplar ativo de um item inativo.';
  END IF;
END$$

CREATE TRIGGER trg_exemplar_bu
BEFORE UPDATE ON exemplar
FOR EACH ROW
BEGIN
  IF NEW.ativo = 1 AND (SELECT status FROM item_acervo WHERE id_item_acervo = NEW.id_acervo) = 'Inativo' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Não é possível ter exemplar ativo de um item inativo.';
  END IF;
END$$

-- 4 - PROCEDURE para mudar o status de um item
DROP PROCEDURE IF EXISTS sp_alterar_status_item$$
CREATE PROCEDURE sp_alterar_status_item(IN p_id INT, IN p_status VARCHAR(20))
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;   -- desfaz e devolve o erro
  END;

  IF NOT EXISTS (SELECT 1 FROM item_acervo WHERE id_item_acervo = p_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item do acervo não encontrado.';
  END IF;

  START TRANSACTION;
    UPDATE item_acervo SET status = p_status WHERE id_item_acervo = p_id;  -- o resto é feito pelos triggers
  COMMIT;

  -- resultado
  SELECT i.id_item_acervo, i.titulo, i.status,
         COALESCE(l.ativo, r.ativo, j.ativo) + 0 AS ativo_filha,
         (SELECT COUNT(*) FROM exemplar e WHERE e.id_acervo = p_id AND e.ativo = 1) AS exemplares_ativos
  FROM item_acervo i
  LEFT JOIN livro l ON l.id_item_acervo = i.id_item_acervo
  LEFT JOIN revista r ON r.id_item_acervo = i.id_item_acervo
  LEFT JOIN jornal j ON j.id_item_acervo = i.id_item_acervo
  WHERE i.id_item_acervo = p_id;
END$$

DELIMITER ;


-- MELHORIA 3 - view do catálogo público e controle de acesso
-- problema: a regra das notas privadas só existe na aplicação e qualquer usuário vê todas as tabelas
-- solução: view que esconde o que é privado e roles só com o que cada um precisa
-- precisa rodar como root para criar usuários

-- 3.1 - VIEW do catálogo público
-- sem itens inativos, sem a capa e sem a localização física
-- a nota só aparece se visibilidade_notas = 1
CREATE OR REPLACE
VIEW vw_catalogo_publico AS
SELECT
  i.id_item_acervo                                         AS id,
  i.tipo,
  i.titulo,
  i.subtitulo,
  i.idioma,
  i.status,
  COALESCE(l.ano_publicacao, r.ano, YEAR(j.data))          AS ano,
  COALESCE(l.edicao, r.edicao, j.edicao)                   AS edicao,
  l.isbn,
  r.issn,
  ed.nome                                                  AS editora,
  (SELECT GROUP_CONCAT(CONCAT(c.nome, ' ', c.sobrenome, ' (', c.tipo, ')')
                       ORDER BY c.sobrenome SEPARATOR '; ')
     FROM item_acervo_colaborador ic
     JOIN colaborador c ON c.id_colaborador = ic.id_colaborador
    WHERE ic.id_item_acervo = i.id_item_acervo AND c.ativo = 1)  AS colaboradores,
  (SELECT GROUP_CONCAT(a.descricao ORDER BY a.descricao SEPARATOR '; ')
     FROM item_acervo_assunto ia
     JOIN assunto a ON a.id_assunto = ia.id_assunto
    WHERE ia.id_item_acervo = i.id_item_acervo AND a.ativo = 1)  AS assuntos,
  i.descricao,
  CASE WHEN i.visibilidade_notas = 1 THEN i.notas END      AS notas
FROM item_acervo i
LEFT JOIN livro   l  ON l.id_item_acervo  = i.id_item_acervo
LEFT JOIN revista r  ON r.id_item_acervo  = i.id_item_acervo
LEFT JOIN jornal  j  ON j.id_item_acervo  = i.id_item_acervo
LEFT JOIN editora ed ON ed.id_editora     = i.id_editora
WHERE i.status <> 'Inativo';

-- view de relatório: itens sem exemplar ativo
-- a view roda com a permissão de quem criou (padrão), por isso o r_relatorio lê ela sem acessar as tabelas
CREATE OR REPLACE
VIEW vw_itens_sem_exemplar AS
SELECT i.id_item_acervo, i.tipo, i.titulo, i.status, i.localizacao_acervo
FROM item_acervo i
WHERE NOT EXISTS (SELECT 1 FROM exemplar e
                  WHERE e.id_acervo = i.id_item_acervo AND e.ativo = 1);

-- 3.2 - ROLES
DROP ROLE IF EXISTS 'r_app_museu', 'r_relatorio', 'r_admin_museu';
CREATE ROLE 'r_app_museu', 'r_relatorio', 'r_admin_museu';

-- aplicação: lê e grava, mas não apaga do acervo (a exclusão é lógica)
GRANT SELECT, INSERT, UPDATE ON museutrezemaio2.* TO 'r_app_museu';
-- o Hibernate apaga das junções ao editar assuntos e colaboradores
GRANT DELETE ON museutrezemaio2.item_acervo_assunto     TO 'r_app_museu';
GRANT DELETE ON museutrezemaio2.item_acervo_colaborador TO 'r_app_museu';
GRANT EXECUTE ON PROCEDURE museutrezemaio2.sp_alterar_status_item TO 'r_app_museu';

-- relatório: só as views, nenhuma tabela
GRANT SELECT ON museutrezemaio2.vw_catalogo_publico   TO 'r_relatorio';
GRANT SELECT ON museutrezemaio2.vw_itens_sem_exemplar TO 'r_relatorio';

-- admin
GRANT ALL PRIVILEGES ON museutrezemaio2.* TO 'r_admin_museu';

-- 3.3 - USUÁRIOS
DROP USER IF EXISTS 'app_museu'@'localhost', 'relatorio_museu'@'localhost', 'dba_museu'@'localhost';
CREATE USER 'app_museu'@'localhost'       IDENTIFIED BY 'App#Museu2026';
CREATE USER 'relatorio_museu'@'localhost' IDENTIFIED BY 'Rel#Museu2026';
CREATE USER 'dba_museu'@'localhost'       IDENTIFIED BY 'Dba#Museu2026';

GRANT 'r_app_museu'   TO 'app_museu'@'localhost';
GRANT 'r_relatorio'   TO 'relatorio_museu'@'localhost';
GRANT 'r_admin_museu' TO 'dba_museu'@'localhost';

-- sem isso a role nao vem ativa no login
SET DEFAULT ROLE ALL TO 'app_museu'@'localhost', 'relatorio_museu'@'localhost', 'dba_museu'@'localhost';

-- MELHORIA 4 - índices
-- antes: consulta por data, título e tipo/status lê a tabela inteira (type = ALL)
-- depois: usa índice (EXPLAIN em 3-testes)

CREATE INDEX idx_acesso_data_hora      ON acesso (data_hora);
CREATE FULLTEXT INDEX ftx_item_titulo  ON item_acervo (titulo, subtitulo);
CREATE INDEX idx_item_tipo_status      ON item_acervo (tipo, status);

-- índice repetido: codigo ja é UNIQUE sozinho
ALTER TABLE exemplar DROP INDEX UK30xq74g9k7ftxmystdxms8k3y;

ANALYZE TABLE acesso, item_acervo;

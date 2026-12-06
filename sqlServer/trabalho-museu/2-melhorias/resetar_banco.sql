-- apaga o banco e os usuários para começar do zero
-- depois rode de novo criar_banco.sql e popular_banco.sql (pasta 1-banco_original)
DROP SCHEMA IF EXISTS museutrezemaio2;
DROP USER IF EXISTS 'app_museu'@'localhost', 'relatorio_museu'@'localhost', 'dba_museu'@'localhost';
DROP ROLE IF EXISTS 'r_app_museu', 'r_relatorio', 'r_admin_museu';

#!/usr/bin/env bash
# Roda a demonstração completa (do zero) e grava 3-testes/evidencias/demo_apresentacao.txt
cd "$(dirname "$0")/../docker" || exit 1
export MSYS_NO_PATHCONV=1
mkdir -p ../3-testes/evidencias
OUT=../3-testes/evidencias/demo_apresentacao.txt
DEMO=../apresentacao
MEL=../2-melhorias
# pega uma parte do melhorias.sql (m1, m2, m3, massa ou m4) pelos marcadores '-- >>> '
parte() { { echo "USE museutrezemaio2; SET NAMES utf8mb4; SET SQL_SAFE_UPDATES = 0;"; awk -v n=$1 '/^-- >>> /{p=($3==n)} p' $MEL/melhorias.sql; }; }
root() { docker compose exec -T db sh -c "MYSQL_PWD=\"\$MYSQL_ROOT_PASSWORD\" mysql -uroot --default-character-set=utf8mb4 --table -v --force $*" 2>&1 | grep -v 'Using a password'; }
as()   { docker compose exec -T db sh -c "MYSQL_PWD='$2' mysql -u$1 --default-character-set=utf8mb4 --table -v --force" 2>&1 | grep -v 'Using a password'; }
banner() { printf '\n\n################################################################\n## %s\n################################################################\n' "$1"; }
{
docker compose down -v >/dev/null 2>&1; docker compose up -d >/dev/null 2>&1
until [ "$(docker inspect -f '{{.State.Health.Status}}' museu-mysql)" = healthy ]; do sleep 3; done
banner "PARTE 1 - BANCO ORIGINAL (sem melhorias): como ele se comporta naturalmente"
root < $DEMO/p1_banco_original.sql
banner "PARTE 2 - MELHORIA 1 (integridade): aplicação"
parte m1 | root >/dev/null
banner "PARTE 2 - MELHORIA 1: as mesmas tentativas, agora barradas"
root < $DEMO/p2_m1_depois.sql
banner "PARTE 3 - MELHORIA 2 (status x ativo): aplicação e validação"
parte m2 | root >/dev/null
root < $DEMO/p3_m2_depois.sql
banner "PARTE 4 - MELHORIA 3 (catálogo e acessos)"
parte m3 | root >/dev/null
echo "== como relatorio_museu =="
as relatorio_museu 'Rel#Museu2026' <<'S'
SELECT COUNT(*) AS itens_no_catalogo, SUM(notas IS NOT NULL) AS com_notas_publicas FROM museutrezemaio2.vw_catalogo_publico;
SELECT id, tipo, titulo, ano, editora, LEFT(colaboradores,40) AS colaboradores FROM museutrezemaio2.vw_catalogo_publico LIMIT 3;
SELECT * FROM museutrezemaio2.item_acervo LIMIT 1;
SELECT email, senha FROM museutrezemaio2.usuario;
S
echo "== como app_museu =="
as app_museu 'App#Museu2026' <<'S'
UPDATE museutrezemaio2.item_acervo SET idioma='Português' WHERE id_item_acervo=1;
SELECT ROW_COUNT() AS linhas_alteradas;
DELETE FROM museutrezemaio2.item_acervo WHERE id_item_acervo=1;
DROP TABLE museutrezemaio2.acesso;
S
banner "PARTE 5 - MELHORIA 4 (índices): EXPLAIN antes e depois"
parte massa | root >/dev/null
root < $DEMO/p4_m4_antes.sql
parte m4 | root >/dev/null
root < $DEMO/p4_m4_depois.sql
} > "$OUT"
echo "gravado em $OUT"

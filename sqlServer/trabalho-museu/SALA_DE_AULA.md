# Setup para a aula (Leonardo e João)

O PDF diz que o banco é MySQL 8 e que os scripts rodam no **MySQL Workbench do laboratório**. Há dois jeitos de testar; leve os dois.

## Levar
- Este repositório (pen drive ou GitHub), com `1-banco_original/`, `2-melhorias/`, `3-testes/` e `apresentacao/`.
- `apresentacao/slides.html` e um PDF dele (Ctrl+P no navegador) como reserva.
- Se for usar o seu notebook: Docker Desktop **ligado** e as imagens já baixadas (`mysql:8.0`, `adminer`). Sem internet o Docker só funciona com elas já no computador.

## Opção A: Workbench do laboratório (o que o professor pede)
1. Abra o Workbench e conecte no MySQL local como `root`.
2. Em **Edit Connection → Advanced → Others** coloque `OPT_LOCAL_INFILE=1` e reconecte.
3. Abra uma aba SQL e rode `SET GLOBAL local_infile = 1;`.
4. Abra `1-banco_original/popular_banco.sql` e troque `'misc/dados_museu.json'` pelo caminho completo do `dados_museu.json` no computador (com `/`, sem acentos). Exemplo: `'C:/Users/laboratorio/Downloads/trabalho-museu/1-banco_original/dados_museu.json'`.
5. Rode, nesta ordem (raio = executar tudo): `criar_banco.sql`, `popular_banco.sql`.
6. Rode `3-testes/antes.sql` (mostra os problemas) → `2-melhorias/melhorias.sql` → `3-testes/depois.sql`.
7. Para repetir: `2-melhorias/resetar_banco.sql` e volte ao passo 5.

Dicas: no `depois.sql`, as linhas marcadas "DEVE DAR ERRO" falham de propósito (selecione a linha e execute só ela). Para testar os usuários da melhoria 3, crie conexões novas no Workbench: `relatorio_museu` (senha `Rel#Museu2026`) e `app_museu` (senha `App#Museu2026`); como foram criados com `@'localhost'`, só conectam do mesmo computador do servidor.

## Opção B: Docker no seu notebook
Em `docker/` (Git Bash: `./museu.sh`; PowerShell: `.\museu.ps1`):
- **Ensaio completo, uns 2 minutos:** `./museu.sh tudo`. Esperado: `PASS: 7 FAIL: 0` e `PASS: 43 FAIL: 0`.
- Passo a passo para mostrar ao vivo: `resetar` → `subir` → `antes` → `aplicar` → `testar`.
- Cliente visual: http://localhost:8080 (Adminer), servidor `db`, usuário `root`, senha `museu_root_2026`, banco `museutrezemaio2`. Também dá para conectar o Workbench em `127.0.0.1:3307`.
- Demonstração completa gravada em arquivo: `bash apresentacao/rodar_demo.sh`.

## Checklist de hoje à noite
- [ ] Rodar `./museu.sh tudo` uma vez e ver 7/7 e 43/43.
- [ ] Abrir `apresentacao/slides.html` e passar os 10 slides (tecla `N` mostra as notas de quem fala).
- [ ] Decidir quem fala em cada slide (Leonardo 1 a 5, João 6 a 10).
- [ ] Salvar o PDF dos slides e copiar a pasta para o pen drive.
- [ ] Deixar o Docker aberto no notebook antes de sair de casa.

## Se algo der errado
- `popular_banco.sql` dá erro de arquivo: confira o caminho do JSON e o `OPT_LOCAL_INFILE=1`.
- Erro 1175 no Workbench: o `melhorias.sql` já desliga o *safe updates*; se rodar trechos soltos, execute antes `SET SQL_SAFE_UPDATES = 0;`.
- Os testes de depois mudam dados: para repetir, zere o banco (`resetar_banco.sql` ou `./museu.sh resetar`).

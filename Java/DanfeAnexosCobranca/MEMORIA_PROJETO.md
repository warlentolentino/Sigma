# Memória do projeto — DANFE e anexos na Gerência de Cobrança

> Cópia em `Sigma/Java/DanfeAnexosCobranca` (11/12/2026). Aqui o fonte está em `src/` e o JAR em
> `dist/danfe-anexos-cobranca.jar`; os caminhos citados abaixo são os da pasta de trabalho
> original, `C:\Bioclin\bioclin-dev-pendente`.

## O que é

Ação **"Baixar DANFE e anexos"** na tela **Gerência de Cobrança**
(`br.com.sankhya.fin.con.gerenciaCobranca`). O usuário seleciona um ou mais títulos e recebe
**um ZIP** com:

- o **DANFE em PDF** da nota do título;
- os **anexos da própria nota**;
- os **anexos do pedido de venda** que originou a nota.

Com várias notas selecionadas, o ZIP traz uma pasta por nota (`NF <numero> - <nro. único>`).
O que não pôde entrar (nota não autorizada, anexo que é link, arquivo sumido do disco) vai para
um `LEIA-ME - pendencias.txt` dentro do ZIP e também aparece na mensagem. Limite: 30 notas por clique.

Nada é gravado no banco.

## Código

`Java/Sankhya/03-projetos/bioclin-sankhya-java/src/br/com/bioclin/sankhya/cobranca/AcaoBaixarDanfeAnexos.java`

Classe da Rotina Java: `br.com.bioclin.sankhya.cobranca.AcaoBaixarDanfeAnexos` — sem parâmetros.

## Como funciona (tudo com API nativa, conferida nos JARs de `Documents\api_sankhya`)

| Parte | Como |
|---|---|
| Título → nota | Campo `NUNOTA` da linha; se a grade não trouxer, `TGFFIN.NUNOTA` pelo `NUFIN` |
| Nota → pedido | `TGFVAR.NUNOTAORIG` com `TGFCAB.TIPMOV = 'P'` (um nível) |
| Modelo do DANFE | `ImpressaoNotaHelpper.getNumeroRelatorioFormatado()` (mesma resolução da impressão); se falhar, `TGFEMP.NURFE` (hoje 186 paisagem; empresa 2 = 12 retrato) |
| PDF do DANFE | Mesmo caminho do **envio da nota por e-mail** do Sankhya (`EnvioEmailNotaHelper`): `ReportManager.getReport(NURFE)` + `Report.fill(params, conexão)` com `NUNOTA`, `PCODUSULOGADO`, `PDATSIS`, `PDHSIS`, `PDIR_MODELO`, `ARQUIVO_LOGO`, `NATTITNAONOT` |
| Anexos | `TSIATA` com `TIPO = 'N'` e `CODATA` = nro. único da nota/pedido |
| Arquivo do anexo | `CONTEUDO` quando gravado no banco; senão o disco, no mesmo caminho do `AnexoListener` nativo: `AnexoUtil.getAnexosDir(DTINCLUSAO)/IDENTIFICACAOARQUIVO` |
| Download | ZIP vira `com.sankhya.util.SessionFile` na sessão HTTP; a mensagem traz o link `/mge/visualizadorArquivos.mge?chaveArquivo=...` |

Só gera DANFE de NF-e **autorizada** (`STATUSNFE = 'A'`).

Levantamento em `SANKHYA_PROD`, 02/12/2026 (só leitura): anexos de nota/pedido ficam em `TSIATA`
(nenhum em `TSIANX` para `CabecalhoNota`); a grande maioria **sem** `CONTEUDO` — estão no disco.
Anexos em pedidos de venda (`TIPMOV = 'P'`): 715 registros.

## Compilação

Testada com **JDK 7** contra os JARs de `Documents\api_sankhya` — compila sem erro.
O `pom.xml` do `bioclin-sankhya-java` só tem o `SankhyaW-extensions.jar`; esta classe também
precisa, **só para compilar** (escopo `system`, não entram no JAR):
`mge-modelcore.jar`, `sanws.jar` (`ServiceContext`) e os do jape. O teste de compilação usou
todos os JARs de `api_sankhya` no classpath.
`SessionFile` é chamada por reflexão porque não está em nenhum JAR de `api_sankhya`.

### JAR gerado (11/12/2026)

JAR próprio, só com esta classe (não entra no `dev bioclin.jar` até ser validada):

`Java/Sankhya/03-projetos/bioclin-sankhya-java/out/artifacts/danfe_anexos_cobranca/danfe-anexos-cobranca.jar`

- 10.091 bytes, classes em major version 51 (Java 7).
- SHA-256 `5b775df007009ddebedaba2f34acbf482ccefbf62819ab29da60b7749b4788c1`.
- Gerado com o `javac` do JDK 7 (`C:\Program Files (x86)\Java\jdk1.7.0_80`), todos os JARs de
  `Documents\api_sankhya` no classpath, saída em `target/classes-danfe`, depois `jar cf` da pasta `br`.

## Instalação (teste primeiro)

1. Subir o JAR acima em **Configurações > Avançado > Módulo Java** (no `SANKHYA_TESTE`).
2. Abrir a **Gerência de Cobrança** > personalizar > **Ações** > nova ação do tipo
   **Rotina Java**: descrição "Baixar DANFE e anexos", módulo do passo 1, classe acima.
3. Dar acesso aos usuários/grupos da cobrança.

## Roteiro de teste no SANKHYA_TESTE

- [ ] O botão aparece na Gerência de Cobrança e a ação recebe as linhas selecionadas
      (se der "nenhum título vinculado a nota", a grade não expõe `NUNOTA` nem `NUFIN` — anotar os campos).
- [ ] 1 título de nota com pedido com anexo → ZIP com DANFE + anexos do pedido.
      Candidatos em produção: notas 1519845 (pedido 1519093), 1510687 (pedido 1510350).
- [ ] DANFE igual ao impresso pela Central de Notas (logo, data de emissão/saída, IBS/CBS).
- [ ] Anexo antigo gravado no banco (`CONTEUDO`) abre normalmente.
- [ ] Vários títulos (inclusive 2 parcelas da mesma nota) → uma pasta por nota, sem duplicar.
- [ ] Título sem nota / nota não autorizada → pendência clara, sem travar o resto.
- [ ] Empresa 2 (DANFE retrato).

Lembrete: o repositório do teste é `/home/mgeweb/.sw_file_repository_TESTE/` — anexos de produção
podem não existir no disco do teste mesmo com o registro na `TSIATA` (base é restore).

## Andamento

- **02/12/2026** — Levantamento no banco, API nativa conferida nos JARs, classe escrita e compilada
  em Java 7. **Nada publicado no Sankhya**, nem em teste. Próximo: subir no `SANKHYA_TESTE` e
  seguir o roteiro acima.

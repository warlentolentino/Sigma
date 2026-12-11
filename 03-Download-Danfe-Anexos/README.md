# Baixar DANFE e anexos – Gerência de Cobrança

Botão de ação Java (`btnBaixarDanfeAnexos`) que gera **um ZIP** com, para cada nota selecionada:

```
NF_<NUMNOTA>_<NUNOTA>/
  DANFE_<NUMNOTA>.pdf
  anexos_nota/...                  anexos da própria nota
  anexos_pedido_<NUNOTA>/...       anexos de cada pedido de origem (TGFVAR, até 5 níveis)
```

No fim, a mensagem da ação traz o link de download e a lista de avisos (nota não autorizada, anexo não achado etc.).

## Como funciona

| Passo | Origem |
|---|---|
| Seleção | Lê `NUNOTA` da linha; se a tela só tiver `NUFIN`, busca `TGFFIN.NUNOTA`. Se o selecionado for pedido (TIPMOV P/O), usa as notas geradas dele. Limite de 50 notas por execução. |
| DANFE | Layout JasperReports no servidor (parâmetro `DANFEJASPER_BC`), preenchido com o `NUNOTA`. Só para `TGFCAB.STATUSNFE = 'A'`. |
| Anexos | `TSIATA` (anexo antigo, conteúdo no banco, `TIPO = 'N'`) e `TSIANX` (`NOMEINSTANCIA = 'CabecalhoNota'`, `PKREGISTRO = '<NUNOTA>_CabecalhoNota'`, arquivo lido do repositório do servidor). Anexos acima de 30 MB são ignorados com aviso. |
| Download | `SessionFile` na sessão HTTP do usuário + link `/mge/visualizadorArquivos.mge?chaveArquivo=...`. |

A ação **só lê** o banco; não há escrita, então não há confirmação.

## Parâmetros (TSIPAR, tipo Texto)

Criar pela tela de Preferências em TESTE (não há script de INSERT para não errar colunas da TSIPAR):

| Chave | Conteúdo |
|---|---|
| `DANFEJASPER_BC` | Caminho no **servidor** do layout da DANFE, `.jasper` (preferível) ou `.jrxml` feito no iReport 4.0.1. Recebe `NUNOTA` (ou `PK_NUNOTA`/`P_NUNOTA`) e `PDIR_MODELO`/`SUBREPORT_DIR` com a pasta do layout. |
| `DIRANEXOS_BC` | Pasta raiz do repositório de arquivos do Sankhya no servidor. A ação procura o arquivo em `<raiz>/Sistema/Anexos/CabecalhoNota/<CHAVEARQUIVO>`, `<raiz>/Sistema/Anexos/<CHAVEARQUIVO>` e `<raiz>/<CHAVEARQUIVO>`. |

Sem `DANFEJASPER_BC` a ação baixa só os anexos; sem `DIRANEXOS_BC`, só os anexos da TSIATA.

## Publicar

1. **Java 7.** O projeto está com compliance 1.7 (`.settings`) e JRE JavaSE-1.7; o código não usa lambda, stream, try-with-resources, diamond nem `java.time`.
2. **Bibliotecas** (`C:\Users\Home\Documents\Bibliotecas Java`): usa `mge-modelcore`, `jape`, `sanutil`, `sanws` e `servlet-api` 3.22. Também usa dois jars que servem só para compilar (não empacotar; o servidor já tem os seus):
   - `commons-fileupload-1.3.3.jar` (Java 5): o `SessionFile` herda de `DiskFileItem` e sem ele não compila. Não usar a linha `fileupload2` (outro pacote, Java 11).
   - `jasperreports-4.0.1.jar` (Java 5): geração da DANFE, mesma versão do iReport 4.0.1. Não usar a linha 7.x (Java 17, outro formato de `.jrxml`).
   
   O `SankhyaW-extensions.jar` ficou **fora** de propósito: ele é compilado para Java 8 e repete `ContextoAcao`/`Registro`, que já estão no `mge-modelcore` (Java 6).
3. Gerar o `.jar` pelo Eclipse (Export → JAR file, só `src/`) e subir no Módulo Java.
4. Na Gerência de Cobrança: *Configurar tela* → conferir o `ID:` e a instância → Ações → Nova ação do tipo **Rotina Java**, classe `btnBaixarDanfeAnexos`, sem parâmetros.
5. Rodar `sql/conferencia danfe e anexos.sql` em SANKHYA_TESTE com uma nota que tenha pedido e anexo, e testar com 1 título e depois com vários.

## Pontos a validar no primeiro teste

- **Download:** `com.sankhya.util.SessionFile.createSessionFile` e `ServiceContext.putHttpSessionAttribute` existem nos jars 3.22 (conferido). Falta ver no navegador se o link `/mge/visualizadorArquivos.mge?chaveArquivo=` baixa o ZIP.
- **Formato do `PKREGISTRO`** na TSIANX e a subpasta real do repositório (consulta 5 do SQL).
- **Colunas da TSIATA** (`DESCRICAO`, `ARQUIVO`, `CONTEUDO`): se divergir, a ação não para, só avisa.
- **Layout da DANFE:** o Sankhya gera a DANFE padrão por componente interno, não por um relatório que dê para chamar. É preciso um `.jasper` de DANFE no servidor (o customizado da empresa, se já existir, ou um modelo próprio).

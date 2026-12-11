/* ------------------------------------------------------------------
   Conferência da ação "Baixar DANFE e anexos" (btnBaixarDanfeAnexos)
   Somente leitura. Rodar em SANKHYA_TESTE antes de publicar.
   Troque o NUNOTA de exemplo por uma nota com pedido e anexo.
------------------------------------------------------------------ */
USE SANKHYA_TESTE;
SELECT DB_NAME() AS BANCO, GETDATE() AS DATA_CONSULTA;

DECLARE @NUNOTA INT = 0;   -- <- nota fiscal de teste

/* 1. Parâmetros que a ação lê */
SELECT CHAVE, CODUSU, CAST(TEXTO AS VARCHAR(1000)) AS TEXTO
  FROM TSIPAR
 WHERE CHAVE IN ('DANFEJASPER_BC', 'DIRANEXOS_BC');

/* 2. Nota: precisa STATUSNFE = 'A' para gerar a DANFE */
SELECT NUNOTA, NUMNOTA, SERIENOTA, TIPMOV, STATUSNFE, CODPARC, DTNEG
  FROM TGFCAB
 WHERE NUNOTA = @NUNOTA;

/* 3. Títulos da nota (o que a Gerência de Cobrança mostra) */
SELECT NUFIN, NUNOTA, DESDOBRAMENTO, DTVENC, VLRDESDOB
  FROM TGFFIN
 WHERE NUNOTA = @NUNOTA;

/* 4. Pedidos de origem (mesma lógica da ação, até 5 níveis) */
WITH ORIGEM AS (
    SELECT DISTINCT NUNOTAORIG, 1 AS NIVEL FROM TGFVAR WHERE NUNOTA = @NUNOTA AND NUNOTAORIG <> NUNOTA
    UNION ALL
    SELECT VAR.NUNOTAORIG, O.NIVEL + 1 FROM TGFVAR VAR
     INNER JOIN ORIGEM O ON O.NUNOTAORIG = VAR.NUNOTA
     WHERE VAR.NUNOTAORIG <> VAR.NUNOTA AND O.NIVEL < 5
)
SELECT DISTINCT O.NUNOTAORIG, CAB.TIPMOV, CAB.NUMNOTA
  FROM ORIGEM O
  INNER JOIN TGFCAB CAB ON CAB.NUNOTA = O.NUNOTAORIG;

/* 5. Anexos no repositório (TSIANX) da nota e dos pedidos.
      Conferir se o formato de PKREGISTRO é '<NUNOTA>_CabecalhoNota' nesta base. */
SELECT TOP 50 NUATTACH, NOMEINSTANCIA, PKREGISTRO, NOMEARQUIVO, CHAVEARQUIVO, DESCRICAO
  FROM TSIANX
 WHERE NOMEINSTANCIA = 'CabecalhoNota'
 ORDER BY NUATTACH DESC;

/* 6. Anexos antigos gravados no banco (TSIATA, TIPO = 'N') */
SELECT CODATA, TIPO, DESCRICAO, ARQUIVO, DATALENGTH(CONTEUDO) AS BYTES
  FROM TSIATA
 WHERE TIPO = 'N'
   AND CODATA = @NUNOTA;

package br.com.bioclin.sankhya.cobranca;

import br.com.sankhya.extensions.actionbutton.AcaoRotinaJava;
import br.com.sankhya.extensions.actionbutton.ContextoAcao;
import br.com.sankhya.extensions.actionbutton.Registro;
import br.com.sankhya.jape.EntityFacade;
import br.com.sankhya.jape.dao.JdbcWrapper;
import br.com.sankhya.jape.vo.DynamicVO;
import br.com.sankhya.modelcore.comercial.ComercialNFEUtils;
import br.com.sankhya.modelcore.comercial.ImpressaoNotaHelpper;
import br.com.sankhya.modelcore.impressao.ImpressaoUtils;
import br.com.sankhya.modelcore.util.AnexoUtil;
import br.com.sankhya.modelcore.util.ArquivoModeloUtils;
import br.com.sankhya.modelcore.util.EntityFacadeFactory;
import br.com.sankhya.modelcore.util.MGECoreParameter;
import br.com.sankhya.modelcore.util.Report;
import br.com.sankhya.modelcore.util.ReportManager;
import br.com.sankhya.ws.ServiceContext;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.Serializable;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Timestamp;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

/**
 * Acao "Baixar DANFE e anexos" da tela Gerencia de Cobranca
 * (resource br.com.sankhya.fin.con.gerenciaCobranca).
 *
 * Para cada titulo selecionado, localiza a nota (TGFFIN.NUNOTA) e monta um ZIP com:
 *   - o DANFE em PDF, gerado pelo mesmo caminho que o Sankhya usa para enviar a nota por e-mail
 *     (EnvioEmailNotaHelper): ReportManager.getReport(NURFE) + Report.fill(parametros, conexao);
 *   - os anexos da propria nota (TSIATA, TIPO = 'N', CODATA = NUNOTA da nota);
 *   - os anexos do(s) pedido(s) de venda de origem (TGFVAR.NUNOTAORIG com TIPMOV = 'P').
 *
 * O ZIP vai para a sessao HTTP como SessionFile e a mensagem de retorno traz o link de
 * /mge/visualizadorArquivos.mge, que e o visualizador nativo de arquivos da sessao.
 *
 * Nada e gravado no banco. Java 7.
 */
public class AcaoBaixarDanfeAnexos implements AcaoRotinaJava {

    private static final int MAX_NOTAS = 30;
    private static final String CABECALHO_ARQUIVO_INI = "__start_fileinformation__";
    private static final String CABECALHO_ARQUIVO_FIM = "__end_fileinformation__";

    public void doAction(ContextoAcao ctx) throws Exception {
        Registro[] linhas = ctx.getLinhas();
        if (linhas == null || linhas.length == 0) {
            ctx.mostraErro("Selecione ao menos um título.");
            return;
        }

        EntityFacade dwf = EntityFacadeFactory.getDWFFacade();
        JdbcWrapper jdbc = dwf.getJdbcWrapper();
        jdbc.openSession();

        try {
            Connection conn = jdbc.getConnection();
            Set<BigDecimal> notas = localizarNotas(conn, linhas);

            if (notas.isEmpty()) {
                ctx.mostraErro("Nenhum dos títulos selecionados está vinculado a uma nota.");
                return;
            }
            if (notas.size() > MAX_NOTAS) {
                ctx.mostraErro("Selecione no máximo " + MAX_NOTAS + " notas por vez. Selecionadas: "
                        + notas.size() + ".");
                return;
            }

            ByteArrayOutputStream zipBytes = new ByteArrayOutputStream();
            ZipOutputStream zip = new ZipOutputStream(zipBytes);
            Set<String> nomesUsados = new HashSet<String>();
            List<String> pendencias = new ArrayList<String>();
            int arquivos = 0;
            BigDecimal numNotaUnica = null;

            for (BigDecimal nunota : notas) {
                DadosNota nota = buscarNota(conn, nunota);
                if (nota == null) {
                    pendencias.add("Nro. único " + nunota + ": nota não encontrada.");
                    continue;
                }
                numNotaUnica = nota.numnota;
                String pasta = notas.size() > 1 ? limparNome("NF " + nota.numnota + " - " + nunota) + "/" : "";

                // 1. DANFE
                try {
                    byte[] pdf = gerarDanfe(dwf, jdbc, conn, nota, ctx.getUsuarioLogado());
                    adicionar(zip, nomesUsados, pasta + "DANFE NF " + nota.numnota + ".pdf", pdf);
                    arquivos++;
                } catch (Exception e) {
                    pendencias.add("NF " + nota.numnota + ": DANFE não gerado - " + mensagem(e));
                }

                // 2. Anexos da nota
                arquivos += adicionarAnexos(conn, zip, nomesUsados, pendencias, nunota,
                        pasta + "Nota - ", "NF " + nota.numnota);

                // 3. Anexos do(s) pedido(s) de venda de origem
                for (BigDecimal pedido : buscarPedidosOrigem(conn, nunota)) {
                    arquivos += adicionarAnexos(conn, zip, nomesUsados, pendencias, pedido,
                            pasta + "Pedido " + pedido + " - ", "Pedido " + pedido);
                }
            }

            if (arquivos == 0) {
                zip.close();
                ctx.mostraErro("Nenhum arquivo foi gerado.<br>" + juntar(pendencias, "<br>"));
                return;
            }

            if (!pendencias.isEmpty()) {
                adicionar(zip, nomesUsados, "LEIA-ME - pendencias.txt",
                        juntar(pendencias, "\r\n").getBytes("UTF-8"));
            }
            zip.close();

            String nomeZip = notas.size() == 1
                    ? "DANFE e anexos NF " + numNotaUnica + ".zip"
                    : "DANFE e anexos " + notas.size() + " notas "
                      + new SimpleDateFormat("yyyyMMdd_HHmm").format(new Date()) + ".zip";

            String chave = disponibilizarNaSessao(nomeZip, zipBytes.toByteArray());

            StringBuilder msg = new StringBuilder();
            msg.append("<a href=\"/mge/visualizadorArquivos.mge?chaveArquivo=").append(chave)
               .append("\" target=\"_blank\"><b>Clique aqui para baixar ").append(nomeZip).append("</b></a>");
            msg.append("<br><br>").append(arquivos).append(" arquivo(s) de ").append(notas.size())
               .append(" nota(s).");
            if (!pendencias.isEmpty()) {
                msg.append("<br><br><b>Atenção:</b><br>").append(juntar(pendencias, "<br>"));
            }
            ctx.setMensagemRetorno(msg.toString());
        } finally {
            JdbcWrapper.closeSession(jdbc);
        }
    }

    // ------------------------------------------------------------------ notas

    /** A grade da Gerência de Cobrança é de títulos: aceita NUNOTA direto ou resolve pelo NUFIN. */
    private static Set<BigDecimal> localizarNotas(Connection conn, Registro[] linhas) throws Exception {
        Set<BigDecimal> notas = new LinkedHashSet<BigDecimal>();
        for (Registro linha : linhas) {
            BigDecimal nunota = campoDecimal(linha, "NUNOTA");
            if (nunota == null) {
                BigDecimal nufin = campoDecimal(linha, "NUFIN");
                if (nufin != null) {
                    nunota = umDecimal(conn, "SELECT NUNOTA FROM TGFFIN WHERE NUFIN = ?", nufin);
                }
            }
            if (nunota != null) {
                notas.add(nunota);
            }
        }
        return notas;
    }

    private static DadosNota buscarNota(Connection conn, BigDecimal nunota) throws Exception {
        PreparedStatement ps = conn.prepareStatement(
                "SELECT C.NUMNOTA, C.STATUSNFE, E.NURFE "
              + "FROM TGFCAB C JOIN TGFEMP E ON E.CODEMP = C.CODEMP "
              + "WHERE C.NUNOTA = ?");
        try {
            ps.setBigDecimal(1, nunota);
            ResultSet rs = ps.executeQuery();
            try {
                if (!rs.next()) {
                    return null;
                }
                DadosNota d = new DadosNota();
                d.nunota = nunota;
                d.numnota = rs.getBigDecimal("NUMNOTA");
                d.statusNfe = rs.getString("STATUSNFE");
                d.nurfeEmpresa = rs.getBigDecimal("NURFE");
                return d;
            } finally {
                rs.close();
            }
        } finally {
            ps.close();
        }
    }

    private static List<BigDecimal> buscarPedidosOrigem(Connection conn, BigDecimal nunota) throws Exception {
        List<BigDecimal> pedidos = new ArrayList<BigDecimal>();
        PreparedStatement ps = conn.prepareStatement(
                "SELECT DISTINCT V.NUNOTAORIG "
              + "FROM TGFVAR V JOIN TGFCAB P ON P.NUNOTA = V.NUNOTAORIG "
              + "WHERE V.NUNOTA = ? AND V.NUNOTAORIG <> V.NUNOTA AND P.TIPMOV = 'P' "
              + "ORDER BY V.NUNOTAORIG");
        try {
            ps.setBigDecimal(1, nunota);
            ResultSet rs = ps.executeQuery();
            try {
                while (rs.next()) {
                    pedidos.add(rs.getBigDecimal(1));
                }
            } finally {
                rs.close();
            }
        } finally {
            ps.close();
        }
        return pedidos;
    }

    // ------------------------------------------------------------------ DANFE

    /**
     * Mesmos parâmetros que o EnvioEmailNotaHelper do Sankhya passa ao modelo de DANFE.
     * O modelo (NURFE) vem do ImpressaoNotaHelpper, que resolve TOP/empresa como na impressão;
     * se ele falhar, cai no "Relatório formatado do DANFE" da empresa (TGFEMP.NURFE).
     */
    private static byte[] gerarDanfe(EntityFacade dwf, JdbcWrapper jdbc, Connection conn, DadosNota nota,
                                     BigDecimal codusu) throws Exception {
        if (!"A".equals(nota.statusNfe)) {
            throw new Exception("NF-e não está autorizada (STATUSNFE = "
                    + (nota.statusNfe == null ? "vazio" : nota.statusNfe) + ").");
        }

        BigDecimal nurfe = null;
        try {
            ImpressaoNotaHelpper helper = new ImpressaoNotaHelpper();
            helper.inicializaNota(nota.nunota);
            nurfe = helper.getNumeroRelatorioFormatado();
        } catch (Exception ignorada) {
            // segue para o modelo da empresa
        }
        if (nurfe == null) {
            nurfe = nota.nurfeEmpresa;
        }
        if (nurfe == null) {
            throw new Exception("empresa sem modelo de DANFE (TGFEMP.NURFE).");
        }

        DynamicVO cabVO = (DynamicVO) dwf.findEntityByPrimaryKeyAsVO("CabecalhoNota", nota.nunota);

        Map<String, Object> params = new HashMap<String, Object>();
        params.put("NUNOTA", nota.nunota);
        params.put("PCODUSULOGADO", codusu);
        params.put("PDATSIS", new Date());
        params.put("PDHSIS", new Date());
        params.put("PDIR_MODELO", ArquivoModeloUtils.getDiretorioModelos());
        params.put("ARQUIVO_LOGO", ComercialNFEUtils.getPathLogotipoDanfe(cabVO));
        Object natureza = MGECoreParameter.getParameter("fin.natureza.titulos.nao.apresentados.nota");
        if (natureza != null && natureza.toString().trim().length() > 0) {
            params.put("NATTITNAONOT", natureza.toString().trim());
        }

        Report report = ReportManager.getInstance().getReport(nurfe, dwf);
        report.setUseVirtualization(false);
        ImpressaoUtils.validarParametroImpressaoNota(report);
        return report.fill(params, conn);
    }

    // ------------------------------------------------------------------ anexos

    private static int adicionarAnexos(Connection conn, ZipOutputStream zip, Set<String> nomesUsados,
                                       List<String> pendencias, BigDecimal codata, String prefixo,
                                       String origem) throws Exception {
        int total = 0;
        PreparedStatement ps = conn.prepareStatement(
                "SELECT SEQUENCIA, ARQUIVO, DESCRICAO, IDENTIFICACAOARQUIVO, DTINCLUSAO, CONTEUDO, "
              + "       CAST(LINK AS VARCHAR(4000)) AS LINK "
              + "FROM TSIATA WHERE TIPO = 'N' AND CODATA = ? ORDER BY SEQUENCIA");
        try {
            ps.setBigDecimal(1, codata);
            ResultSet rs = ps.executeQuery();
            try {
                while (rs.next()) {
                    String arquivo = aparar(rs.getString("ARQUIVO"));
                    if (arquivo == null) {
                        arquivo = aparar(rs.getString("DESCRICAO"));
                    }
                    if (arquivo == null) {
                        arquivo = "anexo " + rs.getInt("SEQUENCIA");
                    }

                    byte[] dados = semCabecalhoSankhya(rs.getBytes("CONTEUDO"));
                    if (dados == null || dados.length == 0) {
                        dados = lerDoRepositorio(rs.getString("IDENTIFICACAOARQUIVO"),
                                rs.getTimestamp("DTINCLUSAO"));
                    }

                    if (dados == null || dados.length == 0) {
                        String link = aparar(rs.getString("LINK"));
                        pendencias.add(origem + ": anexo \"" + arquivo + "\" "
                                + (link != null ? "é um link, não um arquivo: " + link
                                                : "não encontrado no repositório de arquivos."));
                        continue;
                    }

                    adicionar(zip, nomesUsados, prefixo + limparNome(arquivo), dados);
                    total++;
                }
            } finally {
                rs.close();
            }
        } finally {
            ps.close();
        }
        return total;
    }

    /** Mesmo caminho que o AnexoListener do Sankhya usa: AnexoUtil.getAnexosDir(DTINCLUSAO)/IDENTIFICACAOARQUIVO. */
    private static byte[] lerDoRepositorio(String identificacao, Timestamp dtInclusao) {
        identificacao = aparar(identificacao);
        if (identificacao == null) {
            return null;
        }
        try {
            File dir = AnexoUtil.getAnexosDir(dtInclusao);
            File arquivo = new File(dir, identificacao);
            if (!arquivo.isFile()) {
                return null;
            }
            return lerArquivo(arquivo);
        } catch (Exception e) {
            return null;
        }
    }

    private static byte[] lerArquivo(File arquivo) throws Exception {
        InputStream in = new FileInputStream(arquivo);
        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream((int) Math.max(1024, arquivo.length()));
            byte[] buffer = new byte[16384];
            int lidos;
            while ((lidos = in.read(buffer)) > 0) {
                out.write(buffer, 0, lidos);
            }
            return out.toByteArray();
        } finally {
            in.close();
        }
    }

    /** Conteúdo gravado no banco pode vir com o envelope "__start_fileinformation__{...}__end_fileinformation__". */
    private static byte[] semCabecalhoSankhya(byte[] dados) throws Exception {
        if (dados == null || dados.length < CABECALHO_ARQUIVO_INI.length()) {
            return dados;
        }
        String inicio = new String(dados, 0, CABECALHO_ARQUIVO_INI.length(), "ISO-8859-1");
        if (!CABECALHO_ARQUIVO_INI.equals(inicio)) {
            return dados;
        }
        String texto = new String(dados, 0, Math.min(dados.length, 8192), "ISO-8859-1");
        int fim = texto.indexOf(CABECALHO_ARQUIVO_FIM);
        if (fim < 0) {
            return dados;
        }
        int corte = fim + CABECALHO_ARQUIVO_FIM.length();
        byte[] limpo = new byte[dados.length - corte];
        System.arraycopy(dados, corte, limpo, 0, limpo.length);
        return limpo;
    }

    // ------------------------------------------------------------------ download

    /** Coloca o ZIP na sessão como SessionFile, que é o que o visualizadorArquivos.mge entrega. */
    private static String disponibilizarNaSessao(String nome, byte[] dados) throws Exception {
        ServiceContext sc = ServiceContext.getCurrent();
        if (sc == null) {
            throw new Exception("Sessão web indisponível para disponibilizar o download.");
        }
        // com.sankhya.util.SessionFile não está no classpath de compilação: chamada por reflexão,
        // com a mesma assinatura usada por br.com.sankhya.modelcore.util.Report.
        Class<?> sessionFile = Class.forName("com.sankhya.util.SessionFile");
        Object arquivo = sessionFile.getMethod("createSessionFile", String.class, String.class, byte[].class)
                .invoke(null, nome, "application/zip", dados);

        String chave = "DANFE_ANEXOS_" + System.currentTimeMillis();
        sc.putHttpSessionAttribute(chave, (Serializable) arquivo);
        return chave;
    }

    // ------------------------------------------------------------------ utilitários

    private static void adicionar(ZipOutputStream zip, Set<String> nomesUsados, String nome, byte[] dados)
            throws Exception {
        String unico = nome;
        int n = 2;
        while (!nomesUsados.add(unico.toLowerCase())) {
            int ponto = nome.lastIndexOf('.');
            unico = ponto > nome.lastIndexOf('/')
                    ? nome.substring(0, ponto) + " (" + n + ")" + nome.substring(ponto)
                    : nome + " (" + n + ")";
            n++;
        }
        zip.putNextEntry(new ZipEntry(unico));
        zip.write(dados);
        zip.closeEntry();
    }

    private static BigDecimal campoDecimal(Registro linha, String campo) {
        try {
            Object valor = linha.getCampo(campo);
            if (valor == null) {
                return null;
            }
            if (valor instanceof BigDecimal) {
                return (BigDecimal) valor;
            }
            String texto = valor.toString().trim();
            return texto.length() == 0 ? null : new BigDecimal(texto);
        } catch (Exception e) {
            return null; // campo não existe nesta grade
        }
    }

    private static BigDecimal umDecimal(Connection conn, String sql, BigDecimal parametro) throws Exception {
        PreparedStatement ps = conn.prepareStatement(sql);
        try {
            ps.setBigDecimal(1, parametro);
            ResultSet rs = ps.executeQuery();
            try {
                return rs.next() ? rs.getBigDecimal(1) : null;
            } finally {
                rs.close();
            }
        } finally {
            ps.close();
        }
    }

    private static String aparar(String s) {
        if (s == null) {
            return null;
        }
        s = s.trim();
        return s.length() == 0 ? null : s;
    }

    private static String limparNome(String nome) {
        return nome.replaceAll("[\\\\/:*?\"<>|\\r\\n\\t]", "_").trim();
    }

    private static String juntar(List<String> itens, String separador) {
        StringBuilder sb = new StringBuilder();
        for (String item : itens) {
            if (sb.length() > 0) {
                sb.append(separador);
            }
            sb.append(item);
        }
        return sb.toString();
    }

    private static String mensagem(Exception e) {
        Throwable t = e;
        while (t.getCause() != null && t.getCause() != t) {
            t = t.getCause();
        }
        String m = t.getMessage();
        return m == null ? t.getClass().getSimpleName() : m;
    }

    private static class DadosNota {
        BigDecimal nunota;
        BigDecimal numnota;
        String statusNfe;
        BigDecimal nurfeEmpresa;
    }
}

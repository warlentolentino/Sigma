import java.io.File;
import java.math.BigDecimal;
import java.sql.Connection;
import java.util.HashMap;
import java.util.Map;

import net.sf.jasperreports.engine.JRParameter;
import net.sf.jasperreports.engine.JasperCompileManager;
import net.sf.jasperreports.engine.JasperExportManager;
import net.sf.jasperreports.engine.JasperFillManager;
import net.sf.jasperreports.engine.JasperPrint;
import net.sf.jasperreports.engine.JasperReport;
import net.sf.jasperreports.engine.util.JRLoader;

/**
 * Gera o PDF da DANFE a partir de um layout JasperReports guardado no servidor
 * (mesmo JasperReports que o Sankhya ja carrega; layout feito no iReport 4.0.1).
 *
 * O layout recebe o numero unico da nota. Sao preenchidos, se existirem no
 * relatorio, os parametros NUNOTA, PK_NUNOTA e P_NUNOTA, convertidos para o
 * tipo declarado (BigDecimal, Integer, Long ou String). PDIR_MODELO recebe a
 * pasta do layout, para subrelatorios e imagens (logo).
 */
public class DanfeGerador {

	private final JasperReport relatorio;
	private final String pastaModelo;

	public DanfeGerador(String caminho) throws Exception {
		File arquivo = new File(caminho);
		if (!arquivo.isFile()) {
			throw new Exception("Layout da DANFE não encontrado no servidor: " + caminho);
		}
		if (caminho.toLowerCase().endsWith(".jrxml")) {
			this.relatorio = JasperCompileManager.compileReport(caminho);
		} else {
			this.relatorio = (JasperReport) JRLoader.loadObject(arquivo);
		}
		String pasta = arquivo.getParentFile().getAbsolutePath();
		this.pastaModelo = pasta.endsWith(File.separator) ? pasta : pasta + File.separator;
	}

	public byte[] gerarPdf(Connection conexao, BigDecimal nunota) throws Exception {
		Map<String, Object> parametros = new HashMap<String, Object>();
		parametros.put("PDIR_MODELO", pastaModelo);
		parametros.put("SUBREPORT_DIR", pastaModelo);

		JRParameter[] declarados = relatorio.getParameters();
		for (int i = 0; i < declarados.length; i++) {
			String nome = declarados[i].getName();
			if ("NUNOTA".equalsIgnoreCase(nome) || "PK_NUNOTA".equalsIgnoreCase(nome) || "P_NUNOTA".equalsIgnoreCase(nome)) {
				parametros.put(nome, converter(nunota, declarados[i].getValueClass()));
			}
		}

		JasperPrint impressao = JasperFillManager.fillReport(relatorio, parametros, conexao);
		if (impressao.getPages() == null || impressao.getPages().isEmpty()) {
			throw new Exception("o layout não retornou páginas para a nota " + nunota);
		}
		return JasperExportManager.exportReportToPdf(impressao);
	}

	private static Object converter(BigDecimal valor, Class<?> tipo) {
		if (tipo == null || tipo.isAssignableFrom(BigDecimal.class)) {
			return valor;
		}
		if (tipo == Integer.class) {
			return Integer.valueOf(valor.intValue());
		}
		if (tipo == Long.class) {
			return Long.valueOf(valor.longValue());
		}
		if (tipo == String.class) {
			return valor.toPlainString();
		}
		return valor;
	}
}

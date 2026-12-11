import java.io.File;
import java.io.FileInputStream;
import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

import com.sankhya.util.JdbcUtils;

import br.com.sankhya.jape.dao.JdbcWrapper;
import br.com.sankhya.jape.sql.NativeSql;

/**
 * Consultas da acao btnBaixarDanfeAnexos. Somente SELECT.
 */
public class DanfeAnexosDAO {

	/** Limite por anexo para nao estourar memoria da sessao (30 MB). */
	private static final long TAMANHO_MAX_ANEXO = 30L * 1024L * 1024L;

	private final JdbcWrapper jdbc;

	public DanfeAnexosDAO(JdbcWrapper jdbc) {
		this.jdbc = jdbc;
	}

	public static class Nota {
		public BigDecimal nunota;
		public String numnota;
		public String tipmov;
		public String statusNfe;
	}

	public static class Anexo {
		public String nome;
		public byte[] conteudo;
	}

	// ------------------------------------------------------------------

	public String parametroTexto(String chave) throws Exception {
		NativeSql sql = null;
		ResultSet rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("CHAVE", chave);
			sql.appendSql("SELECT TOP 1 CAST(TEXTO AS VARCHAR(1000)) AS TEXTO FROM TSIPAR WHERE CHAVE = :CHAVE ORDER BY CODUSU");
			rs = sql.executeQuery();
			if (rs.next()) {
				String v = rs.getString("TEXTO");
				return (v == null || v.trim().length() == 0) ? null : v.trim();
			}
			return null;
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}
	}

	public BigDecimal buscarNunotaDoTitulo(BigDecimal nufin) throws Exception {
		NativeSql sql = null;
		ResultSet rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("NUFIN", nufin);
			sql.appendSql("SELECT NUNOTA FROM TGFFIN WHERE NUFIN = :NUFIN AND NUNOTA IS NOT NULL");
			rs = sql.executeQuery();
			return rs.next() ? rs.getBigDecimal("NUNOTA") : null;
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}
	}

	/**
	 * Se o NUNOTA for um pedido (TIPMOV P/O), devolve as notas geradas a partir dele.
	 * Caso contrario devolve o proprio NUNOTA.
	 */
	public Set<BigDecimal> resolverNotas(BigDecimal nunota) throws Exception {
		Set<BigDecimal> resultado = new LinkedHashSet<BigDecimal>();
		Nota nota = buscarNota(nunota);
		if (nota == null) {
			resultado.add(nunota);
			return resultado;
		}
		if ("P".equals(nota.tipmov) || "O".equals(nota.tipmov)) {
			NativeSql sql = null;
			ResultSet rs = null;
			try {
				sql = new NativeSql(jdbc);
				sql.setNamedParameter("NUNOTA", nunota);
				sql.appendSql("SELECT DISTINCT VAR.NUNOTA FROM TGFVAR VAR");
				sql.appendSql(" INNER JOIN TGFCAB CAB ON CAB.NUNOTA = VAR.NUNOTA");
				sql.appendSql(" WHERE VAR.NUNOTAORIG = :NUNOTA AND VAR.NUNOTA <> VAR.NUNOTAORIG");
				sql.appendSql("   AND CAB.TIPMOV NOT IN ('P', 'O')");
				rs = sql.executeQuery();
				while (rs.next()) {
					resultado.add(rs.getBigDecimal("NUNOTA"));
				}
			} finally {
				JdbcUtils.closeResultSet(rs);
				NativeSql.releaseResources(sql);
			}
		}
		if (resultado.isEmpty()) {
			resultado.add(nunota); // pedido ainda sem nota: baixa ao menos os anexos dele
		}
		return resultado;
	}

	public Nota buscarNota(BigDecimal nunota) throws Exception {
		NativeSql sql = null;
		ResultSet rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("NUNOTA", nunota);
			sql.appendSql("SELECT NUNOTA, NUMNOTA, TIPMOV, STATUSNFE FROM TGFCAB WHERE NUNOTA = :NUNOTA");
			rs = sql.executeQuery();
			if (!rs.next()) {
				return null;
			}
			Nota n = new Nota();
			n.nunota = rs.getBigDecimal("NUNOTA");
			BigDecimal numnota = rs.getBigDecimal("NUMNOTA");
			n.numnota = numnota == null ? "0" : numnota.toPlainString();
			n.tipmov = rs.getString("TIPMOV");
			n.statusNfe = rs.getString("STATUSNFE");
			return n;
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}
	}

	/** Pedidos (e demais documentos) que originaram a nota, em todos os niveis. */
	public List<BigDecimal> buscarPedidosOrigem(BigDecimal nunota) throws Exception {
		List<BigDecimal> lista = new ArrayList<BigDecimal>();
		NativeSql sql = null;
		ResultSet rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("NUNOTA", nunota);
			sql.appendSql("WITH ORIGEM AS (");
			sql.appendSql("  SELECT DISTINCT NUNOTAORIG, 1 AS NIVEL FROM TGFVAR WHERE NUNOTA = :NUNOTA AND NUNOTAORIG <> NUNOTA");
			sql.appendSql("  UNION ALL");
			sql.appendSql("  SELECT VAR.NUNOTAORIG, O.NIVEL + 1 FROM TGFVAR VAR");
			sql.appendSql("  INNER JOIN ORIGEM O ON O.NUNOTAORIG = VAR.NUNOTA");
			sql.appendSql("  WHERE VAR.NUNOTAORIG <> VAR.NUNOTA AND O.NIVEL < 5");
			sql.appendSql(") SELECT DISTINCT NUNOTAORIG FROM ORIGEM");
			rs = sql.executeQuery();
			while (rs.next()) {
				lista.add(rs.getBigDecimal("NUNOTAORIG"));
			}
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}
		return lista;
	}

	/**
	 * Anexos de um NUNOTA:
	 *  - TSIATA (anexos antigos, conteudo gravado no banco, TIPO = 'N')
	 *  - TSIANX (anexo por sistema, arquivo no repositorio do servidor)
	 */
	public List<Anexo> buscarAnexos(BigDecimal nunota, String dirRepositorio, List<String> avisos) throws Exception {
		List<Anexo> anexos = new ArrayList<Anexo>();

		// TSIATA
		NativeSql sql = null;
		ResultSet rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("NUNOTA", nunota);
			sql.appendSql("SELECT DESCRICAO, ARQUIVO, CONTEUDO FROM TSIATA WHERE CODATA = :NUNOTA AND TIPO = 'N'");
			rs = sql.executeQuery();
			while (rs.next()) {
				byte[] conteudo = rs.getBytes("CONTEUDO");
				if (conteudo == null || conteudo.length == 0) {
					continue;
				}
				Anexo a = new Anexo();
				a.nome = nomeAnexo(rs.getString("ARQUIVO"), rs.getString("DESCRICAO"));
				a.conteudo = conteudo;
				anexos.add(a);
			}
		} catch (Exception e) {
			avisos.add("Documento " + nunota + ": falha ao ler TSIATA - " + e.getMessage());
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}

		// TSIANX
		if (dirRepositorio == null) {
			return anexos;
		}
		sql = null;
		rs = null;
		try {
			sql = new NativeSql(jdbc);
			sql.setNamedParameter("PK", nunota.toPlainString() + "_CabecalhoNota");
			sql.appendSql("SELECT NOMEARQUIVO, CHAVEARQUIVO, DESCRICAO FROM TSIANX");
			sql.appendSql(" WHERE NOMEINSTANCIA = 'CabecalhoNota' AND PKREGISTRO = :PK");
			rs = sql.executeQuery();
			while (rs.next()) {
				String chave = rs.getString("CHAVEARQUIVO");
				String nome = nomeAnexo(rs.getString("NOMEARQUIVO"), rs.getString("DESCRICAO"));
				if (chave == null || chave.trim().length() == 0) {
					avisos.add("Documento " + nunota + ": anexo \"" + nome + "\" sem arquivo (pode ser link).");
					continue;
				}
				File arquivo = localizarNoRepositorio(dirRepositorio, chave.trim());
				if (arquivo == null) {
					avisos.add("Documento " + nunota + ": arquivo do anexo \"" + nome + "\" não encontrado no repositório.");
					continue;
				}
				if (arquivo.length() > TAMANHO_MAX_ANEXO) {
					avisos.add("Documento " + nunota + ": anexo \"" + nome + "\" maior que 30 MB, ignorado.");
					continue;
				}
				Anexo a = new Anexo();
				a.nome = nome;
				a.conteudo = lerArquivo(arquivo);
				anexos.add(a);
			}
		} catch (Exception e) {
			avisos.add("Documento " + nunota + ": falha ao ler TSIANX - " + e.getMessage());
		} finally {
			JdbcUtils.closeResultSet(rs);
			NativeSql.releaseResources(sql);
		}
		return anexos;
	}

	// ------------------------------------------------------------------

	/** Procura a chave do anexo nas pastas usuais do repositorio de arquivos. */
	private static File localizarNoRepositorio(String raiz, String chave) {
		String[] candidatos = new String[] {
				"Sistema/Anexos/CabecalhoNota/" + chave,
				"Sistema/Anexos/" + chave,
				chave
		};
		for (int i = 0; i < candidatos.length; i++) {
			File f = new File(raiz, candidatos[i]);
			if (f.isFile()) {
				return f;
			}
		}
		return null;
	}

	private static String nomeAnexo(String arquivo, String descricao) {
		if (arquivo != null && arquivo.trim().length() > 0) {
			String a = arquivo.trim().replace('\\', '/');
			return a.substring(a.lastIndexOf('/') + 1);
		}
		return descricao == null ? "anexo" : descricao.trim();
	}

	private static byte[] lerArquivo(File f) throws Exception {
		FileInputStream in = null;
		try {
			in = new FileInputStream(f);
			ByteArrayOutputStream out = new ByteArrayOutputStream((int) f.length());
			byte[] buf = new byte[8192];
			int n;
			while ((n = in.read(buf)) != -1) {
				out.write(buf, 0, n);
			}
			return out.toByteArray();
		} finally {
			if (in != null) {
				in.close();
			}
		}
	}
}

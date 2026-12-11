import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

import com.sankhya.util.SessionFile;

import br.com.sankhya.extensions.actionbutton.AcaoRotinaJava;
import br.com.sankhya.extensions.actionbutton.ContextoAcao;
import br.com.sankhya.extensions.actionbutton.Registro;
import br.com.sankhya.jape.EntityFacade;
import br.com.sankhya.jape.dao.JdbcWrapper;
import br.com.sankhya.modelcore.util.EntityFacadeFactory;
import br.com.sankhya.ws.ServiceContext;

/**
 * Botao de acao - Gerencia de Cobranca
 * Baixa, em um unico ZIP, a DANFE de cada nota selecionada e os anexos
 * da nota e dos pedidos de origem (TGFVAR).
 *
 * Aceita linhas com NUNOTA (tela de notas) ou NUFIN (tela de titulos).
 * Somente leitura: nao grava nada no banco.
 *
 * Parametros na TSIPAR (coluna TEXTO):
 *   DANFEJASPER_BC - caminho no servidor do layout da DANFE (.jasper ou .jrxml)
 *   DIRANEXOS_BC   - pasta raiz do repositorio de arquivos do Sankhya no servidor
 *
 * Java 7: sem lambdas, sem try-with-resources.
 */
public class btnBaixarDanfeAnexos implements AcaoRotinaJava {

	private static final int LIMITE_NOTAS = 50;

	@Override
	public void doAction(ContextoAcao contexto) throws Exception {

		Registro[] linhas = contexto.getLinhas();
		if (linhas == null || linhas.length == 0) {
			contexto.mostraErro("Selecione ao menos um registro.");
			return;
		}

		JdbcWrapper jdbc = null;
		final EntityFacade dwfFacade = EntityFacadeFactory.getDWFFacade();
		jdbc = dwfFacade.getJdbcWrapper();
		jdbc.openSession();

		try {
			DanfeAnexosDAO dao = new DanfeAnexosDAO(jdbc);

			// 1) Colher a selecao (validar tudo antes de gerar qualquer arquivo)
			Set<BigDecimal> notas = new LinkedHashSet<BigDecimal>();
			List<String> avisos = new ArrayList<String>();

			for (int i = 0; i < linhas.length; i++) {
				BigDecimal nunota = toBigDecimal(campo(linhas[i], "NUNOTA"));
				if (nunota == null) {
					BigDecimal nufin = toBigDecimal(campo(linhas[i], "NUFIN"));
					if (nufin != null) {
						nunota = dao.buscarNunotaDoTitulo(nufin);
						if (nunota == null) {
							avisos.add("Título " + nufin + " sem nota vinculada.");
						}
					}
				}
				if (nunota != null) {
					// Se o selecionado for um pedido, troca pelas notas geradas a partir dele
					notas.addAll(dao.resolverNotas(nunota));
				}
			}

			if (notas.isEmpty()) {
				contexto.mostraErro(mensagemErro(
						"Nenhuma nota encontrada nos registros selecionados.",
						"Os registros não têm NUNOTA/NUFIN ou os títulos não vêm de nota.",
						"Selecione títulos originados de nota fiscal.",
						avisos));
				return;
			}
			if (notas.size() > LIMITE_NOTAS) {
				contexto.mostraErro("Foram selecionadas " + notas.size()
						+ " notas. O limite por execução é " + LIMITE_NOTAS + ".");
				return;
			}

			String caminhoDanfe = dao.parametroTexto("DANFEJASPER_BC");
			String dirAnexos = dao.parametroTexto("DIRANEXOS_BC");
			if (caminhoDanfe == null) {
				avisos.add("Parâmetro DANFEJASPER_BC não configurado: DANFE não gerada.");
			}
			if (dirAnexos == null) {
				avisos.add("Parâmetro DIRANEXOS_BC não configurado: anexos do repositório (TSIANX) ignorados.");
			}

			DanfeGerador gerador = caminhoDanfe == null ? null : new DanfeGerador(caminhoDanfe);

			// 2) Montar o ZIP em memoria
			ByteArrayOutputStream buffer = new ByteArrayOutputStream();
			ZipOutputStream zip = new ZipOutputStream(buffer);
			Set<String> nomesUsados = new HashSet<String>();
			int qtdDanfe = 0;
			int qtdAnexos = 0;

			try {
				for (BigDecimal nunota : notas) {
					DanfeAnexosDAO.Nota nota = dao.buscarNota(nunota);
					if (nota == null) {
						avisos.add("Nota " + nunota + " não encontrada.");
						continue;
					}
					String pasta = "NF_" + nota.numnota + "_" + nunota + "/";

					// DANFE
					if (gerador != null) {
						if (!"A".equals(nota.statusNfe)) {
							avisos.add("Nota " + nota.numnota + ": NF-e não autorizada (STATUSNFE = "
									+ (nota.statusNfe == null ? "vazio" : nota.statusNfe) + "), DANFE não gerada.");
						} else {
							try {
								byte[] pdf = gerador.gerarPdf(jdbc.getConnection(), nunota);
								adicionar(zip, nomesUsados, pasta + "DANFE_" + nota.numnota + ".pdf", pdf);
								qtdDanfe++;
							} catch (Exception e) {
								avisos.add("Nota " + nota.numnota + ": erro ao gerar DANFE - " + e.getMessage());
							}
						}
					}

					// Anexos da nota e dos pedidos de origem
					List<BigDecimal> registros = new ArrayList<BigDecimal>();
					registros.add(nunota);
					registros.addAll(dao.buscarPedidosOrigem(nunota));

					for (BigDecimal reg : registros) {
						String prefixo = reg.equals(nunota) ? "anexos_nota/" : "anexos_pedido_" + reg + "/";
						List<DanfeAnexosDAO.Anexo> anexos = dao.buscarAnexos(reg, dirAnexos, avisos);
						for (DanfeAnexosDAO.Anexo anexo : anexos) {
							adicionar(zip, nomesUsados, pasta + prefixo + limparNome(anexo.nome), anexo.conteudo);
							qtdAnexos++;
						}
					}
				}
			} finally {
				zip.close();
			}

			if (qtdDanfe == 0 && qtdAnexos == 0) {
				contexto.mostraErro(mensagemErro(
						"Nenhum arquivo para baixar.",
						"As notas selecionadas não têm DANFE disponível nem anexos.",
						"Confira os avisos abaixo.",
						avisos));
				return;
			}

			// 3) Disponibilizar o download na sessao do usuario
			String nomeZip = "DANFE_Anexos_" + new SimpleDateFormat("yyyyMMdd_HHmmss").format(new Date()) + ".zip";
			String chave = "DANFEANX_" + UUID.randomUUID().toString().replace("-", "");
			SessionFile arquivo = SessionFile.createSessionFile(nomeZip, "application/zip", buffer.toByteArray());
			ServiceContext.getCurrent().putHttpSessionAttribute(chave, arquivo);

			// 4) Mensagem final montada uma vez
			StringBuilder msg = new StringBuilder();
			msg.append("Arquivo gerado: ").append(notas.size()).append(" nota(s), ")
			   .append(qtdDanfe).append(" DANFE(s) e ").append(qtdAnexos).append(" anexo(s).<br><br>");
			msg.append("<a href=\"/mge/visualizadorArquivos.mge?chaveArquivo=").append(chave)
			   .append("\" target=\"_blank\"><b>Clique aqui para baixar ").append(nomeZip).append("</b></a>");
			if (!avisos.isEmpty()) {
				msg.append("<br><br>Avisos:");
				for (String a : avisos) {
					msg.append("<br>- ").append(escaparHtml(a));
				}
			}
			contexto.setMensagemRetorno(msg.toString());

		} finally {
			JdbcWrapper.closeSession(jdbc);
		}
	}

	// ------------------------------------------------------------------

	private static Object campo(Registro linha, String nome) {
		try {
			return linha.getCampo(nome);
		} catch (Exception e) {
			return null; // campo nao existe na instancia da tela
		}
	}

	private static BigDecimal toBigDecimal(Object valor) {
		if (valor == null) {
			return null;
		}
		if (valor instanceof BigDecimal) {
			return (BigDecimal) valor;
		}
		try {
			return new BigDecimal(valor.toString().trim());
		} catch (Exception e) {
			return null;
		}
	}

	private static void adicionar(ZipOutputStream zip, Set<String> usados, String nome, byte[] conteudo) throws Exception {
		String unico = nome;
		int n = 2;
		while (usados.contains(unico.toLowerCase())) {
			int ponto = nome.lastIndexOf('.');
			int barra = nome.lastIndexOf('/');
			if (ponto > barra) {
				unico = nome.substring(0, ponto) + "_" + n + nome.substring(ponto);
			} else {
				unico = nome + "_" + n;
			}
			n++;
		}
		usados.add(unico.toLowerCase());
		zip.putNextEntry(new ZipEntry(unico));
		zip.write(conteudo);
		zip.closeEntry();
	}

	private static String limparNome(String nome) {
		if (nome == null || nome.trim().length() == 0) {
			return "anexo";
		}
		return nome.trim().replaceAll("[\\\\/:*?\"<>|]", "_");
	}

	private static String escaparHtml(String s) {
		return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
	}

	private static String mensagemErro(String mensagem, String motivo, String solucao, List<String> avisos) {
		StringBuilder sb = new StringBuilder();
		sb.append(mensagem).append("\nMotivo: ").append(motivo).append("\nSolução: ").append(solucao);
		for (String a : avisos) {
			sb.append("\n- ").append(a);
		}
		return sb.toString();
	}
}

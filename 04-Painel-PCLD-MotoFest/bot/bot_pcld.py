from datetime import datetime, time

import json
import cx_Oracle
import requests

import ConfigSql

# Código deste bot na AD_BOTCITY (ajustar para o código cadastrado para a PCLD)
CODBOT = 3

URL = "https://microworkcloud.com.br/api/integracao/terceiro"

# Período de movimentação consultado
DT_MOV_INI = "2026-01-01"
DT_MOV_FIN = "2026-12-31"

# Relatório de lançamentos da conta financeira 42 (PCLD)
FILTROS = [
    "GrupoEconomico=null",
    "LancamentosEstornados=False",
    "SomenteSemProvisao=True",
    "LancamentoTipoSistema=6,40,1,44,45,46,48,7,47,41,53,54,55,57,69",
    "Datademovimentacaofinal=" + DT_MOV_FIN,
    "Especie=null",
    "Operador=null",
    "ContaFinanceira=42",
    "Departamento=null",
    "Portador=null",
    "Origem=null",
    "Datademovimentacaoinicial=" + DT_MOV_INI,
    "Receita=null",
    "ComDocumentoFiscal=True",
    "DocumentoCancelado=False",
    "SomenteComProvisao=True",
    "Modalidadedecobranca=null",
    "Municipio=null",
    "RelacaoComercial=null",
    "Vendedor=null",
    "Pessoa=null",
]

SQL_INSERT = """
    INSERT INTO AD_FESTPCLD (
        NUPCLD, CODIGOPARCELA, CPFCNPJ, CODCLOUD, CODPARC, PESSOA, DEPARTAMENTO, EMPRESA,
        DOCUMENTO, NOTAFISCAL, NUMERO, ORIGEM, DTEMISSAO, DTVENC, DTMOVIMENTO,
        TIPOLANC, MODCOBRANCA, ESPECIE, CONTAFIN,
        VLRPARCELA, VLRLANC, VLRJUROS, VLRMULTA, VLRDESC, VLRTOTAL, VLRPERDIDO, VLRRECEBIDO,
        RECIBO, NOSSONUMERO, SITUACAO, VENDEDOR, APELIDOVEND, HISTORICO, OBSERVACOES, DTIMP)
    VALUES (
        :nupcld, :codigoparcela, :cpfcnpj, :codcloud,
        NVL((SELECT CODPARC FROM TGFPAR
              WHERE TGFPAR.CGC_CPF = REPLACE(REPLACE(REPLACE(:cpfcnpj, '.', ''), '/', ''), '-', '')
                AND ROWNUM = 1), 0),
        :pessoa, :departamento, :empresa,
        :documento, :notafiscal, :numero, :origem, :dtemissao, :dtvenc, :dtmovimento,
        :tipolanc, :modcobranca, :especie, :contafin,
        :vlrparcela, :vlrlanc, :vlrjuros, :vlrmulta, :vlrdesc, :vlrtotal, :vlrperdido, :vlrrecebido,
        :recibo, :nossonumero, :situacao, :vendedor, :apelidovend, :historico, :observacoes, SYSDATE)
"""


def dentro_do_horario():
    hr_atual = datetime.now().time()
    return time(9, 0, 0) < hr_atual <= time(19, 0, 0)


def baixar_dados():
    payload = json.dumps({
        "idrelatorioconfiguracao": 222,
        "idrelatorioconsulta": 109,
        "idrelatorioconfiguracaoleiaute": 222,
        "idrelatoriousuarioleiaute": 772,
        "ididioma": 1,
        "listaempresas": [1, 2, 3, 4],
        "filtros": ";".join(FILTROS),
    })
    headers = {
        "Content-Type": "application/json",
        "Authorization": "Bearer " + ConfigSql.tokenMicrowork,
    }
    response = requests.post(URL, headers=headers, data=payload, timeout=(30, 600))
    response.raise_for_status()
    return response.json()


def para_data(valor):
    # "2025-02-18T00:00:00" -> datetime
    if not valor:
        return None
    return datetime.strptime(valor[0:10], "%Y-%m-%d")


def para_int(valor):
    if valor is None or valor == "":
        return None
    return int(valor)


def texto(valor):
    if valor is None:
        return None
    valor = str(valor).strip()
    return valor if valor else None


def cod_cloud(pessoa):
    # "ANDRADAS NANGIMO OLIVEIRA (100595)" -> "100595"
    if not pessoa or "(" not in pessoa:
        return None
    return pessoa[pessoa.rfind("(") + 1: pessoa.rfind(")")]


def montar_registros(data_dict):
    registros = []
    for numreg, i in enumerate(data_dict, start=1):
        registros.append({
            "nupcld": numreg,
            "codigoparcela": para_int(i.get("codigoparcela")),
            "cpfcnpj": texto(i.get("cpfoucnpj")),
            "codcloud": cod_cloud(i.get("pessoa")),
            "pessoa": texto(i.get("pessoa")),
            "departamento": texto(i.get("descricaodepartamento")),
            "empresa": texto(i.get("empresa")),
            "documento": texto(i.get("documento")),
            "notafiscal": texto(i.get("notafiscal")),
            "numero": texto(i.get("numero")),
            "origem": texto(i.get("origem")),
            "dtemissao": para_data(i.get("emissao")),
            "dtvenc": para_data(i.get("vencimento")),
            "dtmovimento": para_data(i.get("movimento")),
            "tipolanc": texto(i.get("descricaofinanceirolancamentotiposistema")),
            "modcobranca": texto(i.get("modalidadecobranca")),
            "especie": texto(i.get("descricaoespecie")),
            "contafin": texto(i.get("descricaofinanceiroconta")),
            "vlrparcela": i.get("valorparcela"),
            "vlrlanc": i.get("valorlancamento"),
            "vlrjuros": i.get("juros"),
            "vlrmulta": i.get("multa"),
            "vlrdesc": i.get("desconto"),
            "vlrtotal": i.get("valortotal"),
            "vlrperdido": i.get("valorperdido"),
            "vlrrecebido": i.get("recebido"),
            "recibo": para_int(i.get("recibo")),
            "nossonumero": para_int(i.get("nossonumero")),
            "situacao": texto(i.get("situacao")),
            "vendedor": texto(i.get("vendedor")),
            "apelidovend": texto(i.get("apelidovendedor")),
            "historico": texto(i.get("historico")),
            "observacoes": texto(i.get("observacoes")),
        })
    return registros


def gravar(registros):
    # Limpa e insere na mesma transação: se o insert falhar, a tabela volta como estava
    conn = cx_Oracle.connect(ConfigSql.conStr)
    try:
        cur = conn.cursor()
        cur.execute("DELETE FROM AD_FESTPCLD")
        # HISTORICO e OBSERVACOES são CLOB (textos acima de 4000 bytes)
        cur.setinputsizes(historico=cx_Oracle.CLOB, observacoes=cx_Oracle.CLOB)
        cur.executemany(SQL_INSERT, registros)
        conn.commit()
        cur.close()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def main():
    if not dentro_do_horario():
        print("Bot fora do horário de execução")
        return

    print("Iniciando Bot PCLD")

    try:
        print("Baixando JSON")
        data_dict = baixar_dados()
    except Exception as e:
        print("Falha ao baixar arquivo JSON:", e)
        ConfigSql.geraLog(CODBOT, 2, "Falhou ao baixar JSON")
        ConfigSql.statusBot(CODBOT, 2)
        return

    registros = montar_registros(data_dict)
    if not registros:
        # Não limpa a tabela se a API não devolveu nada
        print("Nenhum registro retornado")
        ConfigSql.geraLog(CODBOT, 1, "Sucesso - nenhum registro retornado")
        ConfigSql.statusBot(CODBOT, 1)
        return

    try:
        gravar(registros)
    except Exception as e:
        print("Falha ao inserir na tabela:", e)
        ConfigSql.geraLog(CODBOT, 2, "Falhou ao inserir na AD_FESTPCLD")
        ConfigSql.statusBot(CODBOT, 2)
        return

    print("Finalizando Bot - %d registros importados" % len(registros))
    ConfigSql.geraLog(CODBOT, 1, "Sucesso - %d registros" % len(registros))
    ConfigSql.statusBot(CODBOT, 1)


if __name__ == "__main__":
    main()

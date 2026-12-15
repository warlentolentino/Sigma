import os

import cx_Oracle


cx_Oracle.init_oracle_client(lib_dir=r"C:\Program Files\Oracle\instantclient_21_7")

conStr = 'MOTOPRD/minhasenha@meuservidor:1521/xe'

# Token da API Microwork: definir a variável de ambiente MICROWORK_TOKEN na máquina do bot
tokenMicrowork = os.environ.get('MICROWORK_TOKEN', 'SUA_CREDENCIAL')


def statusBot(codbot, status):
    try:
        conn = cx_Oracle.connect(conStr)
        cur = conn.cursor()
        sqlText = "UPDATE AD_BOTCITY SET STATUSULTEXEC = :1, DTULTEXECUCAO = SYSDATE, QTDEXECUCOES = (CASE WHEN (:2 = 1) THEN NVL(QTDEXECUCOES,0) + 1 ELSE QTDEXECUCOES END) WHERE CODBOT = :3"
        cur.execute(sqlText, (status, status, codbot))
        conn.commit()

        cur.close()
        conn.close()
    except:
        print("Erro ao atualizar Status Bot")


def geraLog(codbot, status, ocorrencia):
    try:
        conn = cx_Oracle.connect(conStr)
        cur = conn.cursor()
        sqlText = "INSERT INTO AD_BOTLOG(CODBOT,SEQUENCIA,DTOCORRENCIA,OCORRENCIA) VALUES (:codbot,NVL((SELECT MAX(SEQUENCIA)+1 FROM AD_BOTLOG WHERE CODBOT = :codbot),1),SYSDATE,:ocorrencia)"
        cur.execute(sqlText, {'codbot': codbot, 'ocorrencia': ocorrencia})
        conn.commit()

        cur.close()
        conn.close()
    except:
        print("Erro ao gerar Log")

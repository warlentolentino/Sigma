# Painel PCLD – MotoFest

Indicador HTML5 do Sankhya (banco Oracle) com as baixas de títulos provisionados na conta financeira **PCLD (42)**, importadas da Microwork Cloud para a tabela adicional `AD_FESTPCLD`.

```
04-Painel-PCLD-MotoFest/
  index.jsp                 painel HTML5 (ECharts + AG Grid)
  index.zip                 index.jsp empacotado para importar no Sankhya
  metadata/AD_FESTPCLD.xml  metadado da tabela AD_FESTPCLD
  bot/bot_pcld.py           bot que baixa o relatório da Microwork e grava na AD_FESTPCLD
  bot/ConfigSql.py          conexão Oracle, token e log do bot (AD_BOTCITY / AD_BOTLOG)
```

## Fluxo

1. `bot_pcld.py` chama `POST https://microworkcloud.com.br/api/integracao/terceiro` (relatório 222 / consulta 109, conta financeira 42, movimento de `DT_MOV_INI` a `DT_MOV_FIN`).
2. Limpa a `AD_FESTPCLD` e insere o retorno **na mesma transação**. Se a API falhar ou não devolver nada, a tabela não é apagada.
3. O painel lê a `AD_FESTPCLD` direto pelo `snk:query`.

## Tabela AD_FESTPCLD

Chave `NUPCLD` (sequência da carga: 1, 2, 3… a cada importação). Correspondência com o JSON da Microwork:

| JSON | Campo | Tipo |
|---|---|---|
| codigoparcela | CODIGOPARCELA | Inteiro |
| cpfoucnpj | CPFCNPJ | Texto |
| pessoa | PESSOA (e CODCLOUD, o código entre parênteses) | Texto |
| — | CODPARC (busca na TGFPAR pelo CPF/CNPJ; 0 se não achar) | Inteiro |
| descricaodepartamento | DEPARTAMENTO | Texto |
| empresa | EMPRESA | Texto |
| documento / notafiscal / numero / origem | DOCUMENTO / NOTAFISCAL / NUMERO / ORIGEM | Texto |
| emissao / vencimento / movimento | DTEMISSAO / DTVENC / DTMOVIMENTO | Data |
| descricaofinanceirolancamentotiposistema | TIPOLANC | Texto |
| modalidadecobranca / descricaoespecie / descricaofinanceiroconta | MODCOBRANCA / ESPECIE / CONTAFIN | Texto |
| valorparcela, valorlancamento, juros, multa, desconto, valortotal, valorperdido, recebido | VLRPARCELA, VLRLANC, VLRJUROS, VLRMULTA, VLRDESC, VLRTOTAL, VLRPERDIDO, VLRRECEBIDO | Decimal (2) |
| recibo / nossonumero | RECIBO / NOSSONUMERO | Inteiro |
| situacao / vendedor / apelidovendedor | SITUACAO / VENDEDOR / APELIDOVEND | Texto |
| historico / observacoes | HISTORICO / OBSERVACOES | Texto longo (CLOB) |
| — | DTIMP (data e hora da importação) | Data e hora |

No `metadata/AD_FESTPCLD.xml` versionado, o endereço do banco em `exportInfo/urlConnection` foi trocado por `SERVIDOR/SERVICO` (o repositório é público). É só informação de origem da exportação.

## Bot

- Python com `cx_Oracle` e `requests`; Oracle Instant Client em `C:\Program Files\Oracle\instantclient_21_7`.
- **Token da Microwork:** variável de ambiente `MICROWORK_TOKEN` na máquina do bot. Nunca escrever o token no código.
- **Conexão:** `conStr` em `ConfigSql.py` está com valor de exemplo; preencher só na máquina do bot e não versionar.
- **Código do bot:** `CODBOT = 3` em `bot_pcld.py` é provisório; ajustar para o código cadastrado na `AD_BOTCITY`.
- Roda só entre 9h e 19h. Ajustar `DT_MOV_INI` / `DT_MOV_FIN` na virada do ano.

## Painel

- **Cards:** Total PCLD e um card por departamento (gerados a partir dos dados). Clicar no card filtra a tela.
- **Filtros:** ano, mês / trimestre / ano (pela data de movimento), tipo (Baixa de Títulos ou Renegociações), pessoa (nome, código cloud ou CPF/CNPJ) e vendedor (clicando no gráfico). Os filtros ativos aparecem como etiquetas com "×".
- **Gráficos:** evolutivo mensal (principal + juros/multa e quantidade de parcelas), Top 10 Pessoas e Top 10 Vendedores. Renegociações vêm sem vendedor e aparecem como "SEM VENDEDOR".
- **Detalhamento:** grade com exportação CSV. Duplo clique abre `br.com.sankhya.menu.adicional.AD_FESTPCLD` filtrando pelo `NUPCLD`.
- **Tipo:** é Renegociação quando a observação começa com "Renegociação" ou o título não tem nota fiscal; senão, Baixa de Títulos.

## Publicar

1. Importar `metadata/AD_FESTPCLD.xml` no Dicionário de Dados e conferir a tela adicional `AD_FESTPCLD`.
2. Rodar o bot uma vez e conferir a carga (`SELECT COUNT(*), SUM(VLRRECEBIDO) FROM AD_FESTPCLD`).
3. Importar `index.zip` como componente HTML5 no Construtor de Componentes de BI.

## Pontos a validar

- Duplo clique abrindo a tela adicional no registro certo (testado só fora do Sankhya).
- Tamanho dos campos texto criados pelo metadado (nomes de pessoa e vendedor longos).
- A regra de Baixa x Renegociação com mais meses de dados.

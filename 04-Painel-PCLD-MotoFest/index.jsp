<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" isELIgnored="false" %>
<!DOCTYPE html>
<%@ page import="java.util.*" %>
<%@ taglib uri="http://java.sun.com/jstl/core_rt" prefix="c" %>
<%@ taglib prefix="snk" uri="/WEB-INF/tld/sankhyaUtil.tld" %>
<html lang="pt-BR">

<head>
  <snk:load />
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Painel PCLD - Recuperação de Créditos</title>
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;600;800;900&display=swap" rel="stylesheet">
  <script src="https://cdn.jsdelivr.net/npm/echarts@5.5.0/dist/echarts.min.js"></script>
  <script src="https://cdn.jsdelivr.net/npm/ag-grid-community@31.2.1/dist/ag-grid-community.min.js"></script>
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/ag-grid-community@31.2.1/styles/ag-grid.css">
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/ag-grid-community@31.2.1/styles/ag-theme-alpine.css">

  <%-- Banco Oracle (MOTOPRD). Datas saem como texto YYYY-MM-DD para o JS não depender do formato da sessão. --%>
  <snk:query var="dados">
    SELECT P.NUPCLD
         , P.CODIGOPARCELA
         , P.CPFCNPJ
         , P.CODPARC
         , P.CODCLOUD
         , P.PESSOA
         , NVL(P.DEPARTAMENTO, 'SEM DEPARTAMENTO') AS DEPARTAMENTO
         , P.EMPRESA
         , P.DOCUMENTO
         , P.NOTAFISCAL
         , TO_CHAR(P.DTEMISSAO, 'YYYY-MM-DD')   AS DTEMISSAO
         , TO_CHAR(P.DTVENC, 'YYYY-MM-DD')      AS DTVENC
         , TO_CHAR(P.DTMOVIMENTO, 'YYYY-MM-DD') AS DTMOVIMENTO
         , P.MODCOBRANCA
         , NVL(P.VLRPARCELA, 0)  AS VLRPARCELA
         , NVL(P.VLRLANC, 0)     AS VLRLANC
         , NVL(P.VLRJUROS, 0)    AS VLRJUROS
         , NVL(P.VLRMULTA, 0)    AS VLRMULTA
         , NVL(P.VLRDESC, 0)     AS VLRDESC
         , NVL(P.VLRPERDIDO, 0)  AS VLRPERDIDO
         , NVL(P.VLRRECEBIDO, 0) AS VLRRECEBIDO
         , P.RECIBO
         , P.NOSSONUMERO
         , P.SITUACAO
         , P.VENDEDOR
         , CASE WHEN UPPER(DBMS_LOB.SUBSTR(P.OBSERVACOES, 30, 1)) LIKE 'RENEGOCIA%'
                  OR P.NOTAFISCAL IS NULL
                THEN 'RENEGOCIACAO' ELSE 'TITULO' END AS GRUPO
         , DBMS_LOB.SUBSTR(P.HISTORICO, 1000, 1)   AS HISTORICO
         , DBMS_LOB.SUBSTR(P.OBSERVACOES, 1000, 1) AS OBSERVACOES
         , TO_CHAR(P.DTIMP, 'DD/MM/YYYY HH24:MI')  AS DTIMP
      FROM AD_FESTPCLD P
     WHERE P.DTMOVIMENTO IS NOT NULL
  </snk:query>

  <style>
    :root {
      --bg: #f8fafc;
      --card-bg: #ffffff;
      --text-main: #0f172a;
      --text-muted: #64748b;
      --border: #e2e8f0;
    }

    * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Inter', sans-serif; }

    body { background-color: var(--bg); color: var(--text-main); padding: 10px; }

    .app-container { max-width: 1400px; margin: 0 auto; display: flex; flex-direction: column; gap: 8px; }

    header {
      display: flex; justify-content: space-between; align-items: flex-start;
      background: var(--card-bg); padding: 8px 16px; border-radius: 12px;
      box-shadow: 0 4px 15px rgba(15, 23, 42, 0.04); border: 1px solid var(--border);
      flex-wrap: wrap; gap: 8px;
    }

    .title-group h1 { font-size: 20px; font-weight: 800; letter-spacing: -0.5px; }
    .title-group p { color: var(--text-muted); font-size: 11px; margin-top: 2px; }

    .filter-chips { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 8px; }
    .chip {
      display: inline-flex; align-items: center; gap: 6px; background: #eff6ff; color: #1d4ed8;
      border: 1px solid #bfdbfe; border-radius: 999px; padding: 3px 10px; font-size: 11px; font-weight: 700;
    }
    .chip button { border: none; background: none; color: #1d4ed8; cursor: pointer; font-size: 13px; line-height: 1; }

    .header-controls { display: flex; flex-direction: column; align-items: flex-end; gap: 6px; }
    .controls-row { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; justify-content: flex-end; }

    .toggle { display: flex; background: #f1f5f9; border-radius: 999px; padding: 2px; border: 1px solid var(--border); }
    .toggle button {
      border: none; background: transparent; padding: 6px 14px; border-radius: 999px;
      font-size: 12px; font-weight: 600; color: var(--text-muted); cursor: pointer; transition: all 0.3s ease;
    }
    .toggle button.active { background: #ffffff; color: var(--text-main); box-shadow: 0 2px 8px rgba(0, 0, 0, 0.08); }

    .year-select, .pessoa-input {
      padding: 5px 12px; border-radius: 999px; border: 1px solid var(--border);
      font-size: 12px; font-weight: 600; color: var(--text-main); background: #fff; outline: none;
    }
    .year-select { cursor: pointer; }
    .pessoa-input { width: 300px; }
    .pessoa-input:focus { border-color: #93c5fd; }

    .sub-options { display: flex; gap: 4px; flex-wrap: wrap; justify-content: flex-end; }
    .sub-options button {
      border: 1px solid var(--border); background: #ffffff; padding: 4px 10px; border-radius: 999px;
      font-size: 11px; font-weight: 600; color: var(--text-muted); cursor: pointer; transition: all 0.2s ease;
    }
    .sub-options button:hover { border-color: #cbd5e1; color: var(--text-main); }
    .sub-options button.active { background: var(--text-main); color: #ffffff; border-color: var(--text-main); }

    .summary-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 8px; }

    .summary-card {
      background: var(--card-bg); border-radius: 16px; padding: 12px;
      box-shadow: 0 4px 15px rgba(15, 23, 42, 0.04); border: 1px solid var(--border);
      position: relative; overflow: hidden; cursor: pointer;
      transition: transform 0.3s ease, box-shadow 0.3s ease, opacity 0.3s ease;
    }
    .summary-card:hover { transform: translateY(-2px); box-shadow: 0 8px 20px rgba(15, 23, 42, 0.08); }
    .summary-card.dim { opacity: 0.35; }
    .summary-card.selected { box-shadow: 0 0 0 2px var(--card-color), 0 8px 20px rgba(15, 23, 42, 0.08); }

    .card-header { display: flex; align-items: center; gap: 8px; margin-bottom: 6px; }
    .card-icon {
      width: 32px; height: 32px; border-radius: 8px; display: flex; align-items: center; justify-content: center;
      color: white; font-weight: 800; font-size: 14px; background: var(--card-color);
    }
    .card-title { font-size: 15px; font-weight: 800; flex: 1; }
    .card-share { font-size: 11px; font-weight: 700; color: var(--text-muted); }

    .card-body { display: flex; gap: 16px; align-items: stretch; }
    .metrics-list { flex: 1; display: flex; flex-direction: column; gap: 4px; }
    .metric-row {
      display: flex; justify-content: space-between; align-items: center;
      padding-bottom: 6px; border-bottom: 1px dashed var(--border);
    }
    .metric-row:last-child { border-bottom: none; padding-bottom: 0; }
    .metric-label { font-size: 11px; color: var(--text-muted); font-weight: 600; }
    .metric-value { font-size: 13px; font-weight: 800; }
    .metric-row.highlight .metric-value { font-size: 16px; color: var(--card-color); }

    .progress-track {
      width: 8px; background: #f1f5f9; border-radius: 4px; overflow: hidden;
      display: flex; flex-direction: column-reverse;
    }
    .progress-fill {
      width: 100%; height: 0%; border-radius: 4px; background: var(--card-color);
      transition: height 0.8s cubic-bezier(0.4, 0, 0.2, 1);
    }

    .panel {
      background: var(--card-bg); border-radius: 16px; padding: 12px;
      box-shadow: 0 4px 15px rgba(15, 23, 42, 0.04); border: 1px solid var(--border);
    }
    .section-title { font-size: 15px; font-weight: 800; margin-bottom: 6px; text-align: center; }
    .section-hint { font-size: 10px; color: var(--text-muted); text-align: center; margin-top: -4px; margin-bottom: 4px; }

    .charts-row { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
    @media (max-width: 900px) { .charts-row { grid-template-columns: 1fr; } }
    .chart-evol { height: 260px; width: 100%; }
    .chart-box { height: 300px; width: 100%; }

    .grid-head { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; }
    .btn-export {
      border: 1px solid var(--border); background: #fff; padding: 6px 14px; border-radius: 999px;
      font-size: 11px; font-weight: 700; color: var(--text-main); cursor: pointer;
    }
    .btn-export:hover { border-color: #cbd5e1; }

    .footer-info { font-size: 10px; color: var(--text-muted); text-align: right; }

    #data-source { display: none; }

    .ag-theme-alpine { --ag-font-size: 11px; }
    .ag-theme-alpine .ag-header-cell-text { font-size: 11px !important; font-weight: 700; }
  </style>
</head>

<body>

  <div id="data-source">
    <c:forEach items="${dados.rows}" var="r">
      <div class="data-row"
        data-nupcld="${r.NUPCLD}"
        data-codigoparcela="${r.CODIGOPARCELA}"
        data-cpfcnpj="<c:out value='${r.CPFCNPJ}'/>"
        data-codparc="${r.CODPARC}"
        data-codcloud="<c:out value='${r.CODCLOUD}'/>"
        data-pessoa="<c:out value='${r.PESSOA}'/>"
        data-departamento="<c:out value='${r.DEPARTAMENTO}'/>"
        data-empresa="<c:out value='${r.EMPRESA}'/>"
        data-documento="<c:out value='${r.DOCUMENTO}'/>"
        data-notafiscal="<c:out value='${r.NOTAFISCAL}'/>"
        data-dtemissao="${r.DTEMISSAO}"
        data-dtvenc="${r.DTVENC}"
        data-dtmovimento="${r.DTMOVIMENTO}"
        data-modcobranca="<c:out value='${r.MODCOBRANCA}'/>"
        data-vlrparcela="${r.VLRPARCELA}"
        data-vlrlanc="${r.VLRLANC}"
        data-vlrjuros="${r.VLRJUROS}"
        data-vlrmulta="${r.VLRMULTA}"
        data-vlrdesc="${r.VLRDESC}"
        data-vlrperdido="${r.VLRPERDIDO}"
        data-vlrrecebido="${r.VLRRECEBIDO}"
        data-recibo="${r.RECIBO}"
        data-nossonumero="${r.NOSSONUMERO}"
        data-situacao="<c:out value='${r.SITUACAO}'/>"
        data-vendedor="<c:out value='${r.VENDEDOR}'/>"
        data-grupo="${r.GRUPO}"
        data-historico="<c:out value='${r.HISTORICO}'/>"
        data-observacoes="<c:out value='${r.OBSERVACOES}'/>"
        data-dtimp="${r.DTIMP}">
      </div>
    </c:forEach>
  </div>

  <div class="app-container">
    <header>
      <div class="title-group">
        <h1>PCLD - Recuperação de Créditos</h1>
        <p>Baixas de títulos provisionados (conta PCLD) por data de movimento</p>
        <div id="filter-chips" class="filter-chips"></div>
      </div>

      <div class="header-controls">
        <div class="controls-row">
          <input id="pessoaInput" class="pessoa-input" list="pessoaList" placeholder="Filtrar pessoa (nome, código ou CPF/CNPJ)" autocomplete="off" />
          <datalist id="pessoaList"></datalist>
          <select id="yearSelect" class="year-select" onchange="changeYear(this.value)"></select>
          <div class="toggle">
            <button id="btnPeriodMES" class="active" onclick="setPeriodType('MES')">Mês</button>
            <button id="btnPeriodTRIMESTRE" onclick="setPeriodType('TRIMESTRE')">Trimestre</button>
            <button id="btnPeriodANO" onclick="setPeriodType('ANO')">Ano</button>
          </div>
        </div>

        <div id="subMES" class="sub-options"></div>
        <div id="subTRIMESTRE" class="sub-options" style="display:none;"></div>
        <div id="subANO" class="sub-options" style="display:none;">
          <button id="btnAno" class="active"></button>
        </div>

        <div class="toggle" id="tipoToggle">
          <button data-tipo="TODOS" class="active" onclick="setTipo('TODOS')">Todos os tipos</button>
          <button data-tipo="TITULO" onclick="setTipo('TITULO')">Baixa de Títulos</button>
          <button data-tipo="RENEGOCIACAO" onclick="setTipo('RENEGOCIACAO')">Renegociações</button>
        </div>
      </div>
    </header>

    <!-- Cards: Total + um por Departamento (montados pelo JS) -->
    <div id="cards" class="summary-grid"></div>

    <div class="panel">
      <div class="section-title">Evolutivo Mensal - <span id="evol-ano"></span></div>
      <div class="section-hint">Clique em um mês para filtrar</div>
      <div id="chart-evol" class="chart-evol"></div>
    </div>

    <div class="charts-row">
      <div class="panel">
        <div class="section-title">Top 10 Pessoas (período)</div>
        <div class="section-hint">Clique em uma pessoa para filtrar</div>
        <div id="chart-pessoas" class="chart-box"></div>
      </div>
      <div class="panel">
        <div class="section-title">Top 10 Vendedores (período)</div>
        <div class="section-hint">Clique em um vendedor para filtrar</div>
        <div id="chart-vendedores" class="chart-box"></div>
      </div>
    </div>

    <div class="panel">
      <div class="grid-head">
        <div class="section-title" style="margin:0;">Detalhamento</div>
        <button class="btn-export" onclick="exportarCsv()">Exportar CSV</button>
      </div>
      <div id="myGrid" class="ag-theme-alpine" style="height: 420px; width: 100%;"></div>
      <div class="footer-info" id="footer-info" style="margin-top:6px;"></div>
    </div>
  </div>

  <script>
    var MESES = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    var TIPO_LABEL = { 'TITULO': 'Baixa de Títulos', 'RENEGOCIACAO': 'Renegociações' };
    var CORES_DEPTO = ['#059669', '#7c3aed', '#f59e0b', '#0ea5e9', '#ef4444', '#db2777', '#65a30d', '#475569'];
    var COR_TOTAL = '#2563eb';

    function parseNum(val) {
      if (val === null || val === undefined || val === '') return 0;
      var n = Number(String(val).replace(',', '.'));
      return isNaN(n) ? 0 : n;
    }
    function formatMoney(val) {
      return Number(val || 0).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
    }
    function formatShortMoney(val) {
      var a = Math.abs(val);
      if (a >= 1000000) return (val / 1000000).toFixed(1).replace('.', ',') + 'M';
      if (a >= 1000) return (val / 1000).toFixed(1).replace('.', ',') + 'K';
      return Number(val || 0).toLocaleString('pt-BR', { maximumFractionDigits: 0 });
    }
    function formatPct(val) {
      return val.toLocaleString('pt-BR', { minimumFractionDigits: 1, maximumFractionDigits: 1 }) + '%';
    }
    function formatDate(params) {
      var v = params && params.value;
      if (!v) return '';
      var p = String(v).split('-');
      return p.length === 3 ? p[2] + '/' + p[1] + '/' + p[0] : v;
    }
    function diasEntre(dtIni, dtFim) {
      if (!dtIni || !dtFim) return null;
      var a = new Date(dtIni + 'T00:00:00'), b = new Date(dtFim + 'T00:00:00');
      return Math.round((b - a) / 86400000);
    }
    function escHtml(s) {
      return String(s).replace(/[&<>"']/g, function (c) {
        return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
      });
    }
    function normaliza(s) {
      return String(s || '').toUpperCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
    }
    function jsStr(s) {
      return "'" + String(s).replace(/\\/g, '\\\\').replace(/'/g, "\\'") + "'";
    }

    var today = new Date();
    var currentMonth = today.getMonth() + 1;
    var currentYear = today.getFullYear();
    var currentTrimester = Math.ceil(currentMonth / 3);

    // ========= Leitura do dataset =========
    var rawData = [];
    var dtImportacao = '';
    document.querySelectorAll('.data-row').forEach(function (el) {
      function g(n) { return el.getAttribute('data-' + n) || ''; }
      var dtmov = g('dtmovimento');
      var partes = dtmov.split('-');
      var mes = parseInt(partes[1], 10) || 0;
      var juros = parseNum(g('vlrjuros')), multa = parseNum(g('vlrmulta'));
      if (g('dtimp')) dtImportacao = g('dtimp');

      var r = {
        nupcld: g('nupcld'),
        codigoparcela: g('codigoparcela'),
        cpfcnpj: g('cpfcnpj'),
        codparc: g('codparc'),
        codcloud: g('codcloud'),
        pessoa: g('pessoa'),
        departamento: g('departamento') || 'SEM DEPARTAMENTO',
        empresa: g('empresa'),
        documento: g('documento'),
        notafiscal: g('notafiscal'),
        dtemissao: g('dtemissao'),
        dtvenc: g('dtvenc'),
        dtmovimento: dtmov,
        diasatraso: diasEntre(g('dtvenc'), dtmov),
        modcobranca: g('modcobranca'),
        vlrparcela: parseNum(g('vlrparcela')),
        vlrlanc: parseNum(g('vlrlanc')),
        vlrjuros: juros,
        vlrmulta: multa,
        vlrencargos: juros + multa,
        vlrdesc: parseNum(g('vlrdesc')),
        vlrperdido: parseNum(g('vlrperdido')),
        vlrrecebido: parseNum(g('vlrrecebido')),
        recibo: g('recibo'),
        nossonumero: g('nossonumero'),
        situacao: g('situacao'),
        vendedor: g('vendedor') || 'SEM VENDEDOR',
        grupo: g('grupo'),
        historico: g('historico'),
        observacoes: g('observacoes'),
        ano: parseInt(partes[0], 10) || 0,
        mes: mes,
        trimestre: Math.ceil(mes / 3)
      };
      // Texto usado na busca por pessoa: nome, código cloud, código do parceiro e CPF/CNPJ com e sem máscara
      r.busca = normaliza(r.pessoa + ' ' + r.codcloud + ' ' + r.codparc + ' ' + r.cpfcnpj + ' ' + r.cpfcnpj.replace(/\D/g, ''));
      rawData.push(r);
    });

    // ========= Estado dos filtros =========
    var filtro = {
      periodo: 'MES',
      sub: { 'MES': currentMonth, 'TRIMESTRE': currentTrimester, 'ANO': currentYear },
      tipo: 'TODOS',
      depto: 'TODOS',
      pessoa: '',
      vendedor: ''
    };

    // Cor fixa por departamento (ordem alfabética), para o card não mudar de cor ao trocar o período
    var departamentos = Object.keys(rawData.reduce(function (acc, r) { acc[r.departamento] = true; return acc; }, {})).sort();
    var corDepto = {};
    departamentos.forEach(function (d, i) { corDepto[d] = CORES_DEPTO[i % CORES_DEPTO.length]; });

    function noPeriodo(r) {
      if (r.ano !== filtro.sub['ANO']) return false;
      if (filtro.periodo === 'MES') return r.mes === filtro.sub['MES'];
      if (filtro.periodo === 'TRIMESTRE') return r.trimestre === filtro.sub['TRIMESTRE'];
      return true;
    }
    function noTipo(r) { return filtro.tipo === 'TODOS' || r.grupo === filtro.tipo; }
    function noVendedor(r) { return !filtro.vendedor || r.vendedor === filtro.vendedor; }
    function noDepto(r) { return filtro.depto === 'TODOS' || r.departamento === filtro.depto; }
    function naPessoa(r) {
      if (!filtro.pessoa) return true;
      var termo = normaliza(filtro.pessoa);
      if (r.busca.indexOf(termo) >= 0) return true;
      var digitos = termo.replace(/\D/g, '');
      return digitos.length >= 5 && r.busca.indexOf(digitos) >= 0;
    }

    // ========= Controles =========
    function initFilters() {
      var anos = {};
      anos[currentYear] = true;
      rawData.forEach(function (r) { if (r.ano) anos[r.ano] = true; });
      var lista = Object.keys(anos).map(Number).sort(function (a, b) { return b - a; });

      var yearSelect = document.getElementById('yearSelect');
      lista.forEach(function (y) {
        var opt = document.createElement('option');
        opt.value = y; opt.textContent = y;
        if (y === currentYear) opt.selected = true;
        yearSelect.appendChild(opt);
      });

      var subMes = document.getElementById('subMES');
      MESES.forEach(function (m, i) {
        var b = document.createElement('button');
        b.textContent = m;
        if (i + 1 === currentMonth) b.className = 'active';
        b.onclick = function () { setSubPeriod('MES', i + 1); };
        subMes.appendChild(b);
      });

      var subTri = document.getElementById('subTRIMESTRE');
      [1, 2, 3, 4].forEach(function (t) {
        var b = document.createElement('button');
        b.textContent = 'T' + t;
        if (t === currentTrimester) b.className = 'active';
        b.onclick = function () { setSubPeriod('TRIMESTRE', t); };
        subTri.appendChild(b);
      });

      document.getElementById('btnAno').textContent = currentYear;

      // Lista de pessoas para o autocompletar
      var pessoas = {};
      rawData.forEach(function (r) { if (r.pessoa) pessoas[r.pessoa] = true; });
      var dl = document.getElementById('pessoaList');
      Object.keys(pessoas).sort().forEach(function (p) {
        var o = document.createElement('option');
        o.value = p;
        dl.appendChild(o);
      });

      var timer = null;
      document.getElementById('pessoaInput').addEventListener('input', function (ev) {
        clearTimeout(timer);
        timer = setTimeout(function () { setPessoa(ev.target.value.trim(), true); }, 300);
      });

      document.getElementById('footer-info').textContent = dtImportacao ? 'Última importação: ' + dtImportacao : '';
    }

    function changeYear(y) {
      filtro.sub['ANO'] = parseInt(y, 10);
      document.getElementById('btnAno').textContent = y;
      updateDashboard();
    }

    function setPeriodType(type) {
      filtro.periodo = type;
      ['MES', 'TRIMESTRE', 'ANO'].forEach(function (t) {
        document.getElementById('btnPeriod' + t).classList.toggle('active', t === type);
        document.getElementById('sub' + t).style.display = t === type ? 'flex' : 'none';
      });
      updateDashboard();
    }

    function setSubPeriod(type, val) {
      filtro.sub[type] = val;
      document.querySelectorAll('#sub' + type + ' button').forEach(function (b, i) {
        b.classList.toggle('active', i + 1 === val);
      });
      updateDashboard();
    }

    function setTipo(tipo) {
      filtro.tipo = (filtro.tipo === tipo && tipo !== 'TODOS') ? 'TODOS' : tipo;
      document.querySelectorAll('#tipoToggle button').forEach(function (b) {
        b.classList.toggle('active', b.getAttribute('data-tipo') === filtro.tipo);
      });
      updateDashboard();
    }

    function setDepto(depto) {
      filtro.depto = (filtro.depto === depto) ? 'TODOS' : depto;
      updateDashboard();
    }

    function setPessoa(valor, digitando) {
      filtro.pessoa = valor || '';
      if (!digitando) document.getElementById('pessoaInput').value = filtro.pessoa;
      updateDashboard();
    }

    function setVendedor(v) {
      filtro.vendedor = (filtro.vendedor === v) ? '' : (v || '');
      updateDashboard();
    }

    function renderChips() {
      var chips = [];
      if (filtro.depto !== 'TODOS') chips.push({ txt: 'Departamento: ' + filtro.depto, fn: 'setDepto(' + jsStr(filtro.depto) + ')' });
      if (filtro.tipo !== 'TODOS') chips.push({ txt: 'Tipo: ' + TIPO_LABEL[filtro.tipo], fn: "setTipo('TODOS')" });
      if (filtro.pessoa) chips.push({ txt: 'Pessoa: ' + filtro.pessoa, fn: "setPessoa('')" });
      if (filtro.vendedor) chips.push({ txt: 'Vendedor: ' + filtro.vendedor, fn: "setVendedor('')" });
      document.getElementById('filter-chips').innerHTML = chips.map(function (c) {
        return '<span class="chip">' + escHtml(c.txt) + '<button title="Remover filtro" onclick="' + escHtml(c.fn) + '">&times;</button></span>';
      }).join('');
    }

    // ========= Cards por departamento =========
    function totaliza(lista) {
      var t = { recebido: 0, principal: 0, encargos: 0, qtd: 0, pessoas: {} };
      lista.forEach(function (r) {
        t.recebido += r.vlrrecebido;
        t.principal += r.vlrlanc;
        t.encargos += r.vlrencargos;
        t.qtd += 1;
        t.pessoas[r.cpfcnpj || r.pessoa] = true;
      });
      t.npessoas = Object.keys(t.pessoas).length;
      return t;
    }

    function htmlCard(titulo, icone, cor, t, totalGeral, onclick, classes) {
      var pct = totalGeral > 0 ? (t.recebido / totalGeral) * 100 : 0;
      return '<div class="summary-card ' + classes + '" style="--card-color:' + cor + '" onclick="' + escHtml(onclick) + '">' +
        '<div class="card-header"><div class="card-icon">' + escHtml(icone) + '</div>' +
        '<div class="card-title">' + escHtml(titulo) + '</div>' +
        '<div class="card-share">' + formatPct(pct) + '</div></div>' +
        '<div class="card-body"><div class="metrics-list">' +
        '<div class="metric-row highlight"><span class="metric-label">Vlr. Recebido</span><span class="metric-value">' + formatMoney(t.recebido) + '</span></div>' +
        '<div class="metric-row"><span class="metric-label">Principal</span><span class="metric-value">' + formatMoney(t.principal) + '</span></div>' +
        '<div class="metric-row"><span class="metric-label">Juros + Multa</span><span class="metric-value">' + formatMoney(t.encargos) + '</span></div>' +
        '<div class="metric-row"><span class="metric-label">Parcelas / Pessoas</span><span class="metric-value">' + t.qtd + ' / ' + t.npessoas + '</span></div>' +
        '</div><div class="progress-track"><div class="progress-fill" style="height:' + Math.min(pct, 100) + '%"></div></div></div></div>';
    }

    function updateCards(base) {
      // Os cards usam todos os filtros, exceto o de departamento, para mostrar os departamentos lado a lado
      var tTotal = totaliza(base);
      var html = htmlCard('Total PCLD', 'T', COR_TOTAL, tTotal, tTotal.recebido,
        "setDepto('TODOS')", filtro.depto === 'TODOS' ? 'selected' : '');

      departamentos.map(function (d) {
        return { depto: d, t: totaliza(base.filter(function (r) { return r.departamento === d; })) };
      }).filter(function (x) {
        // Só mostra departamento com lançamento nos filtros atuais (o selecionado fica, para poder desmarcar)
        return x.t.qtd > 0 || x.depto === filtro.depto;
      }).sort(function (a, b) { return b.t.recebido - a.t.recebido; })
        .forEach(function (x) {
          var cls = filtro.depto === 'TODOS' ? '' : (filtro.depto === x.depto ? 'selected' : 'dim');
          html += htmlCard(x.depto, x.depto.charAt(0), corDepto[x.depto], x.t, tTotal.recebido,
            'setDepto(' + jsStr(x.depto) + ')', cls);
        });

      document.getElementById('cards').innerHTML = html;
    }

    // ========= Gráficos e grid =========
    var chartEvol = echarts.init(document.getElementById('chart-evol'));
    var chartPessoas = echarts.init(document.getElementById('chart-pessoas'));
    var chartVend = echarts.init(document.getElementById('chart-vendedores'));

    chartEvol.on('click', function (p) {
      if (p.componentType !== 'series') return;
      setPeriodType('MES');
      setSubPeriod('MES', p.dataIndex + 1);
    });
    chartPessoas.on('click', function (p) {
      if (p.componentType === 'series') setPessoa(p.name);
      else if (p.componentType === 'yAxis') setPessoa(p.value);
    });
    chartVend.on('click', function (p) {
      if (p.componentType === 'series') setVendedor(p.name);
      else if (p.componentType === 'yAxis') setVendedor(p.value);
    });

    var gridApi = null;
    var gridOptions = {
      columnDefs: [
        { field: 'dtmovimento', headerName: 'Dt. Movimento', width: 120, valueFormatter: formatDate, sort: 'desc' },
        { field: 'departamento', headerName: 'Departamento', width: 125 },
        { field: 'grupo', headerName: 'Tipo', width: 145, cellRenderer: function (p) {
            var reneg = p.value === 'RENEGOCIACAO';
            var cor = reneg ? '#7c3aed' : '#059669';
            return '<span style="display:inline-flex;align-items:center;gap:6px;font-weight:600;">' +
                   '<span style="width:10px;height:10px;border-radius:50%;background:' + cor + ';"></span>' +
                   (reneg ? 'Renegociação' : 'Baixa Título') + '</span>';
        }},
        { field: 'pessoa', headerName: 'Pessoa', flex: 1, minWidth: 220 },
        { field: 'codparc', headerName: 'Cód. Parc.', width: 100 },
        { field: 'cpfcnpj', headerName: 'CPF/CNPJ', width: 150 },
        { field: 'documento', headerName: 'Documento', width: 130 },
        { field: 'notafiscal', headerName: 'Nota Fiscal', width: 110 },
        { field: 'dtvenc', headerName: 'Dt. Venc.', width: 105, valueFormatter: formatDate },
        { field: 'diasatraso', headerName: 'Dias Atraso', width: 105, type: 'numericColumn' },
        { field: 'vlrparcela', headerName: 'Vlr. Parcela', width: 125, type: 'numericColumn', valueFormatter: function (p) { return formatMoney(p.value); } },
        { field: 'vlrjuros', headerName: 'Juros', width: 105, type: 'numericColumn', valueFormatter: function (p) { return formatMoney(p.value); } },
        { field: 'vlrmulta', headerName: 'Multa', width: 105, type: 'numericColumn', valueFormatter: function (p) { return formatMoney(p.value); } },
        { field: 'vlrdesc', headerName: 'Desconto', width: 105, type: 'numericColumn', valueFormatter: function (p) { return formatMoney(p.value); } },
        { field: 'vlrrecebido', headerName: 'Vlr. Recebido', width: 130, type: 'numericColumn', valueFormatter: function (p) { return formatMoney(p.value); },
          cellStyle: { fontWeight: '700' } },
        { field: 'vendedor', headerName: 'Vendedor', width: 180 },
        { field: 'modcobranca', headerName: 'Modalidade', width: 105 },
        { field: 'recibo', headerName: 'Recibo', width: 95 },
        { field: 'nossonumero', headerName: 'Nosso Nº', width: 95 },
        { field: 'codigoparcela', headerName: 'Cód. Parcela', width: 110 },
        { field: 'nupcld', headerName: 'Nro. Único', width: 100 },
        { field: 'historico', headerName: 'Histórico', width: 260, tooltipField: 'historico' },
        { field: 'observacoes', headerName: 'Observações', width: 260, tooltipField: 'observacoes' }
      ],
      defaultColDef: { sortable: true, filter: true, resizable: true },
      tooltipShowDelay: 300,
      onRowDoubleClicked: function (event) {
        var nupcld = event.data && event.data.nupcld;
        if (!nupcld) return;
        abrirTela('br.com.sankhya.menu.adicional.AD_FESTPCLD', { 'NUPCLD': Number(nupcld) });
      },
      rowData: []
    };

    function abrirTela(resourceID, criteria) {
      try {
        if (typeof openWorkspace === 'function') openWorkspace(resourceID, JSON.stringify(criteria));
        else if (window.parent && typeof window.parent.openWorkspace === 'function') window.parent.openWorkspace(resourceID, JSON.stringify(criteria));
        else if (typeof openApp === 'function') openApp(resourceID, criteria);
        else if (window.parent && typeof window.parent.openApp === 'function') window.parent.openApp(resourceID, criteria);
        else console.log('Sankhya API para abrir tela não encontrada.');
      } catch (e) {
        console.error('Erro ao abrir tela:', e);
      }
    }

    function exportarCsv() {
      if (gridApi) {
        gridApi.exportDataAsCsv({ fileName: 'pcld_' + filtro.sub['ANO'] + '.csv', columnSeparator: ';' });
      }
    }

    function updateDashboard() {
      renderChips();

      // Cards: período + tipo + pessoa + vendedor (sem departamento)
      var baseCards = rawData.filter(function (r) { return noPeriodo(r) && noTipo(r) && naPessoa(r) && noVendedor(r); });
      updateCards(baseCards);

      // Grid, Top pessoas e Top vendedores: todos os filtros
      var dados = baseCards.filter(noDepto);
      if (gridApi) gridApi.setGridOption('rowData', dados);
      updatePessoas(dados);
      updateVendedores(dados);

      // Evolutivo: o ano inteiro, respeitando os demais filtros
      updateEvolutivo(rawData.filter(function (r) {
        return r.ano === filtro.sub['ANO'] && noTipo(r) && noDepto(r) && naPessoa(r) && noVendedor(r);
      }));
    }

    function updateEvolutivo(lista) {
      var ano = filtro.sub['ANO'];
      document.getElementById('evol-ano').textContent = ano;
      var principal = Array(12).fill(0), encargos = Array(12).fill(0), qtd = Array(12).fill(0);

      lista.forEach(function (r) {
        if (r.mes < 1) return;
        principal[r.mes - 1] += r.vlrlanc;
        encargos[r.mes - 1] += r.vlrencargos;
        qtd[r.mes - 1] += 1;
      });

      // Destaca os meses do período selecionado
      function destaque(i) {
        if (filtro.periodo === 'MES') return i + 1 === filtro.sub['MES'];
        if (filtro.periodo === 'TRIMESTRE') return Math.ceil((i + 1) / 3) === filtro.sub['TRIMESTRE'];
        return true;
      }

      chartEvol.setOption({
        tooltip: {
          trigger: 'axis', axisPointer: { type: 'shadow' },
          formatter: function (ps) {
            var i = ps[0].dataIndex;
            return '<b>' + MESES[i] + '/' + ano + '</b><br/>' +
              'Principal: ' + formatMoney(principal[i]) + '<br/>' +
              'Juros + Multa: ' + formatMoney(encargos[i]) + '<br/>' +
              '<b>Recebido: ' + formatMoney(principal[i] + encargos[i]) + '</b><br/>' +
              'Parcelas: ' + qtd[i];
          }
        },
        grid: { top: 30, right: 40, bottom: 10, left: 10, containLabel: true },
        legend: { data: ['Principal', 'Juros + Multa', 'Parcelas'], top: 0, textStyle: { fontSize: 10 } },
        xAxis: { type: 'category', data: MESES, axisLine: { lineStyle: { color: '#cbd5e1' } }, axisLabel: { color: '#64748b', fontSize: 11 } },
        yAxis: [
          { type: 'value', splitLine: { lineStyle: { type: 'dashed', color: '#f1f5f9' } }, axisLabel: { formatter: formatShortMoney, color: '#94a3b8', fontSize: 10 } },
          { type: 'value', splitLine: { show: false }, axisLabel: { color: '#94a3b8', fontSize: 10 }, minInterval: 1 }
        ],
        series: [
          { name: 'Principal', type: 'bar', stack: 'v', itemStyle: { color: '#3b82f6' },
            data: principal.map(function (v, i) { return { value: v, itemStyle: { opacity: destaque(i) ? 1 : 0.35 } }; }) },
          { name: 'Juros + Multa', type: 'bar', stack: 'v', itemStyle: { color: '#f59e0b', borderRadius: [4, 4, 0, 0] },
            data: encargos.map(function (v, i) { return { value: v, itemStyle: { opacity: destaque(i) ? 1 : 0.35 } }; }),
            label: { show: true, position: 'top', fontSize: 9, color: '#475569',
              formatter: function (p) { var v = principal[p.dataIndex] + encargos[p.dataIndex]; return v ? formatShortMoney(v) : ''; } } },
          { name: 'Parcelas', type: 'line', yAxisIndex: 1, data: qtd, smooth: true, symbolSize: 6,
            lineStyle: { color: '#7c3aed', width: 2, opacity: 0.7 }, itemStyle: { color: '#7c3aed' } }
        ]
      }, true);
    }

    function updatePessoas(lista) {
      var agg = {};
      lista.forEach(function (r) {
        var k = r.pessoa || r.cpfcnpj;
        agg[k] = (agg[k] || 0) + r.vlrrecebido;
      });
      var top = Object.keys(agg).map(function (k) { return { nome: k, valor: agg[k] }; })
        .sort(function (a, b) { return b.valor - a.valor; }).slice(0, 10).reverse();

      chartPessoas.setOption({
        tooltip: { trigger: 'axis', axisPointer: { type: 'shadow' }, valueFormatter: formatMoney },
        grid: { top: 10, right: 60, bottom: 10, left: 10, containLabel: true },
        xAxis: { type: 'value', axisLabel: { formatter: formatShortMoney, color: '#94a3b8', fontSize: 10 }, splitLine: { lineStyle: { type: 'dashed', color: '#f1f5f9' } } },
        yAxis: { type: 'category', data: top.map(function (t) { return t.nome; }), triggerEvent: true,
          axisLabel: { fontSize: 10, color: '#475569', width: 220, overflow: 'truncate' } },
        series: [{ type: 'bar', data: top.map(function (t) { return t.valor; }), cursor: 'pointer', barMaxWidth: 22,
          itemStyle: { color: filtro.depto !== 'TODOS' ? corDepto[filtro.depto] : COR_TOTAL, borderRadius: [0, 4, 4, 0] },
          label: { show: true, position: 'right', fontSize: 9, color: '#475569', formatter: function (p) { return formatShortMoney(p.value); } } }]
      }, true);
    }

    function updateVendedores(lista) {
      var agg = {}, qtd = {};
      lista.forEach(function (r) {
        agg[r.vendedor] = (agg[r.vendedor] || 0) + r.vlrrecebido;
        qtd[r.vendedor] = (qtd[r.vendedor] || 0) + 1;
      });
      var top = Object.keys(agg).map(function (k) { return { nome: k, valor: agg[k], qtd: qtd[k] }; })
        .sort(function (a, b) { return b.valor - a.valor; }).slice(0, 10).reverse();

      chartVend.setOption({
        tooltip: {
          trigger: 'axis', axisPointer: { type: 'shadow' },
          formatter: function (ps) {
            var t = top[ps[0].dataIndex];
            return '<b>' + escHtml(t.nome) + '</b><br/>' + formatMoney(t.valor) + '<br/>Parcelas: ' + t.qtd;
          }
        },
        grid: { top: 10, right: 60, bottom: 10, left: 10, containLabel: true },
        xAxis: { type: 'value', axisLabel: { formatter: formatShortMoney, color: '#94a3b8', fontSize: 10 }, splitLine: { lineStyle: { type: 'dashed', color: '#f1f5f9' } } },
        yAxis: { type: 'category', data: top.map(function (t) { return t.nome; }), triggerEvent: true,
          axisLabel: { fontSize: 10, color: '#475569', width: 220, overflow: 'truncate' } },
        series: [{ type: 'bar', data: top.map(function (t) {
            return { value: t.valor, itemStyle: { color: t.nome === 'SEM VENDEDOR' ? '#94a3b8' : '#0ea5e9' } };
          }), cursor: 'pointer', barMaxWidth: 22,
          itemStyle: { borderRadius: [0, 4, 4, 0] },
          label: { show: true, position: 'right', fontSize: 9, color: '#475569', formatter: function (p) { return formatShortMoney(p.value); } } }]
      }, true);
    }

    // ========= Remoção de elementos nativos Sankhya (botão e barra) =========
    function cleanSankhyaUI() {
      try {
        [window.parent, window.parent && window.parent.parent].filter(Boolean).forEach(function (frame) {
          var doc = frame.document;
          if (!doc) return;
          ['button.chartConfigButton', '.VCompactBar', '.VCompactBar-opened', '.VCompactBar-closed'].forEach(function (s) {
            doc.querySelectorAll(s).forEach(function (el) { el.remove(); });
          });
        });
      } catch (e) {
        console.error('[cleanUI] Erro ao tentar limpar interface nativa:', e);
      }
    }

    function scheduleCleaning() {
      cleanSankhyaUI();
      [500, 2000, 5000, 10000].forEach(function (t) { setTimeout(cleanSankhyaUI, t); });
    }

    document.addEventListener('DOMContentLoaded', function () {
      scheduleCleaning();
      initFilters();
      gridApi = agGrid.createGrid(document.querySelector('#myGrid'), gridOptions);
      updateDashboard();
    });

    window.addEventListener('resize', function () {
      chartEvol.resize();
      chartPessoas.resize();
      chartVend.resize();
    });
  </script>

</body>
</html>

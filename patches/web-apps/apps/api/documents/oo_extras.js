/* ============================================================================
 * oo_extras.js —— 只在运行时改 UI 的「附加件」。
 * 目的：不碰 web-apps 打包产物（code.js / app.css / themes.json 等每次构建都会被覆盖），
 *       只由 tools/restore_deploy.ps1 把这个文件放进产物目录并挂进 index.html，
 *       所以重编译后跑一次 restore_deploy.ps1 就能恢复全部属性。
 *
 * 提供：
 *   1) 视图页「页面颜色」按钮：浅色 / 深色 / 护眼 三选一（取代原生「深色模式文档」按钮）
 *   2) 视图页「布局」按钮（默认两行 / WPS 单行 × 标签居左 / 居中）
 *   3) 对应 CSS（紧凑单行、标签居中、按钮图标）
 *   4) 轮询同目录 oo_mode.js，让「切换护眼模式.bat」等能热切换
 * 约定（localStorage）：
 *   oo_doc_mode   = 'light' | 'dark' | 'eyecare'（dark = OO 原生深色文档，只在深色界面主题下可用）
 *   oo_header_style = 'default' | 'compact'
 *   oo_tabs_align   = 'left' | 'center'
 *   oo_mode_token   = '<令牌>:<模式>'，最近一次已执行的 oo_mode.js（bat 每次写入新令牌）
 * ========================================================================== */
(function () {
  'use strict';
  if (window.__OO_EXTRAS__) return;
  window.__OO_EXTRAS__ = true;

  var GREEN = { r: 207, g: 232, b: 204 };
  var SKIN_GREEN = '#CEE8D1';
  /* 护眼时的页边框：浅绿，和暗角融在一起。主题的深色边框（#454545）会在暗角外缘压出一条黑线 */
  var OUTLINE_GREEN = '#B9D3BC';
  var LS_MODE = 'oo_doc_mode';
  var LS_STYLE = 'oo_header_style';
  var LS_ALIGN = 'oo_tabs_align';
  var LS_TOKEN = 'oo_mode_token';
  var LS_UI_THEME = 'oo_ui_theme';
  var MODE_FILE = '../../api/documents/oo_mode.js';
  /* PDF 编辑器是独立的 iframe（location 指向 pdfeditor/main/index.html），
     它的工具栏 DOM/尺寸与我们改过的文字编辑器不同，布局 CSS 单独一份。 */
  var IS_PDF = /\/pdfeditor\/main\/index\.html/.test(location.pathname);
  /* 官方新建 PDF 走 documenteditor 的 OFORM/PDF 表单模式：
     doctype=pdf&isForm=true&filetype=pdf。它复用文字编辑器外壳，但不是普通文档，
     所以只开放「布局」一项，不套自建的页面颜色/护眼，也不隐藏原生「深色文档」。 */
  var IS_DOC_PDF_FORM = !IS_PDF
    && /[?&]isForm=true(?:&|$)/i.test(location.search)
    && /[?&]filetype=pdf(?:&|$)/i.test(location.search);

  /* ---------- 1. CSS ---------- */
  var CSS = ''
    + 'body.oo-compact #toolbar{top:var(--oo-tb-top,0px) !important;height:104px !important;box-shadow:none !important;border:none !important;z-index:6 !important;}'
    + 'body.oo-compact #toolbar > .toolbar{box-shadow:none !important;}'
    + 'body.oo-compact #box-document-title{z-index:1 !important;}'
    + 'body.oo-compact #box-document-title .lr-separator{visibility:hidden;}'
    + 'body.oo-compact #toolbar .box-tabs{height:38px;display:flex;align-items:center;margin-left:242px;position:relative;z-index:3;}'
    + 'body.oo-compact #toolbar .box-tabs section.tabs{height:38px;display:flex;align-items:center;}'
    + 'body.oo-compact #toolbar .box-tabs .extra.right{margin-left:auto;}'
    + 'body.oo-compact #toolbar .box-controls{position:relative;z-index:1;}'
    /* 单行左对齐：标签条此前为了避开旧版第一行快捷工具条预留了 242px，现在标签单独占一行，左对齐应直接贴左 */
    + 'body.oo-compact:not(.oo-tabs-center) #toolbar .box-tabs{margin-left:0;}'
    + 'body.oo-tabs-center #toolbar .box-tabs{position:relative;display:block;}'
    + 'body.oo-tabs-center #toolbar .box-tabs section.tabs{position:absolute;left:50%;transform:translateX(calc(-50% - 105px));margin:0;flex:0 0 auto;}'
    + 'body.oo-tabs-center #toolbar .box-tabs .extra.right{position:absolute;right:0;top:0;float:none;margin-left:0;}'
    + 'body.oo-compact #viewport-vbox-layout .layout-item.middle{top:104px !important;height:calc(100% - 136px) !important;}'
    + 'body.oo-compact #file-menu-panel{top:38px !important;height:calc(100% - 38px) !important;}'
    + '#slot-btn-dark-document{display:none !important;}'
    + '.oo-ext-icon{background-position:center center !important;background-size:24px 24px !important;background-repeat:no-repeat !important;}'
    + '.oo-ext-icon-eye{background-image:url("data:image/svg+xml;charset=utf8,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%23888888\' stroke-width=\'1.5\' stroke-linecap=\'round\' stroke-linejoin=\'round\'%3E%3Cpath d=\'M1.9 12S5.4 6.3 12 6.3 22.1 12 22.1 12 18.6 17.7 12 17.7 1.9 12 1.9 12z\'/%3E%3Ccircle cx=\'12\' cy=\'12\' r=\'2.6\'/%3E%3C/svg%3E") !important;}'
    + '.oo-ext-btn-eye.on .oo-ext-icon-eye{background-image:url("data:image/svg+xml;charset=utf8,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%2357a773\' stroke-width=\'1.5\' stroke-linecap=\'round\' stroke-linejoin=\'round\'%3E%3Cpath d=\'M1.9 12S5.4 6.3 12 6.3 22.1 12 22.1 12 18.6 17.7 12 17.7 1.9 12 1.9 12z\'/%3E%3Ccircle cx=\'12\' cy=\'12\' r=\'2.6\'/%3E%3C/svg%3E") !important;}'
    + '.oo-ext-icon-layout{background-image:url("data:image/svg+xml;charset=utf8,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%23888888\' stroke-width=\'1.5\' stroke-linejoin=\'round\'%3E%3Crect x=\'3\' y=\'4\' width=\'18\' height=\'16\' rx=\'1.5\'/%3E%3Cpath d=\'M3 9h18M9 9v11\'/%3E%3C/svg%3E") !important;}';

  /* ---------- 1b. PDF 专用布局 CSS ----------
     与上面文字编辑器版本区别：PDF 的 #toolbar 默认 top=28、height=94；
     单行时只把标题行和标签行合并（toolbar 上移到 0），工具按钮行仍在第二行；
     中间编辑区（.layout-item.middle）的 top/height 要跟着变为 94 / 100%-126。
     小窗场景下 --oo-tb-top 可能是 46（Caption 占位），所以用变量参与计算。 */
  var PDF_CSS = ''
    + 'body.oo-pdf.oo-compact #toolbar{top:var(--oo-tb-top,0px) !important;height:94px !important;box-shadow:none !important;border:none !important;z-index:6 !important;}'
    + 'body.oo-pdf.oo-compact #box-document-title{z-index:1 !important;}'
    + 'body.oo-pdf.oo-compact #toolbar .box-tabs{height:28px;display:flex;align-items:center;margin-left:242px;position:relative;z-index:3;}'
    + 'body.oo-pdf.oo-compact #toolbar .box-tabs section.tabs{height:28px;display:flex;align-items:center;}'
    + 'body.oo-pdf.oo-compact #toolbar .box-tabs .extra.right{margin-left:auto;}'
    + 'body.oo-pdf.oo-compact:not(.oo-tabs-center) #toolbar .box-tabs{margin-left:0;}'
    + 'body.oo-pdf.oo-tabs-center #toolbar .box-tabs{position:relative;display:block;}'
    + 'body.oo-pdf.oo-tabs-center #toolbar .box-tabs section.tabs{position:absolute;left:50%;transform:translateX(calc(-50% - 105px));margin:0;flex:0 0 auto;}'
    + 'body.oo-pdf.oo-tabs-center #toolbar .box-tabs .extra.right{position:absolute;right:0;top:0;float:none;margin-left:0;}'
    + 'body.oo-pdf.oo-compact #viewport-vbox-layout .layout-item.middle{top:calc(94px + var(--oo-tb-top,0px)) !important;height:calc(100% - 126px - var(--oo-tb-top,0px)) !important;}'
    + 'body.oo-pdf.oo-compact #file-menu-panel{top:calc(28px + var(--oo-tb-top,0px)) !important;height:calc(100% - 28px - var(--oo-tb-top,0px)) !important;}'
    + '.oo-ext-icon{background-position:center center !important;background-size:24px 24px !important;background-repeat:no-repeat !important;}'
    + '.oo-ext-icon-layout{background-image:url("data:image/svg+xml;charset=utf8,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%23888888\' stroke-width=\'1.5\' stroke-linejoin=\'round\'%3E%3Crect x=\'3\' y=\'4\' width=\'18\' height=\'16\' rx=\'1.5\'/%3E%3Cpath d=\'M3 9h18M9 9v11\'/%3E%3C/svg%3E") !important;}';

  /* documenteditor 的 PDF 表单只用文字编辑器的布局 CSS，但保留原生「深色文档」按钮。 */
  var CSS_DOC_PDF = CSS.replace('#slot-btn-dark-document{display:none !important;}', '');

  function injectCss() {
    if (document.getElementById('oo-extras-css')) return;
    var st = document.createElement('style');
    st.id = 'oo-extras-css';
    st.textContent = IS_PDF ? PDF_CSS : (IS_DOC_PDF_FORM ? CSS_DOC_PDF : CSS);
    document.head.appendChild(st);
  }

  /* ---------- 2. 布局 ---------- */
  function layoutState() {
    return {
      style: localStorage.getItem(LS_STYLE) || 'compact',
      align: localStorage.getItem(LS_ALIGN) || 'center'
    };
  }
  // 单行布局下 #toolbar 的 top：
//  - 主窗：CEF 已经让出原生标签条，页面 top 应为 0
//  - 拖出/单文档小窗：原生 Caption 带浮在页面之上(约 46px)，页面自己会把 top 设成 46，
//    这时若强行压成 0，标签行就被 Caption 盖住（用户看到"按钮和标签栏都没了"）。
// 所以只在页面自己没要求上边距时才用 0。
function ooSyncToolbarTop() {
  var tb = document.getElementById('toolbar');
  if (!tb) return;
  var inline = parseInt((tb.style.top || '0').replace('px', ''), 10) || 0;
  var val = (inline >= 40) ? inline : 0;
  document.documentElement.style.setProperty('--oo-tb-top', val + 'px');
}
  function applyLayout(st) {
  setTimeout(ooSyncToolbarTop, 0);
    var b = document.body;
    if (IS_PDF) b.classList.add('oo-pdf');
    b.classList.toggle('oo-compact', st.style === 'compact');
    b.classList.toggle('oo-tabs-center', st.align === 'center');
    alignFilePanel();
  }

  /* 文件（backstage）面板：OO 把 top 写死成 56px，两行/单行时会和工具条错位。
     改成跟 #toolbar 的实际上边缘自动对齐，布局怎么变都不用再调像素。 */
  function alignFilePanel() {
    var tb = document.querySelector('#toolbar');
    var p = document.querySelector('#file-menu-panel');
    if (!tb || !p) return;
    var tr = tb.getBoundingClientRect();
    var pr = p.getBoundingClientRect();
    if (!tr.height || p.offsetWidth === 0) return;   /* 面板没展开时不动它 */
    var target = Math.round(tr.top);
    var delta = target - Math.round(pr.top);
    if (delta !== 0 && Math.abs(delta) < 400) {
      var cur = parseFloat(p.style.top) || 0;
      /* 原生样式表对 top 用了 !important，必须用内联 !important 才能盖住 */
      p.style.setProperty('top', (cur + delta) + 'px', 'important');
    }
    var wantH = Math.max(0, (document.documentElement.clientHeight || 0) - Math.max(0, target));
    var curH = parseFloat(p.style.height) || 0;
    if (Math.abs(curH - wantH) > 1) p.style.setProperty('height', wantH + 'px', 'important');
  }

  /* ---------- 3. 文档模式（浅色 / 护眼） ---------- */
  function isGreen(ld) {
    try {
      /* CDocument 没有 GetBackgroundColor，颜色在 ld.Background.Color */
      var bg = ld.Background && ld.Background.Color;
      return !!(bg && bg.r === GREEN.r && bg.g === GREEN.g && bg.b === GREEN.b);
    } catch (e) { return false; }
  }

  /* 原生打印（asc_nativePrint）会把当前护眼绿一起画进页面。只在打印调用期间
     临时切回浅色，结束后恢复护眼；不改 localStorage、不改文档内容。 */
  function installNativePrintGuard(api) {
    if (!api || api.__ooNativePrintGuard || typeof api.asc_nativePrint !== 'function') return;
    api.__ooNativePrintGuard = true;
    var origNativePrint = api.asc_nativePrint;
    api.asc_nativePrint = function () {
      var wasEyecare = !!window.ooEyecare;
      if (wasEyecare) applyDocMode('light');
      try { return origNativePrint.apply(this, arguments); }
      finally { if (wasEyecare) applyDocMode('eyecare'); }
    };
  }

  function editorApi() {
    var api = window.Asc && window.Asc.editor;
    if (api) {
      installNativePrintGuard(api);
      if (window.editor && window.editor !== api) installNativePrintGuard(window.editor);
    }
    if (!api) return null;
    var ld = api.private_GetLogicDocument && api.private_GetLogicDocument();
    if (!ld || !ld.setBackgroundColor) return null;
    return { api: api, ld: ld, wc: api.WordControl, word: window.AscCommonWord };
  }

  /* 主题自带的画布色记在皮肤对象上，关护眼时还原（不写死颜色） */
  function skinObj() { return window.AscCommon && window.AscCommon.GlobalSkin; }
  /* 主题的画布色以 CSS 变量 --canvas-background 为准（主题晚于本脚本套用，早期抓到的值不可靠） */
  function themeCanvas() {
    try {
      var v = getComputedStyle(document.body).getPropertyValue('--canvas-background').trim();
      if (v) return v;
    } catch (e) {}
    var skin = skinObj();
    return (skin && skin.__ooOrigBg) || null;
  }
  function restoreSkin() {
    var skin = skinObj();
    var bg = themeCanvas();
    if (skin && bg) skin.BackgroundColor = bg;
    var ol = '';
    try { ol = getComputedStyle(document.body).getPropertyValue('--canvas-page-border').trim(); } catch (e) {}
    if (skin && ol) skin.PageOutline = ol;
  }
  function greenSkin() {
    var skin = skinObj();
    if (!skin) return;
    if (!skin.__ooOrigBg && skin.BackgroundColor !== SKIN_GREEN) skin.__ooOrigBg = skin.BackgroundColor;
    skin.BackgroundColor = SKIN_GREEN;
    skin.PageOutline = OUTLINE_GREEN;
  }

  function repaint(ctx) {
    var wc = ctx.wc;
    if (!wc) return;
    if (wc.m_oDrawingDocument && wc.m_oDrawingDocument.ClearCachePages) wc.m_oDrawingDocument.ClearCachePages();
    if (wc.m_oEditor && wc.m_oEditor.HtmlElement) {
      wc.m_oEditor.HtmlElement.fullRepaint = true;
      wc.m_oEditor.HtmlElement.style.backgroundColor = skinObj() ? skinObj().BackgroundColor : '';
    }
    var main = document.getElementById('id_main');
    if (main && skinObj()) main.style.backgroundColor = skinObj().BackgroundColor;
    if (wc.m_oBoundsController && wc.m_oBoundsController.ClearNoAttack) wc.m_oBoundsController.ClearNoAttack();
    if (wc.OnRePaintAttack) wc.OnRePaintAttack();
  }

  function uiIsDark() {
    var T = window.Common && window.Common.UI && window.Common.UI.Themes;
    return !!(T && T.isDarkTheme && T.isDarkTheme());
  }
  /* 原生深色文档开关；浅色界面主题下 OO 本身不支持深色文档 */
  var syncingContent = false;
  function setContentDark(dark) {
    var T = window.Common && window.Common.UI && window.Common.UI.Themes;
    if (!T || !T.setContentTheme) return;
    var cur = T.isContentThemeDark ? !!T.isContentThemeDark() : false;
    if (cur !== dark) { syncingContent = true; try { T.setContentTheme(dark ? 'dark' : 'light'); } finally { syncingContent = false; } }
  }

  function applyDocMode(mode) {
    if (IS_DOC_PDF_FORM) return; /* 新建 PDF 只用官方原生颜色，不套自建配色/护眼 */
    var ctx = editorApi();
    if (!ctx || !ctx.word) return;
    if (mode === 'dark' && !uiIsDark()) mode = 'light';
    /* 三种模式互斥：深色文档时不能再铺绿（否则纸和画布都成绿色） */
    setContentDark(mode === 'dark');
    var on = (mode === 'eyecare');
    try {
      /* 只动「我们的绿」：关闭时文档本来的页面色保持不变；改色不进撤销栈 */
      var green = isGreen(ctx.ld);
      if (on !== green && (on || green)) {
        var h = window.AscCommon && window.AscCommon.History;
        var hOn = h && h.Is_On && h.Is_On();
        if (hOn) h.TurnOff();
        try {
          if (on) ctx.ld.setBackgroundColor(new ctx.word.CDocumentColor(GREEN.r, GREEN.g, GREEN.b, false), null);
          else ctx.ld.setBackgroundColor(null, null);
        } finally { if (hOn) h.TurnOn(); }
      }
      window.ooEyecare = on ? 1 : 0;
      if (on) greenSkin(); else restoreSkin();
      repaint(ctx);
    } catch (e3) {}
  }

  /* 供 bat/调试调用：window.ooSetDocMode('light'|'dark'|'eyecare') */
  window.ooSetDocMode = function (m) { setDocMode(m); };
  function setDocMode(mode) {
    localStorage.setItem(LS_MODE, mode);
    applyDocMode(mode);
    syncEyeBtn();
  }

  /* 外部开关：bat 写 oo_mode.js（window.OO_EYECARE + window.OO_EYECARE_TOKEN），这里轮询。
     只执行没见过的令牌，所以旧文件不会盖掉菜单里后来的选择。 */
  /* 多个编辑器窗口共享 localStorage：第一个看到新令牌的窗口把结果写成「令牌:模式」，
     其余窗口直接照抄，toggle 才不会被每个窗口各翻一次。 */
  var pollTick = 0, seenToken = null;
  function pollModeFile() {
    var sc = document.createElement('script');
    sc.src = MODE_FILE + '?t=' + (++pollTick);
    sc.onload = function () {
      try { document.head.removeChild(sc); } catch (e) {}
      if (typeof window.OO_EYECARE === 'undefined') return;
      var token = String(window.OO_EYECARE_TOKEN || ('v' + window.OO_EYECARE));
      if (token === seenToken) return;
      if (!editorApi()) return; /* 文档还没就绪，下次再试 */
      var firstLook = (seenToken === null);
      seenToken = token;
      var rec = localStorage.getItem(LS_TOKEN) || '';
      var mode;
      if (rec.indexOf(token + ':') === 0) {
        /* 刚打开窗口时看到的是早已执行过的旧令牌：不覆盖菜单里后来的选择 */
        if (firstLook) return;
        mode = rec.slice(token.length + 1);
      } else {
        var want = window.OO_EYECARE;
        if (want === 'toggle') want = (localStorage.getItem(LS_MODE) === 'eyecare') ? 0 : 1;
        mode = want ? 'eyecare' : 'light';
        localStorage.setItem(LS_TOKEN, token + ':' + mode);
      }
      if (localStorage.getItem(LS_MODE) !== mode || (mode === 'eyecare') !== !!window.ooEyecare) setDocMode(mode);
    };
    sc.onerror = function () { try { document.head.removeChild(sc); } catch (e) {} };
    document.head.appendChild(sc);
  }

  /* ---------- 4. 按钮 ---------- */
  function slotFor(panel) {
    var jq = window.jQuery || window.$;
    /* 和原生槽一样：<span class="btn-slot text x-huge">，宽度由内容决定 */
    var d = document.createElement('span');
    d.className = 'btn-slot text x-huge';
    panel.appendChild(d);
    /* Common.UI.Button.render() 只接受 jQuery 对象 */
    return jq ? jq(d) : d;
  }

  function buildButtons() {
    var UI = window.Common && window.Common.UI;
    if (!UI || !UI.Button || !UI.Menu) return false;
    /* 「视图」面板靠主题按钮（cls 含 btn-theme）定位，避免抓到别的 tab 的隐藏面板 */
    var themeEl = document.querySelector('#toolbar .btn-theme');
    var panel = themeEl && themeEl.closest('.panel');
    if (!panel) return false;
    if (panel.querySelector('.oo-ext-btn-layout')) return true;

    /* 直接追加进「界面主题」所在的 group 里：同一格、同一行、紧挨主题按钮 */
    /* 原生排列是「容器 > .btn-slot(inline-block)」：追加到主题按钮所在的同一个容器里 */
    var themeSlot = themeEl.closest('.btn-slot') || themeEl;
    var themeGroup = themeSlot.parentElement || panel;
    var slot2 = slotFor(themeGroup);

    /* 页面颜色：浅色 / 深色 / 护眼（合并原生「深色模式文档」按钮） */
    if (!IS_PDF && !IS_DOC_PDF_FORM) {
    var slot1 = slotFor(themeGroup);
    var eyeMenu = new UI.Menu({
      items: [
        { caption: '浅色', value: 'light', checkable: true, toggleGroup: 'oo-doc-mode' },
        { caption: '深色', value: 'dark', checkable: true, toggleGroup: 'oo-doc-mode' },
        { caption: '护眼', value: 'eyecare', checkable: true, toggleGroup: 'oo-doc-mode' }
      ]
    });
    eyeMenu.on('show:before', function () { syncEyeBtn(); });
    eyeMenu.on('item:click', function (menu, item) { setDocMode(item.value); });
    var eyeBtn = new UI.Button({
      cls: 'btn-toolbar x-huge icon-top oo-ext-btn oo-ext-btn-eye',
      iconCls: 'toolbar__icon oo-ext-icon oo-ext-icon-eye',
      caption: '页面颜色',
      menu: eyeMenu
    });
    eyeBtn.render(slot1);
    eyeMenuRef = eyeMenu;
    }

    /* 布局 */
    var layMenu = new UI.Menu({
      items: [
        { caption: '默认布局（两行）', value: 'layout-default', checkable: true, toggleGroup: 'oo-lay-style' },
        { caption: 'WPS 单行', value: 'layout-compact', checkable: true, toggleGroup: 'oo-lay-style' },
        { caption: '--' },
        { caption: '标签居左', value: 'align-left', checkable: true, toggleGroup: 'oo-lay-align' },
        { caption: '标签居中', value: 'align-center', checkable: true, toggleGroup: 'oo-lay-align' }
      ]
    });
    layMenu.on('item:click', function (menu, item) {
      var st = layoutState();
      if (item.value === 'layout-default') st.style = 'default';
      else if (item.value === 'layout-compact') st.style = 'compact';
      else if (item.value === 'align-left') st.align = 'left';
      else if (item.value === 'align-center') st.align = 'center';
      localStorage.setItem(LS_STYLE, st.style);
      localStorage.setItem(LS_ALIGN, st.align);
      applyLayout(st);
      syncLayBtn(st);
    });
    var layBtn = new UI.Button({
      cls: 'btn-toolbar x-huge icon-top oo-ext-btn oo-ext-btn-layout',
      iconCls: 'toolbar__icon oo-ext-icon oo-ext-icon-layout',
      caption: '布局',
      menu: layMenu
    });
    layBtn.render(slot2);
    layMenuRef = layMenu;

    if (!IS_PDF && !IS_DOC_PDF_FORM) syncEyeBtn();
    syncLayBtn(layoutState());
    return true;
  }

  var eyeMenuRef = null, layMenuRef = null;
  function checkItems(menu, values) {
    if (!menu || !menu.items) return;
    menu.items.forEach(function (it) {
      if (it.options && it.options.checkable && it.setChecked) it.setChecked(values.indexOf(it.value) >= 0, true);
    });
  }
  function syncEyeBtn() {
    var mode = localStorage.getItem(LS_MODE) || 'light';
    if (mode === 'dark' && !uiIsDark()) mode = 'light';
    checkItems(eyeMenuRef, [mode]);
    /* 浅色界面主题下 OO 不支持深色文档：灰掉该项 */
    if (eyeMenuRef && eyeMenuRef.items) eyeMenuRef.items.forEach(function (it) {
      if (it.value === 'dark' && it.setDisabled) it.setDisabled(!uiIsDark());
    });
    var el = document.querySelector('.oo-ext-btn-eye');
    if (el) el.classList.toggle('on', mode === 'eyecare');
  }
  function syncLayBtn(st) {
    var el = document.querySelector('.oo-ext-btn-layout');
    if (!el) return;
    st = st || layoutState();
    checkItems(layMenuRef, ['layout-' + st.style, 'align-' + st.align]);
    el.setAttribute('data-oo-style', st.style);
    el.setAttribute('data-oo-align', st.align);
  }

  /* ---------- 4b. 新文档继承上一次的界面主题 ----------
   * 默认新文档会用启动默认主题（theme-wps-dark）。用户选了别的主题后，
   * 把它记到 localStorage['oo_ui_theme']（各视图共享）；新视图起来后套用。
   * 注意：新视图初始化时默认主题也会触发 uitheme:changed，所以等主题套用完、
   * 稳定 700ms 后才开始记录后续切换，避免把继承值冲掉。 */
  function initThemeInherit() {
    var attempts = 0;
    var timer = setInterval(function () {
      attempts++;
      var T = window.Common && window.Common.UI && window.Common.UI.Themes;
      var map = T && T.map ? T.map() : null;
      if (!T || !map || !Object.keys(map).length) {
        if (attempts > 160) clearInterval(timer);
        return;
      }
      clearInterval(timer);

      var stored = null;
      try { stored = localStorage.getItem(LS_UI_THEME); } catch (e) {}
      var hasStored = !!(stored && map[stored]);
      var armed = false;

      function saveTheme() {
        try {
          // 只有当前聚焦的视图才能写入：新窗口/新文档启动时会把默认主题广播给所有视图，
          // 若后台旧视图也写，会把用户真正选择的主题冲掉（多窗口时表现为"有时继承对有时不对"）。
          if (document.hasFocus && !document.hasFocus()) return;
          var cur = T.currentThemeId();
          if (cur) localStorage.setItem(LS_UI_THEME, cur);
        } catch (e) {}
      }

      var nc = window.Common && window.Common.NotificationCenter;
      if (nc) {
        nc.on('uitheme:changed', function () {
          if (armed) setTimeout(saveTheme, 0);
        });
      }
      /* 不再监听 focus：窗口获得焦点时会拿到默认主题，写回会污染继承值 */

      if (hasStored && T.currentThemeId() !== stored) {
        try { T.setTheme(stored, 'oo-inherit'); } catch (e) {}
      }
      setTimeout(function () {
        /* 启动默认主题可能晚一拍才应用：再补一次 */
        if (hasStored && T.currentThemeId() !== stored) {
          try { T.setTheme(stored, 'oo-inherit'); } catch (e) {}
        }
        if (!hasStored) saveTheme();
        armed = true;
      }, 700);
    }, 150);
  }

  /* ---------- 4c. 修复主题到达时序 ----------
   * 原生在 doc:onready 时补发 uitheme:changed，但 Themes.js 的 themes_map 要到
   * document:ready 后才异步加载；setTheme 对 map 里不存在的 id 静默丢弃。
   * 这里包一层：map 里暂时没有的 id 先记下来，等 uitheme:countchanged 后重放。
   * 只作用当前视图，不写共享 localStorage，不破坏每主窗独立主题。 */
  function installThemeQueuePatch() {
    var tries = 0;
    var timer = setInterval(function () {
      tries++;
      var C = window.Common;
      var T = C && C.UI && C.UI.Themes;
      if (!T || !T.setTheme) {
        if (tries > 600) clearInterval(timer);
        return;
      }
      clearInterval(timer);
      if (T.__ooThemeQueuePatched) return;
      T.__ooThemeQueuePatched = true;

      var origSetTheme = T.setTheme;
      var pending = null;

      function themeIdOf(obj) {
        if (!obj) return null;
        if (typeof obj === 'string') {
          var s = obj;
          if (s.charAt(0) === '{' && s.charAt(s.length - 1) === '}') {
            try { s = JSON.parse(s); } catch (e) { return null; }
          }
          return typeof s === 'string' ? s : (s && s.id ? s.id : null);
        }
        return obj.id || null;
      }
      function hasTheme(id) {
        if (!id) return false;
        var map = T.map ? T.map() : null;
        return !!(map && map[id]);
      }

      T.setTheme = function (obj, caller) {
        var id = themeIdOf(obj);
        var ret = origSetTheme.apply(this, arguments);
        if (id && !hasTheme(id)) {
          pending = obj;
        } else if (pending && id && themeIdOf(pending) === id) {
          pending = null;
        }
        return ret;
      };

      var nc = C.NotificationCenter;
      if (nc) {
        nc.on('uitheme:countchanged', function () {
          if (!pending) return;
          var id = themeIdOf(pending);
          if (id && hasTheme(id)) {
            var p = pending;
            pending = null;
            try { origSetTheme.call(T, p, 'oo-pending'); } catch (e) {}
          }
        });
      }
    }, 20);
  }

  /* ---------- 5. 启动 ---------- */
  function boot() {
    injectCss();
    applyLayout(layoutState());
    installThemeQueuePatch();
    /* 每主窗主题：改由原生按窗口下发（onDocumentReady/applyThemeToWindow），不再用共享 localStorage 覆盖 */
    /* backstage 面板的对齐：每次展开/切换布局/改窗口大小时都跟一下 */
    setInterval(alignFilePanel, 400);
setInterval(ooSyncToolbarTop, 800);
    var tries = 0;
    var t = setInterval(function () {
      tries++;
      var ok = buildButtons();
      if (ok || tries > 120) clearInterval(t);
    }, 250);

    if (!IS_DOC_PDF_FORM) {
      /* 文档就绪后再套模式；Asc 加载较慢，轮询几次 */
      var tries2 = 0;
      var t2 = setInterval(function () {
        tries2++;
        var ctx = editorApi();
        if (ctx) {
          clearInterval(t2);
          applyDocMode(localStorage.getItem(LS_MODE) || 'light');
        } else if (tries2 > 160) clearInterval(t2);
      }, 250);

      /* 换界面主题会换掉 GlobalSkin 对象并重设画布色：护眼时重新套一次 */
      var t3 = setInterval(function () {
        var nc = window.Common && window.Common.NotificationCenter;
        if (!nc) return;
        clearInterval(t3);
        nc.on('uitheme:changed', function () {
          setTimeout(function () { applyDocMode(localStorage.getItem(LS_MODE) || 'light'); syncEyeBtn(); }, 50);
        });
        /* 从「文件 > 设置」等原生入口切深色文档时，同步到三选一 */
        nc.on('contenttheme:dark', function (dark) {
          if (syncingContent) return;
          var cur = localStorage.getItem(LS_MODE) || 'light';
          var next = dark ? 'dark' : (cur === 'dark' ? 'light' : cur);
          if (next !== cur) setTimeout(function () { setDocMode(next); }, 0);
        });
      }, 250);

      setInterval(pollModeFile, 1200);
    }
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();

/* =========================================================================
 * 「其余功能」编辑器内嵌面板（2026-12-19）
 * 本地插件 (code.js) 点击 → window.parent.ooExtraTools.open(action)
 * 服务：运行时 extra-tools/extra_tools_server.py（127.0.0.1:47893，pythonw 无窗口）
 * ========================================================================= */
(function () {
  'use strict';
  if (window.ooExtraTools) return;
  // Only the top window owns the modal panel. Editor iframes must not create
  // a second copy: the plugin posts a message to window.top instead.
  if (window.self !== window.top) return;
  var pagePath = String(location.pathname || '');
  if (/\/pdfeditor\/main\/index\.html/i.test(pagePath)) return;
  var query = {};
  try {
    new URLSearchParams(location.search).forEach(function (v, k) { query[k.toLowerCase()] = v; });
  } catch (e) {}
  if (/\/documenteditor\/main\/index\.html/i.test(pagePath) &&
      String(query.isform || '').toLowerCase() === 'true' &&
      String(query.filetype || query.doctype || '').toLowerCase() === 'pdf') return;
  var IS_EN = /^en/i.test(String(query.lang || (document.documentElement && document.documentElement.lang) || (navigator && navigator.language) || 'zh'));
  function t(zh, en) { return IS_EN ? en : zh; }

  var DEFAULT_KIND = 'word';
  var API = 'http://127.0.0.1:47893';
  var OVERLAY_ID = 'oo-extra-tools-overlay';
  // Auth is a random per-deployment token. restore_deploy writes it to the
  // runtime-only sibling file oo_extra_token.js; it is never committed here.
  var TOKEN = String(window.__OO_EXTRA_TOKEN__ || '');
  var tokenLoading = false;
  var tokenFailed = false;
  function loadToken() {
    if (TOKEN || tokenLoading) return;
    var src = String((document.currentScript && document.currentScript.src) || '');
    if (!src) { tokenFailed = true; return; }
    tokenLoading = true;
    var el = document.createElement('script');
    el.src = src.replace(/oo_extra_ui\.js(?:\?.*)?$/i, 'oo_extra_token.js');
    el.onload = function () {
      tokenLoading = false;
      TOKEN = String(window.__OO_EXTRA_TOKEN__ || '');
      if (!TOKEN) tokenFailed = true;
    };
    el.onerror = function () { tokenLoading = false; tokenFailed = true; };
    (document.head || document.documentElement).appendChild(el);
  }
  loadToken();
  function authHeaders(extra) {
    var h = {};
    if (TOKEN) h['X-OO-Tools'] = TOKEN;
    if (extra) for (var k in extra) if (Object.prototype.hasOwnProperty.call(extra, k)) h[k] = extra[k];
    return h;
  }

  var ICONS = {
    image: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8.5" cy="9" r="1.4"/><path d="M4.5 17l5-5 4 4 2-2 4 4"/>',
    export: '<path d="M6 2.5h8l4 4V21H6z"/><path d="M14 2.5v4h4"/><path d="M12 11v7m0 0l-3-3m3 3l3-3"/>',
    convert: '<path d="M4 8h14m0 0l-3.5-3.5M18 8l-3.5 3.5"/><path d="M20 16H6m0 0l3.5 3.5M6 16l3.5-3.5"/>',
    ocr: '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 8h4m-2-1v7m-2 1h4"/><path d="M14 9h3m-1.5-1v6"/>',
    screenshot: '<path d="M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4"/><rect x="8" y="8" width="8" height="8" rx="1"/>',
    scan: '<path d="M4 8V4h5M15 4h5v4M20 16v4h-5M9 20H4v-4"/><path d="M7 9h10M7 12h10M7 15h6"/>',
    toolbox: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
    images: '<rect x="4" y="6" width="16" height="14" rx="2"/><path d="M8 6V4h12v14h-2"/><circle cx="8.5" cy="10.5" r="1.2"/><path d="M5 18l4.5-4.5 3.5 3.5 2-2 4 4"/>',
    merge: '<rect x="3" y="4" width="10" height="13" rx="1.5"/><path d="M14 16h7m0 0l-3-3m3 3l-3 3"/><path d="M7 8h2M7 11h2"/>',
    split: '<rect x="3" y="4" width="9" height="13" rx="1.5"/><path d="M14 7h7m0 0l-2.5-2.5M21 7l-2.5 2.5M14 17h7m0 0l-2.5-2.5M21 17l-2.5 2.5"/>'
  };
  function svg(name, size) {
    return '<svg width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' + (ICONS[name] || ICONS.toolbox) + '</svg>';
  }
  function esc(s) {
    return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }
  function basename(p) {
    return String(p || '').split(/[\\/]/).filter(Boolean).pop() || String(p || '');
  }

  var ACTIONS = {
    'output-images': {
      title: t('输出为图片', 'Export as images'), icon: 'image', color: '#0f9b8e',
      desc: t('把文档 / 表格 / 演示逐页输出为 PNG 图片，可同时生成一张纵向长图。', 'Export document / spreadsheet / presentation pages as PNG images. Optionally also create one tall image.'),
      files: { label: t('源文件', 'Source files'), kind: 'files', ext: 'office', multi: true },
      out: { label: t('输出文件夹', 'Output folder'), kind: 'dir' },
      options: [
        { key: 'long', type: 'checkbox', label: t('同时生成一张纵向长图', 'Also create a tall vertical image') },
        { key: 'width', type: 'select', label: t('图片清晰度', 'Image quality'), items: [['1240', t('标准 1240 px', 'Standard 1240 px')], ['1800', t('高清 1800 px', 'HD 1800 px')]], def: '1240' }
      ],
      run: t('开始输出', 'Export images')
    },
    'export': {
      title: t('输出为 PDF', 'Export as PDF'), icon: 'export', color: '#d26a3f',
      desc: t('使用本机 WPS 把当前格式的文档转换为 PDF；保存到指定文件夹，排版由 WPS 处理。', 'Convert the current format to PDF using the local WPS installation. Layout is handled by WPS and saved to the chosen folder.'),
      files: { label: t('源文件', 'Source files'), kind: 'files', ext: 'office', multi: true },
      out: { label: t('输出文件夹', 'Output folder'), kind: 'dir' }, run: t('输出 PDF', 'Export PDF')
    },
    'convert-text': {
      title: t('输出转换', 'Convert'), icon: 'convert', color: '#8b6cd9',
      desc: t('把 Word / 表格 / 演示 / PDF 提取为 UTF-8 纯文本 (.txt)，保存在输出文件夹。', 'Extract Word / spreadsheet / presentation / PDF content to UTF-8 plain text (.txt) in the output folder.'),
      files: { label: t('源文件', 'Source files'), kind: 'files', ext: 'office', multi: true },
      out: { label: t('输出文件夹', 'Output folder'), kind: 'dir' }, run: t('开始转换', 'Convert to text')
    },
    'ocr-images': {
      title: t('图片转文字', 'Image to text'), icon: 'ocr', color: '#d99a17',
      desc: t('用 Windows 内置 OCR 识别图片里的文字（简体中文 + 英文）。识别结果可一键复制。', 'Recognize text in images (Simplified Chinese + English) with the built-in Windows OCR. The result can be copied with one click.'),
      files: { label: t('图片文件', 'Image files'), kind: 'files', ext: 'images', multi: true }, run: t('开始识别', 'Recognize text'), text: true
    },
    'screenshot-ocr': {
      title: t('截图取字', 'Capture text'), icon: 'screenshot', color: '#37a5d8',
      desc: t('点开始后屏幕会出现一个半透明选框，拖动鼠标框选文字区域，松开即可识别并复制结果。', 'Click Start, then drag a rectangle around the text on the screen. Release to recognize and copy the result.'),
      run: t('开始截图识别', 'Capture & recognize'), text: true
    },
    'scan-pdf': {
      title: t('生成扫描件', 'Scanned PDF'), icon: 'scan', color: '#6a8f5c',
      desc: t('把选中的图片转换为灰度、增对比、轻微噪点的扫描风格多页 PDF。', 'Convert the selected images into a multi-page, grayscale, high-contrast, lightly noisy scanned-style PDF.'),
      files: { label: t('图片（按顺序）', 'Images (in order)'), kind: 'files', ext: 'images', multi: true },
      out: { label: t('保存为', 'Save as'), kind: 'save', ext: '.pdf', extKey: 'pdf' }, run: t('生成扫描件', 'Create scanned PDF')
    },
    'images': {
      title: t('图片转 PDF', 'Images to PDF'), icon: 'images', color: '#1b8a92',
      desc: t('多张图片按选择顺序合成一个 PDF（每张图片一页）。', 'Combine multiple images into one PDF in the selected order (one image per page).'),
      files: { label: t('图片（按顺序）', 'Images (in order)'), kind: 'files', ext: 'images', multi: true },
      out: { label: t('保存为', 'Save as'), kind: 'save', ext: '.pdf', extKey: 'pdf' }, run: t('合成 PDF', 'Create PDF')
    },
    'merge': {
      title: t('PDF 合并', 'Merge PDFs'), icon: 'merge', color: '#b56b9a',
      desc: t('选择至少两个 PDF，按列表顺序合并为一个 PDF。', 'Select at least two PDFs and merge them into one PDF in list order.'),
      files: { label: t('PDF 文件（按顺序）', 'PDF files (in order)'), kind: 'files', ext: 'pdf', multi: true },
      out: { label: t('保存为', 'Save as'), kind: 'save', ext: '.pdf', extKey: 'pdf' }, run: t('合并 PDF', 'Merge PDFs')
    },
    'split': {
      title: t('PDF 拆分', 'Split PDF'), icon: 'split', color: '#6f6ac9',
      desc: t('把 PDF 的每一页拆成单独的 PDF 文件，保存在指定文件夹。', 'Split every page of a PDF into a separate PDF file in the chosen folder.'),
      files: { label: t('PDF 文件', 'PDF file'), kind: 'files', ext: 'pdf', multi: false },
      out: { label: t('输出文件夹', 'Output folder'), kind: 'dir' }, run: t('拆分 PDF', 'Split PDF')
    }
  };
  var ORDER = {
    word: ['output-images', 'export', 'convert-text', 'ocr-images', 'screenshot-ocr', 'scan-pdf', 'images', 'merge', 'split'],
    cell: ['output-images', 'ocr-images', 'export', 'screenshot-ocr', 'convert-text', 'scan-pdf', 'images', 'merge', 'split'],
    slide: ['output-images', 'ocr-images', 'export', 'screenshot-ocr', 'convert-text', 'scan-pdf', 'images', 'merge', 'split']
  };
  var KIND_LABEL = IS_EN ? { word: 'Document', cell: 'Spreadsheet', slide: 'Presentation' } : { word: '文档', cell: '表格', slide: '演示' };

  function initial(action, kind, title) {
    var d = ACTIONS[action] || null;
    var opts = {};
    if (d && d.options) d.options.forEach(function (o) { opts[o.key] = o.type === 'checkbox' ? false : o.def; });
    return { action: action || '', kind: (/^(word|cell|slide)$/.test(kind || '') ? kind : DEFAULT_KIND), title: title || '', files: [], out: '', currentPath: '', autoSource: false, currentAsked: false, options: opts, result: null, error: '', busy: false, ready: false, toast: '', pollTimer: 0 };
  }
  var state = null;
  var overlay = null;
  var keyHandler = null;

  function api(path, body) {
    if (!TOKEN) return Promise.reject(new Error(t('工具箱鉴权令牌未加载，请重新运行部署脚本并重启编辑器。', 'Extras authentication is not loaded. Please rerun the deploy script and restart the editor.')));
    var opts = { method: 'POST', headers: authHeaders({ 'Content-Type': 'application/json' }), body: JSON.stringify(body || {}) };
    return fetch(API + path, opts).then(function (res) {
      return res.json().then(function (j) {
        if (!res.ok || j.ok === false) throw new Error(localizeMessage((j && (j.error || j.message)) || (t('请求失败 (', 'Request failed (') + res.status + ')')));
        return j;
      });
    });
  }
  function startServer() {
    try {
      var bridge = window.AscDesktopEditor;
      if (bridge && typeof bridge.execCommand === 'function') bridge.execCommand('oo:extra-tools-open', '');
    } catch (e) {}
    var tries = 0;
    clearInterval(state.pollTimer);
    var mine = state;
    state.pollTimer = setInterval(function () {
      if (state !== mine) { clearInterval(mine.pollTimer); return; }
      tries++;
      if (!TOKEN) {
        if (tokenFailed) {
          clearInterval(state.pollTimer); state.pollTimer = 0; state.ready = true;
          state.error = t('未找到工具箱鉴权令牌，请重新运行部署脚本并重启编辑器。', 'Extras authentication was not found. Please rerun the deploy script and restart the editor.');
          render();
        }
        return;
      }
      fetch(API + '/api/health', { headers: authHeaders() }).then(function (r) {
        if (r.status === 403) { var err = new Error('auth'); err.auth = true; throw err; }
        return r.json();
      }).then(function (j) {
        if (state !== mine) return;
        if (j && j.ok) {
          clearInterval(state.pollTimer); state.pollTimer = 0; state.ready = true; render(); preloadCurrentDoc();
        }
      }).catch(function (e) {
        if (e && e.auth && state === mine) {
          clearInterval(state.pollTimer); state.pollTimer = 0; state.ready = true;
          state.error = t('工具箱鉴权失败，请重新运行部署脚本并重启编辑器。', 'Extras authentication failed. Please rerun the deploy script and restart the editor.');
          render();
        }
      });
      if (tries > 90) { clearInterval(state.pollTimer); state.pollTimer = 0; state.ready = true; state.error = t('工具箱服务启动超时。请确认 extra-tools 已部署，然后重试。', 'The extras service did not start in time. Make sure extra-tools is deployed, then try again.'); render(); }
    }, 200);
  }
  function currentDocAction(a) { return a === 'output-images' || a === 'export' || a === 'convert-text'; }
  function localizeMessage(value) {
    var s = String(value == null ? '' : value);
    if (!IS_EN) return s;
    var m = s.match(/^已输出 (\d+) 个 PDF$/); if (m) return 'Exported ' + m[1] + ' PDF file' + (m[1] === '1' ? '' : 's');
    m = s.match(/^图片已合并为 PDF/); if (m) return 'Images combined into PDF';
    m = s.match(/^PDF 已合并$/); if (m) return 'PDFs merged';
    m = s.match(/^已拆分为 (\d+) 个单页 PDF$/); if (m) return 'Split into ' + m[1] + ' single-page PDF' + (m[1] === '1' ? '' : 's');
    m = s.match(/^已输出 (\d+) 张图片$/); if (m) return 'Exported ' + m[1] + ' image' + (m[1] === '1' ? '' : 's');
    m = s.match(/^识别完成，共 (\d+) 个字符$/); if (m) return 'Recognized ' + m[1] + ' character' + (m[1] === '1' ? '' : 's');
    m = s.match(/^已生成扫描风格 PDF$/); if (m) return 'Scanned-style PDF created';
    m = s.match(/^已提取 (\d+) 个文本文件$/); if (m) return 'Extracted ' + m[1] + ' text file' + (m[1] === '1' ? '' : 's');
    if (s === '已取消截图') return 'Capture cancelled';
    if (s === '未识别到文字') return 'No text recognized';
    if (s === '完成') return 'Done';
    return s.replace(/^请先选择/, 'Please select ').replace(/^未选择文件$/, 'No file selected');
  }
  function preloadCurrentDoc() {
    if (!state || !state.ready || !currentDocAction(state.action) || state.currentAsked) return;
    var mine = state;
    mine.currentAsked = true;
    if (!mine.title) return;
    api('/api/current', { title: mine.title, kind: mine.kind }).then(function (j) {
      if (state !== mine) return;
      if (!j || !j.path) return;
      mine.currentPath = j.path;
      if (!mine.files.length) { mine.files = [j.path]; mine.autoSource = true; }
      if (!mine.out && j.dir) mine.out = j.dir;
      render();
    }).catch(function () {});
  }

  function ensureStyle() {
    if (document.getElementById('oo-xt-style')) return;
    var css = [
      '.oo-xt-backdrop{position:fixed;inset:0;z-index:2147483000;background:rgba(12,16,22,.52);display:flex;align-items:center;justify-content:center;font-family:"Microsoft YaHei UI","Microsoft YaHei","Segoe UI",sans-serif;font-size:14px;color:#e6e9ee}',
      '.oo-xt-panel{width:min(720px,calc(100vw - 32px));max-height:min(780px,calc(100vh - 32px));overflow:auto;border-radius:14px;background:#24272d;border:1px solid #3a3f48;box-shadow:0 24px 80px rgba(0,0,0,.48);padding:24px 26px 20px;box-sizing:border-box}',
      '.oo-xt-head{display:flex;gap:14px;align-items:flex-start}',
      '.oo-xt-badge{width:46px;height:46px;border-radius:12px;display:flex;align-items:center;justify-content:center;flex:0 0 auto;color:#fff;background:var(--ooxt-accent,#596579)}',
      '.oo-xt-title{font-size:20px;font-weight:700;color:#f3f5f8;line-height:1.3}',
      '.oo-xt-sub{color:#aab0bb;font-size:13px;line-height:1.65;margin-top:5px}',
      '.oo-xt-close{margin-left:auto;width:30px;height:30px;border:0;border-radius:8px;background:transparent;color:#aeb3bd;font-size:22px;line-height:26px;cursor:pointer}.oo-xt-close:hover{background:#383d46;color:#fff}',
      '.oo-xt-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px;margin-top:20px}',
      '.oo-xt-card{display:flex;align-items:center;gap:11px;padding:13px 13px;border:1px solid #3b4049;border-radius:11px;background:#2b2f36;cursor:pointer;text-align:left;color:#e9ecf1;min-height:62px;box-sizing:border-box}',
      '.oo-xt-card:hover{border-color:#5f6c7d;background:#343a43}',
      '.oo-xt-card .oo-xt-badge{width:38px;height:38px;border-radius:10px}',
      '.oo-xt-card b{display:block;font-size:14px;font-weight:600}',
      '.oo-xt-field{margin-top:14px}.oo-xt-label{display:block;font-size:12px;color:#aeb4bf;margin-bottom:6px}',
      '.oo-xt-control{display:flex;align-items:center;gap:8px;flex-wrap:wrap}',
      '.oo-xt-input{flex:1;min-width:180px;box-sizing:border-box;border:1px solid #454b56;border-radius:8px;background:#1d2025;color:#e7eaf0;padding:9px 11px;font-size:13px;outline:none}',
      '.oo-xt-btn{border:1px solid #4e5663;background:#333944;color:#e9ecf1;border-radius:8px;padding:9px 14px;cursor:pointer;font-size:13px;line-height:1.3}',
      '.oo-xt-btn:hover{background:#3c4450}.oo-xt-btn.primary{background:#0f9b8e;border-color:#0f9b8e;color:#fff;font-weight:600}.oo-xt-btn.primary:hover{filter:brightness(1.08)}',
      '.oo-xt-btn:disabled{opacity:.5;cursor:default}',
      '.oo-xt-chip{display:block;background:#1d2025;border:1px solid #343a43;border-radius:8px;padding:7px 9px;margin-top:5px;font-size:12px;color:#cfd5df;word-break:break-all}',
      '.oo-xt-note{font-size:12px;color:#9ca3af;line-height:1.6;margin-top:6px}',
      '.oo-xt-err{margin-top:12px;padding:10px 12px;border-radius:8px;background:#442626;border:1px solid #7a3a3a;color:#ffc9c9;white-space:pre-wrap;word-break:break-word}',
      '.oo-xt-ok{margin-top:12px;padding:10px 12px;border-radius:8px;background:#213b31;border:1px solid #356b53;color:#c5f2d9}',
      '.oo-xt-result{margin-top:14px}.oo-xt-text{white-space:pre-wrap;word-break:break-word;background:#1a1d22;border:1px solid #3d434d;border-radius:8px;padding:12px;max-height:220px;overflow:auto;font-family:Consolas,"Microsoft YaHei UI",monospace;font-size:13px;line-height:1.6;color:#e2e5ea}',
      '.oo-xt-foot{display:flex;gap:9px;justify-content:flex-end;margin-top:20px;padding-top:14px;border-top:1px solid #34383f}',
      '.oo-xt-option{display:flex;gap:8px;align-items:center;font-size:13px;color:#d4d8e0;margin-right:16px}.oo-xt-option select{background:#1d2025;color:#e7eaf0;border:1px solid #454b56;border-radius:6px;padding:5px 8px}',
      '.oo-xt-pickrow{display:flex;gap:8px;align-items:center}.oo-xt-files{flex:1;min-width:0}.oo-xt-empty{color:#7f8794;font-size:12px}',
      '.oo-xt-formats{font-size:12px;color:#8e96a2;margin-left:8px;font-weight:400}',
      'body.theme-type-light .oo-xt-panel{background:#fff;color:#272b32;border-color:#d8dce3}',
      'body.theme-type-light .oo-xt-title{color:#1d232b}',
      'body.theme-type-light .oo-xt-sub,body.theme-type-light .oo-xt-label,body.theme-type-light .oo-xt-note{color:#5f6773}',
      'body.theme-type-light .oo-xt-card{background:#f5f6f8;color:#262b33;border-color:#dde1e7}',
      'body.theme-type-light .oo-xt-input,body.theme-type-light .oo-xt-text,body.theme-type-light .oo-xt-chip{background:#fff;color:#222831;border-color:#cfd5de}',
      'body.theme-type-light .oo-xt-btn{background:#eceff3;color:#252b33;border-color:#c7ced8}',
      'body.theme-type-light .oo-xt-option select{background:#fff;color:#252b33;border-color:#c7ced8}',
      'body.theme-type-light .oo-xt-foot{border-color:#e4e7ec}'
    ].join('\n');
    var st = document.createElement('style');
    st.id = 'oo-xt-style';
    st.textContent = css;
    document.head.appendChild(st);
  }

  function dashboardHtml() {
    var list = ORDER[state.kind] || ORDER.word;
    var cards = list.map(function (a) {
      var d = ACTIONS[a];
      return '<button class="oo-xt-card" data-ooxt="goto" data-action="' + a + '" style="--ooxt-accent:' + d.color + '">' +
        '<span class="oo-xt-badge">' + svg(d.icon, 22) + '</span><span><b>' + esc(d.title) + '</b></span></button>';
    }).join('');
    return '<div class="oo-xt-head"><div class="oo-xt-badge" style="--ooxt-accent:#4b6d86">' + svg('toolbox', 24) + '</div>' +
      '<div><div class="oo-xt-title">' + t('其余功能 · 工具箱', 'Other tools · Toolbox') + '</div><div class="oo-xt-sub">' +
      esc(KIND_LABEL[state.kind] || KIND_LABEL.word) + t('格式专属快捷功能；点击卡片打开对应面板。', ' shortcuts. Click a card to open its panel.') + '</div></div>' +
      '<button class="oo-xt-close" data-ooxt="close" title="' + t('关闭', 'Close') + '">×</button></div>' +
      '<div class="oo-xt-grid">' + cards + '</div>' +
      (state.error ? '<div class="oo-xt-err">' + esc(state.error) + '</div>' : '') +
      '<div class="oo-xt-foot"><button class="oo-xt-btn" data-ooxt="close">' + t('关闭', 'Close') + '</button></div>';
  }
  function fieldHtml(def) {
    var files = def.files;
    var out = def.out;
    var h = '';
    if (files) {
      h += '<div class="oo-xt-field"><label class="oo-xt-label">' + esc(files.label) + '</label><div class="oo-xt-control">' +
        '<div class="oo-xt-files">';
      if (state.files.length) h += state.files.map(function (p) { return '<span class="oo-xt-chip">' + esc(basename(p)) + '</span>'; }).join('');
      else h += '<span class="oo-xt-empty">' + t('尚未选择文件', 'No file selected') + '</span>';
      h += '</div><button class="oo-xt-btn" data-ooxt="pick-files">' + t('选择文件…', 'Choose file…') + '</button></div></div>';
      if (state.autoSource) h += '<div class="oo-xt-note">' + t('已自动带入当前打开的文档，可直接开始；需要换文件时再点“选择文件…”。', 'The currently open document is filled in automatically. Click "Choose file…" to change it.') + '</div>';
    }
    if (out) {
      h += '<div class="oo-xt-field"><label class="oo-xt-label">' + esc(out.label) + '</label><div class="oo-xt-control">' +
        '<input class="oo-xt-input" id="ooxt-out" readonly value="' + esc(state.out) + '" placeholder="' + t('尚未选择', 'Not selected') + '">' +
        '<button class="oo-xt-btn" data-ooxt="pick-out">' + (out.kind === 'dir' ? t('选择文件夹…', 'Choose folder…') : t('选择保存位置…', 'Choose save location…')) + '</button></div></div>';
    }
    if (def.options && def.options.length) {
      h += '<div class="oo-xt-field"><div class="oo-xt-control">';
      def.options.forEach(function (o) {
        if (o.type === 'checkbox') {
          h += '<label class="oo-xt-option"><input type="checkbox" id="ooxt-opt-' + o.key + '"' + (state.options[o.key] ? ' checked' : '') + '>' + esc(o.label) + '</label>';
        } else {
          h += '<label class="oo-xt-option">' + esc(o.label) + ' <select id="ooxt-opt-' + o.key + '">' +
            o.items.map(function (it) { return '<option value="' + esc(it[0]) + '"' + (state.options[o.key] === it[0] ? ' selected' : '') + '>' + esc(it[1]) + '</option>'; }).join('') + '</select></label>';
        }
      });
      h += '</div></div>';
    }
    return h;
  }
  function resultHtml() {
    if (!state.result) return '';
    var r = state.result;
    var h = '<div class="oo-xt-result"><div class="oo-xt-ok">' + esc(localizeMessage(r.message || t('完成', 'Done'))) + '</div>';
    if (r.text != null && r.text !== '') {
      h += '<div class="oo-xt-text">' + esc(r.text) + '</div><div style="margin-top:8px"><button class="oo-xt-btn" data-ooxt="copy-text">' + t('复制文字', 'Copy text') + '</button></div>';
    }
    var outs = r.outputs || [];
    if (outs.length) {
      h += '<div class="oo-xt-note">' + t('输出文件：', 'Output files:') + '</div>' + outs.slice(0, 40).map(function (p) {
        return '<span class="oo-xt-chip">' + esc(basename(p)) + ' <button class="oo-xt-btn" style="padding:2px 8px;font-size:11px;margin-left:6px" data-ooxt="reveal" data-path="' + esc(p) + '">' + t('打开位置', 'Show in folder') + '</button></span>';
      }).join('');
      if (outs.length > 40) h += '<div class="oo-xt-note">' + t('…共 ' + outs.length + ' 个文件', '… ' + outs.length + ' files in total') + '</div>';
    }
    h += '</div>';
    return h;
  }
  function formHtml() {
    var def = ACTIONS[state.action];
    if (!def) return dashboardHtml();
    var h = '<div class="oo-xt-head"><div class="oo-xt-badge" style="--ooxt-accent:' + def.color + '">' + svg(def.icon, 24) + '</div>' +
      '<div><div class="oo-xt-title">' + esc(def.title) + '</div><div class="oo-xt-sub">' + esc(def.desc) + '</div></div>' +
      '<button class="oo-xt-close" data-ooxt="close" title="' + t('关闭', 'Close') + '">×</button></div>';
    h += fieldHtml(def);
    if (!state.ready) h += '<div class="oo-xt-note" style="margin-top:14px">' + t('正在启动本地工具箱服务，请稍候…', 'Starting the local extras service, please wait…') + '</div>';
    if (state.error) h += '<div class="oo-xt-err">' + esc(state.error) + '</div>';
    if (state.toast) h += '<div class="oo-xt-ok">' + esc(state.toast) + '</div>';
    h += resultHtml();
    h += '<div class="oo-xt-foot"><button class="oo-xt-btn" data-ooxt="home">' + t('← 工具箱', '← Toolbox') + '</button><button class="oo-xt-btn" data-ooxt="close">' + t('关闭', 'Close') + '</button>' +
      '<button class="oo-xt-btn primary" data-ooxt="run"' + (state.busy || !state.ready ? ' disabled' : '') + '>' + esc(state.busy ? t('正在处理，请稍候…', 'Working, please wait…') : def.run) + '</button></div>';
    return h;
  }
  function render() {
    if (!overlay) return;
    var panel = overlay.querySelector('.oo-xt-panel');
    panel.innerHTML = state.action ? formHtml() : dashboardHtml();
  }
  function close() {
    if (!overlay) return;
    if (state && state.pollTimer) clearInterval(state.pollTimer);
    overlay.parentNode.removeChild(overlay);
    overlay = null; state = null;
    if (keyHandler) { document.removeEventListener('keydown', keyHandler, true); keyHandler = null; }
  }
  function show(nextAction, hostKind, hostTitle) {
    if (!overlay) return;
    if (state && state.pollTimer) clearInterval(state.pollTimer);
    var prev = state || {};
    var kind = (/^(word|cell|slide)$/.test(hostKind || '') ? hostKind : prev.kind);
    var title = hostTitle !== undefined && hostTitle !== null ? String(hostTitle) : (prev.title || '');
    state = initial(nextAction, kind, title);
    state.ready = false; state.busy = false;
    render();
    startServer();
  }
  function fail(err) { state.error = String(err && err.message ? err.message : err); state.busy = false; render(); }
  function pick(req, multiple) {
    state.busy = true; state.error = ''; state.toast = ''; render();
    api('/api/pick', req).then(function (j) {
      state.busy = false;
      if (j.paths && j.paths.length) { state.files = multiple ? j.paths : [j.paths[0]]; state.autoSource = false; }
      render();
    }).catch(fail);
  }
  function pickOut() {
    var def = ACTIONS[state.action]; var out = def.out;
    var req = { kind: out.kind, ext: out.extKey || 'pdf', title: out.label };
    state.busy = true; state.error = ''; state.toast = ''; render();
    api('/api/pick', req).then(function (j) {
      state.busy = false;
      if (j.paths && j.paths.length) state.out = j.paths[0];
      render();
    }).catch(fail);
  }
  function run() {
    var def = ACTIONS[state.action];
    if (!def) return;
    if (def.files && !state.files.length) { state.error = t('请先选择', 'Please select ') + def.files.label; render(); return; }
    if (def.out && !state.out) { state.error = t('请先选择', 'Please select ') + def.out.label; render(); return; }
    state.busy = true; state.error = ''; state.toast = ''; state.result = null; render();
    var payload = { action: state.action, files: state.files, out: state.out || '', options: state.options };
    // Hide our own dialog while the user drags the screen-region overlay, so
    // the OCR image only contains what is behind the editor window.
    var hideForShot = state.action === 'screenshot-ocr' && overlay;
    if (hideForShot) overlay.style.visibility = 'hidden';
    api('/api/run', payload).then(function (j) {
      state.busy = false; state.result = j;
      if (hideForShot) overlay.style.visibility = '';
      render();
    }).catch(function (e) {
      if (hideForShot) overlay.style.visibility = '';
      fail(e);
    });
  }
  function copyText() {
    if (!state.result || !state.result.text) return;
    api('/api/copy', { text: state.result.text }).then(function () { state.toast = t('已复制到剪贴板', 'Copied to clipboard'); render(); }).catch(fail);
  }

  ensureStyle();
  window.ooExtraTools = {
    open: function (action, hostKind, hostTitle) {
      if (ACTION_HOLDER[action] === undefined && action !== '') { action = ''; }
      close();
      overlay = document.createElement('div');
      overlay.id = OVERLAY_ID; overlay.className = 'oo-xt-backdrop';
      overlay.innerHTML = '<div class="oo-xt-panel" role="dialog" aria-modal="true"></div>';
      document.body.appendChild(overlay);
      overlay.addEventListener('mousedown', function (ev) { if (ev.target === overlay) close(); });
      overlay.addEventListener('click', function (ev) {
        var el = ev.target && ev.target.closest ? ev.target.closest('[data-ooxt]') : null;
        if (!el || !state) return;
        var cmd = el.getAttribute('data-ooxt');
        if (cmd === 'close') { close(); return; }
        if (cmd === 'home') { show(''); return; }
        if (cmd === 'goto') { show(el.getAttribute('data-action')); return; }
        if (cmd === 'pick-files') { var d = ACTIONS[state.action]; pick({ kind: 'files', ext: d.files.ext, title: d.files.label }, !!d.files.multi); return; }
        if (cmd === 'pick-out') { pickOut(); return; }
        if (cmd === 'run') { run(); return; }
        if (cmd === 'copy-text') { copyText(); return; }
        if (cmd === 'reveal') {
          api('/api/reveal', { path: el.getAttribute('data-path') || '' }).then(function () { state.toast = t('已打开所在位置', 'Opened file location'); render(); }).catch(fail); return;
        }
      });
      overlay.addEventListener('change', function (ev) {
        if (!state || !ev.target) return;
        var id = ev.target.id || '';
        if (id.indexOf('ooxt-opt-') === 0) {
          var key = id.slice(9);
          state.options[key] = ev.target.type === 'checkbox' ? !!ev.target.checked : ev.target.value;
        }
      });
      keyHandler = function (ev) { if (ev.key === 'Escape' && overlay) { ev.stopPropagation(); close(); } };
      document.addEventListener('keydown', keyHandler, true);
      show(action || '', hostKind, hostTitle);
      return true;
    },
    close: close
  };
  // The plugin iframe's direct parent is the editor iframe (not this top
  // window). It therefore posts an open request upward through window.top;
  // file:// frames may not share a usable JS origin, so postMessage is the
  // one path that works in both the api-shell and top-level editor layouts.
  window.addEventListener('message', function (ev) {
    var d = ev && ev.data;
    if (!d || d.type !== 'oo-extra-tools-open') return;
    if (!window.ooExtraTools) return;
    window.ooExtraTools.open(typeof d.action === 'string' ? d.action : '',
      typeof d.kind === 'string' ? d.kind : 'word', typeof d.title === 'string' ? d.title : '');
  });
  var ACTION_HOLDER = ACTIONS;
})();

#ifndef CDOCUMENTMANAGER_H
#define CDOCUMENTMANAGER_H

/* B1：文档管理器（header-only，避免动 qmake 工程文件）。
 *
 * 目的：把"文档"从窗口的附属物变成有独立身份的实体——登记谁存在、住在哪个窗口、
 * 何时创建/销毁。B1 只做登记与查询（不改行为），B2 再把建窗/搬移交给 WindowManager。
 *
 * 回退开关：环境变量 OO_DOCMGR=0 时所有登记动作退化为 no-op。
 * 不变量与路径定义见 docs/ownership.md、PLAN-MULTIWIN.md §1.2。
 */

#include <QString>
#include <QStringList>
#include <QVector>
#include <QtGlobal>

#include "components/asctabwidget.h"
#include "components/ctabpanel.h"
#include "windows/cmainwindow.h"

struct CDocumentInfo
{
    CTabPanel *   panel = nullptr;
    CMainWindow * host  = nullptr;
    int           view  = -1;
    QString       title;
};

class CDocumentManager
{
public:
    static CDocumentManager & instance()
    {
        static CDocumentManager _manager;
        return _manager;
    }

    static bool enabled()
    {
        // 未设置 = 开；只有显式 OO_DOCMGR=0 才关（回退用）。
        static const bool _on = qgetenv("OO_DOCMGR") != QByteArrayLiteral("0");
        return _on;
    }

    void registerDocument(CTabPanel * panel, int viewId = -1)
    {
        if ( !enabled() || !panel || find(panel) )
            return;

        CDocumentInfo _doc;
        _doc.panel = panel;
        _doc.view  = viewId;
        _doc.title = panel->data() ? panel->data()->title() : QString();
        m_docs.push_back(_doc);
        qDebug("[DM] register view=%d panel=%p title=\"%s\"", _doc.view, (void*)_doc.panel,
               qPrintable(_doc.title));
    }

    void unregisterDocument(CTabPanel * panel)
    {
        if ( !enabled() || !panel )
            return;
        for (int i = 0; i < m_docs.size(); ++i) {
            if ( m_docs.at(i).panel == panel ) {
                qDebug("[DM] unregister view=%d panel=%p", m_docs.at(i).view, (void*)panel);
                m_docs.remove(i);
                return;
            }
        }
    }

    /* 窗口接管标签栈后回填 host；只遍历该窗口的标签，不做任何移动。 */
    void bindHost(CMainWindow * window)
    {
        if ( !enabled() || !window || !window->tabWidget() )
            return;

        CAscTabWidget * _tabs = window->tabWidget();
        for (int i = 0; i < _tabs->count(); ++i) {
            CTabPanel * _panel = _tabs->panel(i);
            if ( !_panel )
                continue;
            CDocumentInfo * _doc = find(_panel);
            if ( !_doc ) {
                registerDocument(_panel);
                _doc = find(_panel);
            }
            if ( _doc ) {
                _doc->host = window;
                _doc->view = _tabs->viewByIndex(i);
                if ( _doc->title.isEmpty() && _panel->data() )
                    _doc->title = _panel->data()->title();
            }
        }
    }

    CDocumentInfo * find(CTabPanel * panel)
    {
        for (int i = 0; i < m_docs.size(); ++i) {
            if ( m_docs.at(i).panel == panel )
                return &m_docs[i];
        }
        return nullptr;
    }

    const CDocumentInfo * find(CTabPanel * panel) const
    {
        for (int i = 0; i < m_docs.size(); ++i) {
            if ( m_docs.at(i).panel == panel )
                return &m_docs[i];
        }
        return nullptr;
    }

    CMainWindow * hostOf(CTabPanel * panel) const
    {
        const CDocumentInfo * _doc = find(panel);
        return _doc ? _doc->host : nullptr;
    }

    int count() const { return m_docs.size(); }
    const QVector<CDocumentInfo> & documents() const { return m_docs; }

    /* 不自洽条数：host 为空却已在窗口里，或 host 并不持有该面板。 */
    int mismatchCount() const
    {
        int _errors = 0;
        for (const CDocumentInfo & _doc : m_docs) {
            if ( !_doc.panel )
                continue;
            if ( !_doc.host ) {
                if ( _doc.panel->window() )
                    ++_errors;
                continue;
            }
            CAscTabWidget * _tabs = _doc.host->tabWidget();
            bool _held = false;
            if ( _tabs ) {
                for (int i = 0; i < _tabs->count(); ++i) {
                    if ( _tabs->panel(i) == _doc.panel ) {
                        _held = true;
                        break;
                    }
                }
            }
            if ( !_held )
                ++_errors;
        }
        return _errors;
    }

    QString dump() const
    {
        QStringList _lines;
        _lines << QString("[DM] docs=%1 enabled=%2").arg(m_docs.size()).arg(enabled() ? 1 : 0);
        for (int i = 0; i < m_docs.size(); ++i) {
            const CDocumentInfo & _doc = m_docs.at(i);
            _lines << QString("  [D%1] view=%2 panel=%3 host=%4 title=\"%5\"")
                          .arg(i)
                          .arg(_doc.view)
                          .arg((quintptr)_doc.panel, 0, 16)
                          .arg((quintptr)_doc.host, 0, 16)
                          .arg(_doc.title);
        }
        _lines << QString("[DM-INV] mismatch=%1").arg(mismatchCount());
        return _lines.join("\n");
    }

private:
    CDocumentManager() = default;

    QVector<CDocumentInfo> m_docs;
};

#endif // CDOCUMENTMANAGER_H

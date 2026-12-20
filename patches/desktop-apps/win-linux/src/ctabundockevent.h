/*
 * Copyright (C) Ascensio System SIA, 2009-2026
 *
 * This program is a free software product. You can redistribute it and/or
 * modify it under the terms of the GNU Affero General Public License (AGPL)
 * version 3 as published by the Free Software Foundation, together with the
 * additional terms provided in the LICENSE file.
 *
 * This program is distributed WITHOUT ANY WARRANTY; without even the implied
 * warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. For
 * details, see the GNU AGPL at: https://www.gnu.org/licenses/agpl-3.0.html
 *
 * You can contact Ascensio System SIA by email at info@onlyoffice.com
 * or by postal mail at 20A-6 Ernesta Birznieka-Upisha Street, Riga,
 * LV-1050, Latvia, European Union.
 *
 * The interactive user interfaces in modified versions of the Program
 * are required to display Appropriate Legal Notices in accordance with
 * Section 5 of the GNU AGPL version 3.
 *
 * No trademark rights are granted under this License.
 *
 * All non-code elements of the Product, including illustrations,
 * icon sets, and technical writing content, are licensed under the
 * Creative Commons Attribution-ShareAlike 4.0 International License:
 * https://creativecommons.org/licenses/by-sa/4.0/legalcode
 *
 * This license applies only to such non-code elements and does not
 * modify or replace the licensing terms applicable to the Program's
 * source code, which remains licensed under the GNU Affero General
 * Public License v3.
 *
 * SPDX-License-Identifier: AGPL-3.0-only
 */

#ifndef CTABUNDOCKEVENT_H
#define CTABUNDOCKEVENT_H

#include <QEvent>
#include <QWidget>
#include <QPoint>

//const QEvent::Type TAB_UNDOCK_EVENT = static_cast<QEvent::Type>(QEvent::User + 1);

class CMainWindow;

class CTabUndockEvent : public QEvent
{
public:
    CTabUndockEvent(int index)
        : QEvent(CTabUndockEvent::type())
        , m_index(index)
    {
        ignore();
    }

    // 多主窗：必须带来源窗口，否则处理端只能猜 m_pMainWindow
    CTabUndockEvent(int index, QWidget * panel, CMainWindow * source)
        : QEvent(CTabUndockEvent::type())
        , m_widget(panel)
        , m_index(index)
        , m_source(source)
    {
        ignore();
    }

    CTabUndockEvent(QWidget * panel)
        : QEvent(CTabUndockEvent::type())
        , m_widget(panel)
    {
        ignore();
    }

    static QEvent::Type type()
    {
        return static_cast<QEvent::Type>(QEvent::User + 1);
    }

    QWidget * panel() const
    {
        return m_widget;
    }

    int index() const
    {
        return m_index;
    }

    CMainWindow * sourceWindow() const
    {
        return m_source;
    }

    // 按下鼠标时在来源窗口客户区内的偏移（屏幕坐标差），拖出后新窗口保持同一抓取点
    void setPressGlobalPos(const QPoint &p) { m_pressGlobal = p; }
    QPoint pressGlobalPos() const { return m_pressGlobal; }

    // 按下点在标签内部的相对偏移；新窗口据此把同一个标签放回鼠标下
    void setInTabOffset(const QPoint &p) { m_inTabOffset = p; }
    QPoint inTabOffset() const { return m_inTabOffset; }

private:
    QWidget * m_widget = nullptr;
    int m_index = -1;
    CMainWindow * m_source = nullptr;
    QPoint m_pressGlobal;
    QPoint m_inTabOffset;
};

#endif // CTABUNDOCKEVENT_H

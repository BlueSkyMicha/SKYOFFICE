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

#include "clogger.h"
#include "utils.h"
#include <memory>
#include <QDir>
#include <QCoreApplication>
#include <QFileInfo>
#ifdef _WIN32
#include <windows.h>
#endif


CLogger::CLogger(QObject *parent, QString fileName)
    : QObject(parent)
{
    if ( !fileName.isEmpty() ) {
        m_file = new QFile(fileName);
        m_file->open(QIODevice::Append | QIODevice::Text);
    }
}

CLogger::~CLogger()
{
    if ( m_file )
        m_file->close();
}

void CLogger::write(const QString &value)
{
    QString text(value);// + "";
    if ( m_showDate )
        text = QDateTime::currentDateTime().toString("dd.MM.yyyy hh:mm:ss ") + text;

    QTextStream out(m_file);
#ifdef QT_VERSION_6
    out.setEncoding(QStringConverter::Utf8);
#else
    out.setCodec("UTF-8");
#endif
    if ( m_file ) {
#if QT_VERSION >= QT_VERSION_CHECK(5,14,0)
        out << text << Qt::endl;
#else
        out << text << endl;
#endif
    }
}

//void CLogger::setShowDateTime(bool value)
//{
//    m_showDate = value;
//}

#ifdef _WIN32
static void ooAppendLogW(const QString & text)
{
    // 安装目录旁的 oo-log.txt：路径确定、权限确定，不依赖环境变量
    static char s_path[MAX_PATH * 2] = { 0 };
    if ( !s_path[0] ) {
        char _exe[MAX_PATH] = { 0 };
        GetModuleFileNameA(nullptr, _exe, MAX_PATH);
        char * _slash = strrchr(_exe, '\\');
        if ( _slash ) *( _slash + 1 ) = 0;
        _snprintf_s(s_path, sizeof(s_path), _TRUNCATE, "%soo-log.txt", _exe);
    }

    FILE * _f = nullptr;
    if ( fopen_s(&_f, s_path, "a") != 0 || !_f )
        return;

    SYSTEMTIME _st; GetLocalTime(&_st);
    fprintf(_f, "%02d:%02d:%02d.%03d [%lu] %ls\n",
            _st.wHour, _st.wMinute, _st.wSecond, _st.wMilliseconds,
            GetCurrentThreadId(), text.toStdWString().c_str());
    fclose(_f);
}
#endif

void CLogger::log(const QString& str)
{
    static const bool _enabled = qgetenv("OO_LOG") != "0";
    if ( !_enabled )
        return;

#ifdef _WIN32
    ooAppendLogW(str);
#else
    QString _file_name = Utils::getAppCommonPath() + "/app.log";
    std::unique_ptr<CLogger> _logger(new CLogger(0, _file_name));
    _logger->write(str);
#endif
}

#ifdef _WIN32
static LONG WINAPI ooUnhandledExceptionFilter(EXCEPTION_POINTERS * ep)
{
    QString _msg = QString("[CRASH] code=0x%1 address=0x%2 tid=%3")
            .arg((quintptr)ep->ExceptionRecord->ExceptionCode, 0, 16)
            .arg((quintptr)ep->ExceptionRecord->ExceptionAddress, 0, 16)
            .arg((quintptr)GetCurrentThreadId());
    CLogger::log(_msg);
    return EXCEPTION_EXECUTE_HANDLER;
}
#endif

static void ooMessageHandler(QtMsgType type, const QMessageLogContext &, const QString & msg)
{
    const char * tag = "INFO";
    switch ( type ) {
    case QtDebugMsg:    tag = "DEBUG"; break;
    case QtInfoMsg:     tag = "INFO";  break;
    case QtWarningMsg:  tag = "WARN";  break;
    case QtCriticalMsg: tag = "ERROR"; break;
    case QtFatalMsg:    tag = "FATAL"; break;
    }
    CLogger::log(QString("[QT-%1] %2").arg(tag, msg));
}

void CLogger::installHandlers()
{
#ifdef _WIN32
    SetUnhandledExceptionFilter(ooUnhandledExceptionFilter);
#endif
    qInstallMessageHandler(ooMessageHandler);
    CLogger::log(QString("[BOOT] ONLYOFFICE started, pid=%1").arg((quintptr)QCoreApplication::applicationPid()));
}

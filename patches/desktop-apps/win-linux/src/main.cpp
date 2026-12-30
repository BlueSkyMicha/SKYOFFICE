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

#ifdef _WIN32
# include "platform_win/singleapplication.h"
#else
# include <gtk/gtk.h>
# include "platform_linux/singleapplication.h"
# include "components/cmessage.h"
# include <unistd.h>
#endif
#include "cascapplicationmanagerwrapper.h"
#include "defines.h"
#include "clangater.h"
#include "clogger.h"
#include "version.h"
#include "utils.h"

#include <cstdio>
#include <windows.h>
static const char * ooProbePath()
{
    static char s_path[MAX_PATH * 2] = { 0 };
    if ( !s_path[0] ) {
        char _exe[MAX_PATH] = { 0 };
        GetModuleFileNameA(nullptr, _exe, MAX_PATH);
        char * _slash = strrchr(_exe, '\\');
        if ( _slash ) *( _slash + 1 ) = 0;
        _snprintf_s(s_path, sizeof(s_path), _TRUNCATE, "%soo-boot-probe.txt", _exe);
    }
    return s_path;
}
namespace { struct OoBootProbe { OoBootProbe() { FILE * f = nullptr; if ( fopen_s(&f, ooProbePath(), "a") == 0 && f ) { fprintf(f, "OO_BOOT_PROBE\n"); fclose(f); } } } g_ooBootProbe; }

#include "chelp.h"
#include "common/File.h"
#include <QStyleFactory>
#include <QTimer>
#include <string>
#include <vector>


int main( int argc, char *argv[] )
{
#ifdef _WIN32
    Core_SetProcessDpiAwareness();
    Utils::setAppUserModelId();
    WCHAR * cm_line = GetCommandLine();
    InputArgs::init(cm_line);
    if ( InputArgs::contains(L"--assoc") ) {
        return 0;
    }
#if defined(SKYOFFICE_CEF138_COMPAT)
    // CEF 138: Chromium's child-process launcher fails when the editor is
    // started without valid standard handles (Explorer double-click, cmd
    // `start ""`, or the compat self-relaunch below with bInheritHandles=FALSE),
    // which makes the GPU process unusable and aborts the app. Attach NUL to
    // any missing standard handle before CEF initializes.
    {
        const DWORD stdIds[3] = { STD_INPUT_HANDLE, STD_OUTPUT_HANDLE, STD_ERROR_HANDLE };
        for ( int i = 0; i < 3; i++ ) {
            HANDLE h = GetStdHandle(stdIds[i]);
            DWORD flags = 0;
            bool usable = (h != NULL && h != INVALID_HANDLE_VALUE
                    && GetHandleInformation(h, &flags) && (flags & HANDLE_FLAG_INHERIT));
            if ( !usable ) {
                SECURITY_ATTRIBUTES sa = {};
                sa.nLength = sizeof(sa);
                sa.bInheritHandle = TRUE;
                HANDLE nul = CreateFileW(L"NUL",
                        (stdIds[i] == STD_INPUT_HANDLE) ? GENERIC_READ : GENERIC_WRITE,
                        FILE_SHARE_READ | FILE_SHARE_WRITE, &sa, OPEN_EXISTING, 0, NULL);
                if ( nul != INVALID_HANDLE_VALUE )
                    SetStdHandle(stdIds[i], nul);
            }
        }
    }
#endif
#else
    qunsetenv("QT_FONT_DPI");
    qputenv("QT_SCALE_FACTOR", "1");
    qputenv("QT_QPA_PLATFORM", "xcb");
    qputenv("GDK_BACKEND", "x11");
    InputArgs::init(argc, argv);
    if (geteuid() == 0) {
        CMessage::warning(nullptr, WARNING_LAUNCH_WITH_ADMIN_RIGHTS);
        return 0;
    }
    if ( InputArgs::contains(L"--set-instapp-port") ) {
        Utils::setInstAppPort(std::stoi(InputArgs::argument_value(L"--set-instapp-port")));
        return 0;
    }
#endif
#ifdef QT_VERSION_6
    qputenv("QT_ENABLE_HIGHDPI_SCALING", "0");
#else
    QCoreApplication::setAttribute(Qt::AA_DisableHighDpiScaling);
#endif
    QCoreApplication::setAttribute(Qt::AA_Use96Dpi);
    QCoreApplication::setApplicationName(QString::fromUtf8(WINDOW_NAME));
    QApplication::setApplicationDisplayName(QString::fromUtf8(WINDOW_NAME));

    if ( InputArgs::contains(L"--version") ) {
        qWarning() << VER_PRODUCTNAME_STR << "ver." << VER_FILEVERSION_STR;
        return 0;
    } else
    if ( InputArgs::contains(L"--help") ) {
        CHelp::out();
        return 0;
    }
    if ( InputArgs::contains(L"--updates-reset") ) {
        GET_REGISTRY_USER(reg_user)
        reg_user.beginGroup("Updates");
        reg_user.remove("");
        reg_user.endGroup();
        reg_user.remove("autoUpdateMode");
    }
    if ( InputArgs::contains(L"--geometry=default") ) {
        GET_REGISTRY_USER(reg_user)
        reg_user.remove("maximized");
        reg_user.remove("position");
    }
    if ( InputArgs::contains(L"--lock-portals") ) {
        GET_REGISTRY_USER(reg_user)
        reg_user.setValue("lockPortals", true);
    } else
    if ( InputArgs::contains(L"--unlock-portals") ) {
        GET_REGISTRY_USER(reg_user)
        reg_user.remove("lockPortals");
    }

#if defined(SKYOFFICE_CEF138_COMPAT) && defined(_WIN32)
    // CEF 138's GPU process aborts on hosts without usable hardware GPU and
    // its WebGL fallback must be opted into explicitly. Windows child
    // processes inherit the OS command line, so relaunch this executable once
    // with the compatibility switches BEFORE SingleApplication takes its
    // single-instance lock (the parent returns without acquiring it).
    {
        std::wstring cmd = ::GetCommandLineW();
        if (cmd.find(L"--skyoffice-cef138-compat") == std::wstring::npos)
        {
            std::wstring newCmd = cmd +
                L" --skyoffice-cef138-compat --disable-gpu --disable-gpu-compositing --disable-features=Vulkan --enable-unsafe-swiftshader --no-startup-window";
            wchar_t exePath[MAX_PATH + 1] = {};
            ::GetModuleFileNameW(NULL, exePath, MAX_PATH);
            std::vector<wchar_t> buf(newCmd.begin(), newCmd.end());
            buf.push_back(L'\0');
            STARTUPINFOW si = {};
            PROCESS_INFORMATION pi = {};
            si.cb = sizeof(si);
            if (::CreateProcessW(exePath, buf.data(), NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi))
            {
                ::CloseHandle(pi.hThread);
                ::CloseHandle(pi.hProcess);
                return 0;
            }
        }
    }
#endif

    SingleApplication app(argc, argv);
    CLogger::installHandlers();

    if ( !app.isPrimary() ) {
        QString _out_args;
        auto _args = InputArgs::arguments();
        if (_args.size() > 0) {
            foreach (auto w_arg, _args) {
                const QString arg = QString::fromStdWString(w_arg);
                if ( arg.startsWith("--new:") )
                    _out_args.append(arg).append("\x01");
                else
                if ( arg.mid(0,2) != "--" )
                    _out_args.append(arg + "\x01");
            }
        }
        bool res = app.sendMessage(_out_args.toUtf8());
        CLogger::log("The instance is not primary and will be closed. Parameter sending status: " + QString::number(res));
        return 0;
    }

    app.setAttribute(Qt::AA_UseHighDpiPixmaps);
    app.setStyle(QStyleFactory::create("Fusion"));

    /* the order is important */
#ifdef __linux
    gtk_init(&argc, &argv);
#endif
    CApplicationCEF::Prepare(argc, argv);
    CApplicationCEF* application_cef = new CApplicationCEF();
    CAscApplicationManager &manager = AscAppManager::getInstance();

    /* setup paths */
    QString common_data_path = Utils::getAppCommonPath();
    manager.m_oSettings.SetUserDataPath(common_data_path.toStdWString());
    manager.m_oSettings.user_templates_path = (common_data_path + "/templates").toStdWString();
#ifdef _WIN32
    Utils::makepath(common_data_path + "/data");
    Utils::makepath(QString::fromStdWString(manager.m_oSettings.fonts_cache_info_path));
#endif

    const std::wstring app_path = NSFile::GetProcessDirectory();
    manager.m_oSettings.spell_dictionaries_path    = app_path + L"/dictionaries";
    manager.m_oSettings.file_converter_path        = app_path + L"/converter";
    manager.m_oSettings.local_editors_path         = app_path + L"/editors/web-apps/apps/api/documents/index.html";
    manager.m_oSettings.system_templates_path      = app_path  + L"/converter/templates";
    manager.m_oSettings.additional_fonts_folder.push_back(app_path + L"/fonts");
    manager.m_oSettings.country = Utils::systemLocationCode().toStdString();
    manager.m_oSettings.connection_error_path      = app_path + L"/editors/webext/noconnect.html";

    application_cef->Init_CEF(&manager, argc, argv);
    /* ********************** */

//    GET_REGISTRY_SYSTEM(reg_system)
    GET_REGISTRY_USER(reg_user)
    reg_user.setFallbacksEnabled(false);

    /* read lang fom different places
     * cmd argument --lang:en apply the language one time
     * cmd argument --keeplang:en also keep the language for next sessions
    */
    CLangater::init();
    AscAppManager::initializeApp();
    AscAppManager::startApp();

    /* B0：所有权快照。--oo-dump 让进程在 2.5s 后打印一次 [DUMP]（窗口/标签/CEF view 的对应关系
     * 与两条不变量检查），随后退出。只在显式传参时生效，正常启动行为不变。 */
    if ( InputArgs::contains(L"--oo-dump") ) {
        QTimer::singleShot(2500, &app, [&app, &manager]() {
            CAscApplicationManagerWrapper * _w =
                    dynamic_cast<CAscApplicationManagerWrapper *>(&manager);
            const QString _dump = _w ? _w->dumpOwnership()
                                     : QStringLiteral("[DUMP] wrapper cast failed");
            qDebug().noquote() << _dump;
            CLogger::log(_dump);

            // 快照另存为独立文件：多线程日志会互相插入半行，机器解析时不靠 oo-log.txt。
            char _exe[MAX_PATH] = { 0 };
            GetModuleFileNameA(nullptr, _exe, MAX_PATH);
            char * _slash = strrchr(_exe, '\\');
            if ( _slash ) *( _slash + 1 ) = 0;
            char _path[MAX_PATH * 2] = { 0 };
            _snprintf_s(_path, sizeof(_path), _TRUNCATE, "%soo-dump.txt", _exe);
            FILE * _f = nullptr;
            if ( fopen_s(&_f, _path, "wb") == 0 && _f ) {
                const QByteArray _utf8 = _dump.toUtf8();
                fwrite(_utf8.constData(), 1, size_t(_utf8.size()), _f);
                fflush(_f);
                fclose(_f);
            }

            // 诊断模式：不走 CloseApplication（会被更新检查的模态框卡住），刷盘后直接退出。
            std::fflush(nullptr);
            std::exit(0);
        });
    }

    manager.StartSpellChecker();
    manager.StartKeyboardChecker();
    manager.CheckFonts();

    bool bIsOwnMessageLoop = false;
    int exit_code = application_cef->RunMessageLoop(bIsOwnMessageLoop);
    if (!bIsOwnMessageLoop)
        exit_code = app.exec();

    manager.CloseApplication();
    delete application_cef;
    return exit_code;
}

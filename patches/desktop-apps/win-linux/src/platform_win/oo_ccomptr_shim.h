#pragma once
// OO_NO_ATL: 只替代 ATL 的 CComPtr（本项目仅用于 IUIAutomation），避免整包安装 ATL。
#include <Unknwn.h>
#include <combaseapi.h>
template <class T>
class CComPtrShim
{
public:
    T* p;
    CComPtrShim() : p(nullptr) {}
    CComPtrShim(const CComPtrShim& o) : p(o.p) { if (p) p->AddRef(); }
    ~CComPtrShim() { if (p) p->Release(); }
    T** operator&() { return &p; }
    T* operator->() const { return p; }
    T* operator=(T* q) { if (p) p->Release(); p = q; return p; }
    operator T*() const { return p; }
    void Attach(T* q) { if (p) p->Release(); p = q; }
    void Release() { if (p) { p->Release(); p = nullptr; } }
    bool operator!() const { return p == nullptr; }
    HRESULT CoCreateInstance(const GUID& clsid)
    {
        if (p) { p->Release(); p = nullptr; }
        return ::CoCreateInstance(clsid, NULL, CLSCTX_ALL, __uuidof(T), (void**)&p);
    }
};

// OO_NO_ATL: 文件里还用到了 CComBSTR
class CComBSTR
{
public:
    BSTR b;
    CComBSTR() : b(nullptr) {}
    CComBSTR(LPCWSTR s) : b(s ? SysAllocString(s) : nullptr) {}
    CComBSTR(const CComBSTR& o) : b(o.b ? SysAllocString(o.b) : nullptr) {}
    ~CComBSTR() { if (b) SysFreeString(b); }
    CComBSTR& operator=(LPCWSTR s) { if (b) SysFreeString(b); b = s ? SysAllocString(s) : nullptr; return *this; }
    operator BSTR() const { return b; }
    BSTR* operator&() { return &b; }
    UINT Length() const { return b ? SysStringLen(b) : 0; }
    void Empty() { if (b) { SysFreeString(b); b = nullptr; } }
    bool operator!() const { return b == nullptr; }
};

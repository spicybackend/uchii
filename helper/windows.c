/* What Uchii asks Windows itself for, as Godot has no way to: volume,
 * brightness, power mode, battery and sleep. One call for each thing, and
 * nothing stays running but `listen`. SystemControl, SystemStatus and
 * WindowsButtons read what it prints.
 *
 * uchii-helper status              one line for each thing this computer has
 * uchii-helper volume 0.55         also ends a mute
 * uchii-helper brightness 40       in percent
 * uchii-helper power balanced      low-power, balanced or performance
 * uchii-helper sleep
 * uchii-helper listen 1234         one line for each press of our shortcut or
 *                                  of a handheld's extra buttons, and when the
 *                                  Xbox button or View and Menu are held, until
 *                                  the process with that number ends. Before it
 *                                  a line with the title of what is in front
 * uchii-helper close 5678          ends the game with that window
 * uchii-helper keys 1234 42 59     presses these keys together, by their place
 *                                  on the keyboard, but only for that process
 * uchii-helper front 1234 [5678]   whether that process is in front, or has window 5678
 * uchii-helper time 1700000000 F   gives the file F that time
 * uchii-helper flush F G           waits until these files are on the drive
 * uchii-helper windows 1234        how many windows that process shows
 * uchii-helper no 1234             closes what it asks, which says no to it
 *
 * Built by scripts/helper.sh.
 */
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <initguid.h>
#include <mmdeviceapi.h>
#include <endpointvolume.h>
#include <powrprof.h>
#include <shellapi.h>
#include <tlhelp32.h>
#include <winioctl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Named here, as not every compiler's library has them. */
static const GUID ENUMERATOR = {0xbcde0395, 0xe52f, 0x467c, {0x8e, 0x3d, 0xc4, 0x57, 0x92, 0x91, 0x69, 0x2e}};
static const GUID I_ENUMERATOR = {0xa95664d2, 0x9614, 0x4f35, {0xa7, 0x46, 0xde, 0x8d, 0xb6, 0x36, 0x17, 0xe6}};
static const GUID I_VOLUME = {0x5cdf2c82, 0x841e, 0x4546, {0x97, 0x22, 0x0c, 0xf7, 0x40, 0x78, 0x22, 0x9a}};

/* ---- volume */

static IAudioEndpointVolume *speakers(void) {
	IMMDeviceEnumerator *all = NULL;
	IMMDevice *one = NULL;
	IAudioEndpointVolume *out = NULL;
	CoInitializeEx(NULL, COINIT_MULTITHREADED);
	if (FAILED(CoCreateInstance(&ENUMERATOR, NULL, CLSCTX_ALL, &I_ENUMERATOR, (void **)&all)))
		return NULL;
	if (SUCCEEDED(IMMDeviceEnumerator_GetDefaultAudioEndpoint(all, eRender, eConsole, &one))) {
		if (FAILED(IMMDevice_Activate(one, &I_VOLUME, CLSCTX_ALL, NULL, (void **)&out)))
			out = NULL;
		IMMDevice_Release(one);
	}
	IMMDeviceEnumerator_Release(all);
	return out;
}

static void tell_volume(void) {
	IAudioEndpointVolume *v = speakers();
	float at = 0;
	BOOL muted = FALSE;
	if (v && SUCCEEDED(IAudioEndpointVolume_GetMasterVolumeLevelScalar(v, &at))) {
		IAudioEndpointVolume_GetMute(v, &muted);
		printf("volume %.2f %s\n", at, muted ? "muted" : "on");
	}
}

static int set_volume(float to) {
	IAudioEndpointVolume *v = speakers();
	if (!v)
		return 1;
	IAudioEndpointVolume_SetMute(v, FALSE, NULL);
	return FAILED(IAudioEndpointVolume_SetMasterVolumeLevelScalar(v, to < 0 ? 0 : to > 1 ? 1 : to, NULL));
}

/* ---- brightness, of a built-in screen only */

#define QUERY_LEVELS CTL_CODE(FILE_DEVICE_VIDEO, 293, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define QUERY_LIGHT CTL_CODE(FILE_DEVICE_VIDEO, 294, METHOD_BUFFERED, FILE_ANY_ACCESS)
#define SET_LIGHT CTL_CODE(FILE_DEVICE_VIDEO, 295, METHOD_BUFFERED, FILE_ANY_ACCESS)

struct light {
	UCHAR which; /* 1 plugged in, 2 on battery, 3 both */
	UCHAR plugged;
	UCHAR battery;
};

static HANDLE screen(void) {
	return CreateFileW(L"\\\\.\\LCD", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
}

static int levels(HANDLE s, UCHAR *all) {
	DWORD got = 0;
	return DeviceIoControl(s, QUERY_LEVELS, NULL, 0, all, 256, &got, NULL) ? (int)got : 0;
}

static void tell_brightness(void) {
	HANDLE s = screen();
	UCHAR all[256];
	struct light now;
	DWORD got = 0;
	if (s == INVALID_HANDLE_VALUE)
		return;
	if (levels(s, all) > 1 && DeviceIoControl(s, QUERY_LIGHT, NULL, 0, &now, sizeof now, &got, NULL))
		printf("brightness %d\n", now.which == 2 ? now.battery : now.plugged);
	CloseHandle(s);
}

/* A screen takes only the levels it names, so the nearest one. */
static int set_brightness(int to) {
	HANDLE s = screen();
	UCHAR all[256];
	struct light next = {3, 0, 0};
	DWORD got = 0;
	int n, i, best = -1;
	if (s == INVALID_HANDLE_VALUE)
		return 1;
	n = levels(s, all);
	for (i = 0; i < n; i++)
		if (best < 0 || abs(all[i] - to) < abs(best - to))
			best = all[i];
	if (best < 0)
		return 1;
	next.battery = next.plugged = (UCHAR)best;
	return !DeviceIoControl(s, SET_LIGHT, &next, sizeof next, NULL, 0, &got, NULL);
}

/* ---- power mode: the slider of Windows' own settings */

static const struct {
	const char *name;
	GUID id;
} MODES[] = {
	{"low-power", {0x961cc777, 0x2547, 0x4f9d, {0x81, 0x74, 0x7d, 0x86, 0x18, 0x1b, 0x8a, 0x7a}}},
	{"balanced", {0, 0, 0, {0}}},
	{"performance", {0xded574b5, 0x45a0, 0x4f42, {0x87, 0x37, 0x46, 0x34, 0x5c, 0x09, 0xc2, 0x38}}},
};

/* Microsoft does not document these two, so they may be gone one day. */
static FARPROC power_call(const char *name) {
	HMODULE lib = LoadLibraryW(L"powrprof.dll");
	return lib ? GetProcAddress(lib, name) : NULL;
}

static void tell_power(void) {
	DWORD(WINAPI * get)(GUID *) = (DWORD(WINAPI *)(GUID *))(void *)power_call("PowerGetEffectiveOverlayScheme");
	GUID now;
	int i;
	if (!get || !power_call("PowerSetActiveOverlayScheme") || get(&now) != 0)
		return;
	for (i = 0; i < 3; i++)
		if (IsEqualGUID(&now, &MODES[i].id)) {
			printf("power %s\n", MODES[i].name);
			return;
		}
	printf("power custom\n");
}

static int set_power(const char *to) {
	DWORD(WINAPI * set)(GUID) = (DWORD(WINAPI *)(GUID))(void *)power_call("PowerSetActiveOverlayScheme");
	int i;
	for (i = 0; set && i < 3; i++)
		if (!strcmp(to, MODES[i].name))
			return set(MODES[i].id) != 0;
	return 1;
}

/* ---- battery */

static void tell_battery(void) {
	SYSTEM_POWER_STATUS s;
	/* 128: there is none. 255: nobody knows. */
	if (!GetSystemPowerStatus(&s) || s.BatteryFlag == 255 || (s.BatteryFlag & 128) || s.BatteryLifePercent > 100)
		return;
	printf("battery %d %s %ld\n", s.BatteryLifePercent, s.ACLineStatus != 1 ? "used" : s.BatteryFlag & 8 ? "charging" : "plugged",
		s.BatteryLifeTime == (DWORD)-1 ? -1L : (long)(s.BatteryLifeTime / 60));
}

/* ---- sleep */

/* 0 for none, 1 as computers did it before, 2 as handhelds and most laptops do
 * it now: those go to sleep when their screen is turned off. */
static int sleeps(void) {
	SYSTEM_POWER_CAPABILITIES c;
	if (!GetPwrCapabilities(&c))
		return 0;
	/* Microsoft calls this one AoAc, this compiler's library does not know it. */
	return c.spare2[2] ? 2 : c.SystemS1 || c.SystemS2 || c.SystemS3 ? 1 : 0;
}

static int go_to_sleep(void) {
	HANDLE t;
	TOKEN_PRIVILEGES p;
	if (sleeps() == 2) {
		PostMessageW(HWND_BROADCAST, WM_SYSCOMMAND, SC_MONITORPOWER, 2);
		return 0;
	}
	if (OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &t)) {
		p.PrivilegeCount = 1;
		p.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;
		if (LookupPrivilegeValueW(NULL, L"SeShutdownPrivilege", &p.Privileges[0].Luid))
			AdjustTokenPrivileges(t, FALSE, &p, 0, NULL, NULL);
		CloseHandle(t);
	}
	return !SetSuspendState(FALSE, FALSE, FALSE);
}

/* ---- the shortcut, and the extra buttons of handhelds */

/* What each handheld sends is known from InputPlumber's drivers and from
 * Handheld Companion. Windows gives us a copy of it: whatever else listens,
 * such as the maker's own software, gets it too. */
#define ASUS 0x0b05
#define LENOVO 0x17ef
#define QIHENG 0x1a86 /* made the controls of the Legion Go S */
#define SHORTCUT 1

enum { NONE = 0, LEFT = 1, RIGHT = 2 };

static int is_ours(DWORD vendor, DWORD product) {
	switch (vendor) {
	case ASUS: return product == 0x1abe || product == 0x1b4c;
	case LENOVO: return (product >= 0x6182 && product <= 0x6185) || (product >= 0x61eb && product <= 0x61ee);
	case QIHENG: return product == 0xe310 || product == 0xe311;
	}
	return 0;
}

/* `b`: a report, with its number first, which is 0 where it has none. */
static int buttons_in(DWORD vendor, const BYTE *b, DWORD size) {
	if (vendor == ASUS && size > 1 && b[0] == 0x5a)
		return b[1] == 0xa6 ? LEFT : b[1] == 0x38 || b[1] == 0x93 ? RIGHT : NONE;
	if (vendor == LENOVO && size > 18 && b[0] == 0x04)
		return (b[18] & 0x80 ? LEFT : 0) | (b[18] & 0x40 ? RIGHT : 0);
	if (vendor == QIHENG && size == 33 && b[0] == 0)
		return (b[1] & 0x01 ? LEFT : 0) | (b[1] & 0x02 ? RIGHT : 0);
	return -1;
}

static struct {
	HANDLE device;
	DWORD vendor;
	int down;
} known[16];
static int known_count;

/* Asks for the reports of what is plugged in now. */
static void look_for_buttons(HWND window) {
	RAWINPUTDEVICELIST all[128];
	UINT n = 128, i;
	int j;
	n = GetRawInputDeviceList(all, &n, sizeof all[0]);
	if (n == (UINT)-1)
		return;
	for (i = 0; i < n; i++) {
		RID_DEVICE_INFO info;
		RAWINPUTDEVICE ask;
		UINT size = info.cbSize = sizeof info;
		if (all[i].dwType != RIM_TYPEHID || GetRawInputDeviceInfoW(all[i].hDevice, RIDI_DEVICEINFO, &info, &size) == (UINT)-1)
			continue;
		if (!is_ours(info.hid.dwVendorId, info.hid.dwProductId) || info.hid.usUsagePage < 0xff00)
			continue;
		for (j = 0; j < known_count && known[j].device != all[i].hDevice; j++)
			;
		if (j < known_count)
			continue;
		if (known_count == 16)
			known_count = 0;
		known[known_count].device = all[i].hDevice;
		known[known_count].vendor = info.hid.dwVendorId;
		known[known_count++].down = 0;
		ask.usUsagePage = info.hid.usUsagePage;
		ask.usUsage = info.hid.usUsage;
		ask.dwFlags = RIDEV_INPUTSINK;
		ask.hwndTarget = window;
		if (RegisterRawInputDevices(&ask, 1, sizeof ask))
			printf("device %04lx:%04lx\n", info.hid.dwVendorId, info.hid.dwProductId);
	}
}

/* The desktop or the taskbar. Asked to close, Windows offers to shut down. A
 * folder is explorer.exe as well, but a window like any other. */
static int is_desktop(HWND w) {
	static const char *const ITS[] = {"Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd"};
	char name[64] = "";
	unsigned i;
	if (!w || w == GetShellWindow() || w == GetDesktopWindow())
		return 1;
	GetClassNameA(w, name, sizeof name);
	for (i = 0; i < sizeof ITS / sizeof ITS[0]; i++)
		if (!strcmp(name, ITS[i]))
			return 1;
	return 0;
}

/* The window in front, so that it can be closed later. First its title, or
 * the name of its program, so that the player can be asked about it. 0 and no
 * name for the desktop. */
static unsigned long long in_front(void) {
	HWND w = GetForegroundWindow();
	WCHAR title[128] = L"", path[MAX_PATH * 2] = L"", *name = title, *c;
	char out[sizeof title / sizeof title[0] * 3];
	if (is_desktop(w)) {
		printf("title \n");
		return 0;
	}
	if (!GetWindowTextW(w, title, sizeof title / sizeof title[0])) {
		DWORD id = 0, size = sizeof path / sizeof path[0];
		HANDLE p;
		GetWindowThreadProcessId(w, &id);
		p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, id);
		if (p) {
			if (QueryFullProcessImageNameW(p, 0, path, &size)) {
				name = wcsrchr(path, L'\\') ? wcsrchr(path, L'\\') + 1 : path;
				if ((c = wcsrchr(name, L'.')))
					*c = 0;
			}
			CloseHandle(p);
		}
	}
	for (c = name; *c; c++)
		if (*c < L' ')
			*c = L' ';
	if (!WideCharToMultiByte(CP_UTF8, 0, name, -1, out, sizeof out, NULL, NULL))
		*out = 0;
	printf("title %s\n", out);
	return (unsigned long long)(UINT_PTR)w;
}

static void pressed(const char *which) {
	/* Or Windows does not let our panel come to the front. */
	AllowSetForegroundWindow(ASFW_ANY);
	printf("%s %llu\n", which, in_front());
}

static void read_buttons(HRAWINPUT from) {
	static union {
		RAWINPUT in;
		BYTE room[4096];
	} r;
	UINT size = sizeof r;
	DWORD i;
	int j;
	if (GetRawInputData(from, RID_INPUT, &r, &size, sizeof(RAWINPUTHEADER)) == (UINT)-1 || r.in.header.dwType != RIM_TYPEHID)
		return;
	for (j = 0; j < known_count && known[j].device != r.in.header.hDevice; j++)
		;
	if (j == known_count)
		return;
	for (i = 0; i < r.in.data.hid.dwCount; i++) {
		int now = buttons_in(known[j].vendor, r.in.data.hid.bRawData + i * r.in.data.hid.dwSizeHid, r.in.data.hid.dwSizeHid);
		if (now < 0)
			continue;
		if (now & ~known[j].down & LEFT)
			pressed("left");
		if (now & ~known[j].down & RIGHT)
			pressed("right");
		known[j].down = now;
	}
}

/* ---- buttons that are held on a controller */

/* The Xbox button is only in a call Microsoft does not document, so it may be
 * gone one day. Then the plain one still has View and Menu. */
#define VIEW_AND_MENU 0x0030
#define GUIDE 0x0400
#define LONG_ENOUGH 600 /* as PanelHold.LONG */
#define EVERY 50
#define BUTTONS_TIMER 2

struct pad_state {
	DWORD packet;
	WORD buttons;
	BYTE rest[14]; /* 10 that are known, and some the other call adds */
};

struct pad_about {
	BYTE known[20];
	WORD vendor, product, version, unused;
	DWORD unknown;
};

static DWORD(WINAPI *pad_now)(DWORD, struct pad_state *);
static DWORD(WINAPI *pad_is)(DWORD, DWORD, DWORD, struct pad_about *);
static struct {
	int there, own, told;
	WORD down, vendor, product;
	ULONGLONG since;
} pads[4];

static void look_for_pads(HWND window) {
	static int asked;
	int i, any = 0;
	if (!asked) {
		HMODULE lib = LoadLibraryW(L"xinput1_4.dll");
		asked = 1;
		if (lib) {
			pad_now = (DWORD(WINAPI *)(DWORD, struct pad_state *))(void *)GetProcAddress(lib, (LPCSTR)100);
			if (!pad_now)
				pad_now = (DWORD(WINAPI *)(DWORD, struct pad_state *))(void *)GetProcAddress(lib, "XInputGetState");
			pad_is = (DWORD(WINAPI *)(DWORD, DWORD, DWORD, struct pad_about *))(void *)GetProcAddress(lib, (LPCSTR)108);
		}
	}
	if (!pad_now)
		return;
	for (i = 0; i < 4; i++) {
		struct pad_state s = {0};
		struct pad_about a = {0};
		int there = pad_now((DWORD)i, &s) == ERROR_SUCCESS;
		if (there && !pads[i].there) {
			int known = pad_is && pad_is(1, (DWORD)i, 0, &a) == ERROR_SUCCESS;
			pads[i].own = known && (a.vendor == ASUS || a.vendor == LENOVO || a.vendor == QIHENG);
			pads[i].down = 0;
			pads[i].vendor = a.vendor;
			pads[i].product = a.product;
			printf("controller %d %04x:%04x\n", i, a.vendor, a.product);
		}
		pads[i].there = there;
		any |= there;
	}
	/* Asking for one that is not there takes long, so only every few seconds. */
	if (any)
		SetTimer(window, BUTTONS_TIMER, EVERY, NULL);
	else
		KillTimer(window, BUTTONS_TIMER);
}

/* Windows lets a program take the front only if it had the last input. A key
 * that nothing uses makes that us, and then Uchii may. */
static void may_take_front(void) {
	INPUT k[2] = {{0}, {0}};
	k[0].type = k[1].type = INPUT_KEYBOARD;
	k[0].ki.wVk = k[1].ki.wVk = 0xe8;
	k[1].ki.dwFlags = KEYEVENTF_KEYUP;
	SendInput(2, k, sizeof k[0]);
	AllowSetForegroundWindow(ASFW_ANY);
}

static void read_pads(void) {
	int i;
	for (i = 0; i < 4; i++) {
		struct pad_state s = {0};
		if (!pads[i].there)
			continue;
		if (pad_now((DWORD)i, &s) != ERROR_SUCCESS) {
			pads[i].there = 0;
			continue;
		}
		if (s.buttons != pads[i].down) {
			pads[i].down = s.buttons;
			pads[i].since = GetTickCount64();
			pads[i].told = 0;
		}
		/* Only these, as the Xbox button with another one is Steam's. */
		if ((s.buttons == VIEW_AND_MENU || s.buttons == GUIDE) && !pads[i].told && GetTickCount64() - pads[i].since >= LONG_ENOUGH) {
			pads[i].told = 1;
			may_take_front();
			printf("held %s %s %llu %04x:%04x\n", s.buttons == GUIDE ? "guide" : "both", pads[i].own ? "own" : "other", in_front(), pads[i].vendor, pads[i].product);
		}
	}
}

static LRESULT CALLBACK hear(HWND w, UINT what, WPARAM a, LPARAM b) {
	if (what == WM_HOTKEY)
		pressed("shortcut");
	else if (what == WM_INPUT)
		read_buttons((HRAWINPUT)b);
	else if (what == WM_TIMER && a == BUTTONS_TIMER)
		read_pads();
	else if (what == WM_TIMER) {
		look_for_buttons(w);
		look_for_pads(w);
	}
	return DefWindowProcW(w, what, a, b);
}

static int listen_for(DWORD parent) {
	HANDLE uchii = OpenProcess(SYNCHRONIZE, FALSE, parent);
	WNDCLASSW c = {0};
	HWND w;
	MSG m;
	if (!uchii)
		return 1;
	setvbuf(stdout, NULL, _IONBF, 0);
	c.lpfnWndProc = hear;
	c.hInstance = GetModuleHandleW(NULL);
	c.lpszClassName = L"UchiiButtons";
	RegisterClassW(&c);
	w = CreateWindowExW(0, c.lpszClassName, L"", 0, 0, 0, 0, 0, NULL, NULL, c.hInstance, NULL);
	printf("shortcut %s\n", RegisterHotKey(w, SHORTCUT, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, VK_F1) ? "ready" : "taken");
	look_for_buttons(w);
	look_for_pads(w);
	SetTimer(w, 1, 3000, NULL);
	while (MsgWaitForMultipleObjects(1, &uchii, FALSE, INFINITE, QS_ALLINPUT) != WAIT_OBJECT_0)
		while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE))
			DispatchMessageW(&m);
	return 0;
}

/* ---- ending a game */

/* Stores and Windows itself have to stay. */
static int may_end(HANDLE process) {
	static const char *const STAY[] = {"explorer.exe", "steam.exe", "steamwebhelper.exe", "epicgameslauncher.exe", "xboxpcapp.exe", "applicationframehost.exe", "uchii.exe"};
	char path[MAX_PATH * 2];
	DWORD size = sizeof path;
	const char *name;
	unsigned i;
	if (!QueryFullProcessImageNameA(process, 0, path, &size))
		return 0;
	name = strrchr(path, '\\') ? strrchr(path, '\\') + 1 : path;
	for (i = 0; i < sizeof STAY / sizeof STAY[0]; i++)
		if (!_stricmp(name, STAY[i]))
			return 0;
	return 1;
}

/* Asks it first, so that it can save. */
static int close_game(HWND w) {
	DWORD id = 0;
	HANDLE p;
	int out = 1;
	if (is_desktop(w)) {
		printf("nothing to close\n");
		return 0;
	}
	GetWindowThreadProcessId(w, &id);
	p = OpenProcess(SYNCHRONIZE | PROCESS_TERMINATE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, id);
	if (!p) {
		/* One with more rights than we have can still be asked. */
		printf("asked only\n");
		return !PostMessageW(w, WM_CLOSE, 0, 0);
	}
	/* A store's app sits in a window of Windows', which can be asked too. */
	PostMessageW(w, WM_CLOSE, 0, 0);
	if (!may_end(p))
		printf("asked only\n"), out = 0;
	else if (WaitForSingleObject(p, 6000) == WAIT_OBJECT_0)
		printf("ended by itself\n"), out = 0;
	else if (TerminateProcess(p, 1))
		printf("was ended\n"), out = 0;
	CloseHandle(p);
	return out;
}

/* ---- keys for an emulator */

/* `id` or something it started. */
static int is_part_of(DWORD one, DWORD id) {
	HANDLE all = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
	int steps, found = one == id;
	for (steps = 0; !found && one && steps < 8; steps++) {
		PROCESSENTRY32W p;
		DWORD parent = 0;
		p.dwSize = sizeof p;
		if (Process32FirstW(all, &p))
			do
				if (p.th32ProcessID == one)
					parent = p.th32ParentProcessID;
			while (Process32NextW(all, &p));
		one = parent;
		found = one == id;
	}
	CloseHandle(all);
	return found;
}

static int has_window(DWORD id, HWND w) {
	DWORD its = 0;
	GetWindowThreadProcessId(w, &its);
	return its && is_part_of(its, id);
}

static int is_in_front(DWORD id) {
	return has_window(id, GetForegroundWindow());
}

static BOOL CALLBACK bring(HWND w, LPARAM id) {
	DWORD its = 0;
	GetWindowThreadProcessId(w, &its);
	if (!IsWindowVisible(w) || GetWindow(w, GW_OWNER) || !is_part_of(its, (DWORD)id))
		return TRUE;
	if (IsIconic(w))
		ShowWindow(w, SW_RESTORE);
	SetForegroundWindow(w);
	return FALSE;
}

/* A key must never reach another program, so it has to be in front. Right
 * after our panel closed that takes a moment. */
static int press_keys(DWORD id, int count, char **codes) {
	INPUT k = {0};
	int i, down = 0, good = 1;
	for (i = 0; i < 40 && !is_in_front(id); i++) {
		if (i >= 10 && i % 10 == 0)
			EnumWindows(bring, (LPARAM)id);
		Sleep(50);
	}
	if (!is_in_front(id)) {
		printf("not in front\n");
		return 1;
	}
	if (i)
		Sleep(150);
	k.type = INPUT_KEYBOARD;
	/* One after the other, and back in the other order, see XWindows.press. */
	k.ki.dwFlags = KEYEVENTF_SCANCODE;
	while (good && down < count) {
		k.ki.wScan = (WORD)atoi(codes[down]);
		/* Something else may have come to the front since the last one. */
		good = is_in_front(id) && SendInput(1, &k, sizeof k) == 1;
		if (good) {
			down++;
			Sleep(100);
		}
	}
	/* What is down always comes up again. */
	k.ki.dwFlags |= KEYEVENTF_KEYUP;
	while (down > 0) {
		k.ki.wScan = (WORD)atoi(codes[--down]);
		good &= SendInput(1, &k, sizeof k) == 1;
		Sleep(100);
	}
	printf(good ? "pressed\n" : "not pressed\n");
	return !good;
}

/* ---- files */

/* The name comes from the line as Windows has it: `said` loses letters. */
static int set_time(const char *when) {
	int n = 0;
	LPWSTR *all = CommandLineToArgvW(GetCommandLineW(), &n);
	ULONGLONG t = (strtoull(when, NULL, 10) + 11644473600ULL) * 10000000ULL;
	FILETIME at = {(DWORD)t, (DWORD)(t >> 32)};
	HANDLE f = all && n > 3 ? CreateFileW(all[3], FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL) : INVALID_HANDLE_VALUE;
	int good = f != INVALID_HANDLE_VALUE && SetFileTime(f, NULL, NULL, &at);
	if (f != INVALID_HANDLE_VALUE)
		CloseHandle(f);
	return !good;
}

/* Waits until all of these files are on the drive. */
static int flush(void) {
	int n = 0, i, good = 1;
	LPWSTR *all = CommandLineToArgvW(GetCommandLineW(), &n);
	for (i = 2; all && i < n; i++) {
		HANDLE f = CreateFileW(all[i], GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL);
		if (f == INVALID_HANDLE_VALUE) {
			good = 0;
			continue;
		}
		good = FlushFileBuffers(f) && good;
		CloseHandle(f);
	}
	return !(all && good);
}

/* ---- a question of an emulator */

struct shown {
	DWORD id;
	int all, held;
	HWND open[16];
	int asks;
};

static BOOL CALLBACK look_at(HWND w, LPARAM to) {
	struct shown *s = (struct shown *)to;
	DWORD id = 0;
	GetWindowThreadProcessId(w, &id);
	if (id != s->id || !IsWindowVisible(w))
		return TRUE;
	s->all++;
	/* A question holds the window it is about until it is answered. */
	if (!IsWindowEnabled(w))
		s->held++;
	else if (s->asks < 16)
		s->open[s->asks++] = w;
	return TRUE;
}

static int windows_of(DWORD id, int say_no) {
	struct shown s = {0};
	int i;
	s.id = id;
	EnumWindows(look_at, (LPARAM)&s);
	printf("windows %d\n", s.all);
	/* Never the game itself: it would close. */
	for (i = 0; say_no && s.held && i < s.asks; i++)
		if (GetWindow(s.open[i], GW_OWNER))
			PostMessageW(s.open[i], WM_CLOSE, 0, 0);
	return 0;
}

int main(int count, char **said) {
	const char *what = count > 1 ? said[1] : "";
	if (!strcmp(what, "status")) {
		tell_battery();
		tell_volume();
		tell_brightness();
		tell_power();
		if (sleeps())
			printf("sleep\n");
		return 0;
	}
	/* Asked for every few seconds, so without the rest. */
	if (!strcmp(what, "battery")) {
		tell_battery();
		return 0;
	}
	if (!strcmp(what, "sleep"))
		return go_to_sleep();
	if (count < 3)
		return 2;
	if (!strcmp(what, "listen"))
		return listen_for(strtoul(said[2], NULL, 10));
	if (!strcmp(what, "close"))
		return close_game((HWND)(UINT_PTR)strtoull(said[2], NULL, 10));
	if (!strcmp(what, "front")) {
		DWORD id = strtoul(said[2], NULL, 10);
		printf((count > 3 ? has_window(id, (HWND)(UINT_PTR)strtoull(said[3], NULL, 10)) : is_in_front(id)) ? "yes\n" : "no\n");
		return 0;
	}
	if (!strcmp(what, "keys") && count > 3)
		return press_keys(strtoul(said[2], NULL, 10), count - 3, said + 3);
	if (!strcmp(what, "time"))
		return set_time(said[2]);
	if (!strcmp(what, "flush"))
		return flush();
	if (!strcmp(what, "windows") || !strcmp(what, "no"))
		return windows_of(strtoul(said[2], NULL, 10), *what == 'n');
	if (!strcmp(what, "volume"))
		return set_volume((float)atof(said[2]));
	if (!strcmp(what, "brightness"))
		return set_brightness(atoi(said[2]));
	if (!strcmp(what, "power"))
		return set_power(said[2]);
	return 2;
}

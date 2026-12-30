/* What Uchii asks Windows itself for, as Godot has no way to: volume,
 * brightness, power mode, battery and sleep. One call for each thing, and
 * nothing stays running. SystemControl and SystemStatus read what it prints.
 *
 * uchii-helper status              one line for each thing this computer has
 * uchii-helper volume 0.55         also ends a mute
 * uchii-helper brightness 40       in percent
 * uchii-helper power balanced      low-power, balanced or performance
 * uchii-helper sleep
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
	printf("battery %d %s %ld\n", s.BatteryLifePercent, s.ACLineStatus == 1 ? "plugged" : "used",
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
	if (!strcmp(what, "sleep"))
		return go_to_sleep();
	if (count < 3)
		return 2;
	if (!strcmp(what, "volume"))
		return set_volume((float)atof(said[2]));
	if (!strcmp(what, "brightness"))
		return set_brightness(atoi(said[2]));
	if (!strcmp(what, "power"))
		return set_power(said[2]);
	return 2;
}

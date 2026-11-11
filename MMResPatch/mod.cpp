// Main mod related code goes here
#include "pch.h"
#include "d3d11.h"
#include "d3d11_1.h"
#include "detours.h"
#include "Helpers.h"
#include <cstdio>
#include <vector>
#include <toml.hpp>

toml::v3::table config;

int* refWidth = (int*)0x140C0CBD4;
int* refHeight = (int*)0x140C0CBD8;
int* refWidth2 = (int*)0x140C0CBE8;
int* refHeight2 = (int*)0x140C0CBEC;

int* shadowWidth = (int*)0x140C18DC0;
int* shadowHeight = (int*)0x140C18DC4;
int* shadowWidth2 = (int*)0x140C18DFC;
int* shadowHeight2 = (int*)0x140C18E00;
int* shadowWidth3 = (int*)0x140C18E10;
int* shadowHeight3 = (int*)0x140C18E14;

// perhaps overkill, but when i omitted a few values i noticed that
// it would set the viewport incorrectly, or use the original 512x512 size for downsampling
// i can only assume then that, for some reason in MM+, each stage is set up manually, instead of procedurally downsampling?
int* shadowReduceWidth = (int*)0x140C18D34;
int* shadowReduceHeight = (int*)0x140C18D38;
int* shadowReduceWidth2 = (int*)0x140C18D48;
int* shadowReduceHeight2 = (int*)0x140C18D4C;
int* shadowReduceWidth3 = (int*)0x140C18DAC;
int* shadowReduceHeight3 = (int*)0x140C18DB0;
int* shadowReduceWidth4 = (int*)0x140C18DD4;
int* shadowReduceHeight4 = (int*)0x140C18DD8;
int* shadowReduceWidth5 = (int*)0x140C18DE8;
int* shadowReduceHeight5 = (int*)0x140C18DEC;
int* shadowReduceWidth6 = (int*)0x140C18E24;
int* shadowReduceHeight6 = (int*)0x140C18E28;
int* shadowReduceWidth7 = (int*)0x140C18E38;
int* shadowReduceHeight7 = (int*)0x140C18E3C;
int* shadowReduceWidth8 = (int*)0x140C18E4C;
int* shadowReduceHeight8 = (int*)0x140C18E50;

int* sssMaybeWidth = (int*)0x140BF7C60;
int* sssMaybeHeight = (int*)0x140BF7C64;

int* sssWidth = (int*)0x140C199C0;
int* sssHeight = (int*)0x140C199C4;
int* sssReduceWidth = (int*)0x140C199D0;
int* sssReduceHeight = (int*)0x140C199D4;
int* sssReduceWidth2 = (int*)0x140C199E0;
int* sssReduceHeight2 = (int*)0x140C199E4;
int* sssReduceWidth3 = (int*)0x140C199F0;
int* sssReduceHeight3 = (int*)0x140C199F4;

std::vector<ID3DUserDefinedAnnotation*> perfAnnotations;

const LPCWSTR sss_pass_name = L"pass_ss_sss";
const LPCWSTR reflectPassName = L"reflect";

bool inSSSPass = false;

int loadSSSWidth;
int loadSSSHeight;

int loadRefWidth;
int loadRefHeight;

int loadShadowWidth;
int loadShadowHeight;




VTABLE_HOOK(HRESULT, STDMETHODCALLTYPE, ID3DUserDefinedAnnotation, BeginEvent, LPCWSTR Name) {
	int result = lstrcmpW(Name, sss_pass_name);
	if (result == 0) {
		inSSSPass = true;
		//printf("Begin SSS Pass\n");
	}
	else {
		result = lstrcmpW(Name, reflectPassName);
		if (result != 0) {
			// expect reflect inside sss for XHD song pack.
			inSSSPass = false;
		}
		//printf("End SSS Pass\n");
	}
	return originalID3DUserDefinedAnnotationBeginEvent(This, Name);
}

VTABLE_HOOK(HRESULT, STDMETHODCALLTYPE, ID3D11DeviceContext, QueryInterface, const IID &riid, void** ppvObject) {
	HRESULT hr = originalID3D11DeviceContextQueryInterface(This, riid, ppvObject);
	if (riid == __uuidof(ID3DUserDefinedAnnotation)) {
		//printf("QueryInterface for ID3DUserDefinedAnnotation\n");
		if (SUCCEEDED(hr)) {
			INSTALL_VTABLE_HOOK(ID3DUserDefinedAnnotation, (ID3DUserDefinedAnnotation*)*ppvObject, BeginEvent, 3);
			perfAnnotations.push_back((ID3DUserDefinedAnnotation*)*ppvObject);
		}
	}
	return hr;
}

VTABLE_HOOK(HRESULT, STDMETHODCALLTYPE, ID3D11DeviceContext, RSSetViewports, UINT NumViewports, const D3D11_VIEWPORT* pViewports) {
	if (inSSSPass) {
		D3D11_VIEWPORT vp = pViewports[0];
		//printf("[RSSetViewports ( SSS DRAW )] --> Width, Height: %f, %f", vp.Width, vp.Height);
		if (vp.Width == 640 && vp.Height == 360) {
			vp.Width = loadSSSWidth;
			vp.Height = loadSSSHeight;
		}
		else if (vp.Width == 320 && vp.Height == 180) {
			vp.Width = loadSSSWidth / 2;
			vp.Height = loadSSSHeight / 2;
		}
		return originalID3D11DeviceContextRSSetViewports(This, 1, &vp);
	}
	return originalID3D11DeviceContextRSSetViewports(This, NumViewports, pViewports);
}

extern "C" void __declspec(dllexport) D3DInit(IDXGISwapChain* swapChain, ID3D11Device* device, ID3D11DeviceContext* deviceContext) {
	INSTALL_VTABLE_HOOK(ID3D11DeviceContext, deviceContext, QueryInterface, 0);
	INSTALL_VTABLE_HOOK(ID3D11DeviceContext, deviceContext, RSSetViewports, 44);
}


extern "C" void __declspec(dllexport) Init() {
	DWORD oldProtect;

	config = toml::parse_file("config.toml");

	loadRefWidth = config["reflect_width"].value_or<int>(512);
	loadRefHeight = config["reflect_height"].value_or<int>(256);

	loadShadowWidth = config["shadow_width"].value_or<int>(2048);
	loadShadowHeight = config["shadow_height"].value_or<int>(2048);

	loadSSSWidth = config["sss_width"].value_or<int>(640);
	loadSSSHeight = config["sss_height"].value_or<int>(360);

	bool ssaa = config["ssaa_support"].value_or<bool>(false);

	if (ssaa) {
		loadSSSWidth *= 2;
		loadSSSHeight *= 2;
	}

	VirtualProtect(refWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*refWidth = loadRefWidth;
	*refHeight = loadRefHeight;
	VirtualProtect(refWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(refWidth2, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*refWidth2 = loadRefWidth;
	*refHeight2 = loadRefHeight;
	VirtualProtect(refWidth2, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowWidth = loadShadowWidth;
	*shadowHeight = loadShadowHeight;
	VirtualProtect(shadowWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowWidth2, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowWidth2 = loadShadowWidth;
	*shadowHeight2 = loadShadowHeight;
	VirtualProtect(shadowWidth2, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowWidth3, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowWidth3 = loadShadowWidth;
	*shadowHeight3 = loadShadowHeight;
	VirtualProtect(shadowWidth3, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth = loadShadowHeight / 2;
	*shadowReduceHeight = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth2, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth2 = loadShadowHeight / 2;
	*shadowReduceHeight2 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth2, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth3, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth3 = loadShadowHeight / 2;
	*shadowReduceHeight3 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth3, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth4, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth4 = loadShadowHeight / 2;
	*shadowReduceHeight4 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth4, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth5, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth5 = loadShadowHeight / 2;
	*shadowReduceHeight5 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth5, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth6, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth6 = loadShadowHeight / 2;
	*shadowReduceHeight6 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth6, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth7, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth7 = loadShadowHeight / 2;
	*shadowReduceHeight7 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth7, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(shadowReduceWidth8, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*shadowReduceWidth8 = loadShadowHeight / 2;
	*shadowReduceHeight8 = loadShadowHeight / 2;
	VirtualProtect(shadowReduceWidth8, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(sssMaybeWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*sssMaybeWidth = loadSSSWidth;
	*sssMaybeHeight = loadSSSHeight;
	VirtualProtect(sssMaybeWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(sssWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*sssWidth = loadSSSWidth;
	*sssHeight = loadSSSHeight;
	VirtualProtect(sssWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(sssReduceWidth, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*sssReduceWidth = loadSSSWidth / 2;
	*sssReduceHeight = loadSSSHeight / 2;
	VirtualProtect(sssReduceWidth, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(sssReduceWidth2, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*sssReduceWidth2 = loadSSSWidth / 2;
	*sssReduceHeight2 = loadSSSHeight / 2;
	VirtualProtect(sssReduceWidth2, sizeof(int) * 2, oldProtect, &oldProtect);
	VirtualProtect(sssReduceWidth3, sizeof(int) * 2, PAGE_EXECUTE_READWRITE, &oldProtect);
	*sssReduceWidth3 = loadSSSWidth / 2;
	*sssReduceHeight3 = loadSSSHeight / 2;
	VirtualProtect(sssReduceWidth3, sizeof(int) * 2, oldProtect, &oldProtect);
	//printf("Width, Height: %d, %d", *refWidth, *refHeight);
}
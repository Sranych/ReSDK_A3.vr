// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include <..\..\host\engine.hpp>
#include <..\ClientRpc\clientRpc.hpp>
#include <..\Rendering\PostProcessing\postprocessing.h>

namespace(ExplosiveEffects,explosivefx_)

if !isNullVar(explosivefx_unload) then {call explosivefx_unload};

// Интенсивность оглушения доступна ReVoice для настройки фильтра низких частот.
decl(float) explosivefx_hearingIntensity = 0;
decl(float) explosivefx_hearingBase = 0;
decl(float) explosivefx_hearingStart = 0;
decl(float) explosivefx_hearingEnd = 0;
decl(string) explosivefx_tinnitusHandle = "0";
decl(float) explosivefx_hearingSteadyDuration = 6;
decl(float) explosivefx_hearingFadeDuration = 4;
decl(float) explosivefx_hearingDuration = explosivefx_hearingSteadyDuration + explosivefx_hearingFadeDuration;
decl(float) explosivefx_tinnitusVolume = 1;

#ifdef DEBUG_EXPLOSIONS
decl(any[]) explosivefx_debugExplosions = [];
#endif

#include "ExplosiveEffects_functions.sqf"
call explosivefx_cleanupLegacyVisualState;
#ifdef DEBUG_EXPLOSIONS
#include "ExplosiveEffects_debug.sqf"
#endif

decl(int) explosivefx_updateHandle = startUpdate(explosivefx_update,0.1);

decl(int) explosivefx_concussionRpcHandle = rpcAdd("explosive_concussion",explosivefx_onExplosion);
#ifdef DEBUG_EXPLOSIONS
decl(int) explosivefx_debugRpcHandle = rpcAdd("explosive_debug",explosivefx_onDebugExplosion);
#endif

decl(void())
// Прежняя версия модуля снимает свои подписки даже после изменения флага отладки.
explosivefx_unload = {
	stopUpdate(explosivefx_updateHandle);
	rpcRemove("explosive_concussion",explosivefx_concussionRpcHandle);
	call explosivefx_resetHearingEffect;
	#ifdef DEBUG_EXPLOSIONS
	rpcRemove("explosive_debug",explosivefx_debugRpcHandle);
	removeMissionEventHandler ["Draw3D",explosivefx_debugDrawHandle];
	explosivefx_debugRpcHandle = nil;
	explosivefx_debugDrawHandle = nil;
	explosivefx_debugExplosions = nil;
	explosivefx_debugRing = nil;
	#endif
};

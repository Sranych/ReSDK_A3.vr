// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

// Совместимость с горячей перезагрузкой после старых версий с экранными эффектами.
// При обычном запуске клиента этого состояния нет.
explosivefx_cleanupLegacyVisualState = {
	if !isNullVar(grenadefx_updateHandle) then {
		stopUpdate(grenadefx_updateHandle);
		grenadefx_updateHandle = nil;
	};
	if (!isNullVar(grenadefx_tinnitusHandle) && {grenadefx_tinnitusHandle != "0"}) then {
		grenadefx_tinnitusHandle call vs_audio_stopSound;
		grenadefx_tinnitusHandle = "0";
	};
	if !isNullVar(grenadefx_debugObjects) then {
		{deleteVehicle _x} forEach grenadefx_debugObjects;
		grenadefx_debugObjects resize 0;
	};
	if (!isNullVar(grenadefx_darkAdaptationOverlay) && {!isNullReference(grenadefx_darkAdaptationOverlay)}) then {
		[grenadefx_darkAdaptationOverlay] call deleteWidget;
	};
	private _obsoleteAfterimage = getPPVar("grenade_afterimage");
	if !isNullVar(_obsoleteAfterimage) then {
		_obsoleteAfterimage ppEffectAdjust [0];
		_obsoleteAfterimage ppEffectCommit 0;
		_obsoleteAfterimage ppEffectEnable false;
	};
};

// Сбрасывает состояние оглушения и останавливает звон.
explosivefx_resetHearingEffect = {
	explosivefx_hearingIntensity = 0;
	explosivefx_hearingBase = 0;
	explosivefx_hearingStart = 0;
	explosivefx_hearingEnd = 0;
	if (explosivefx_tinnitusHandle != "0") then {
		explosivefx_tinnitusHandle call vs_audio_stopSound;
		explosivefx_tinnitusHandle = "0";
	};
};

// Вычисляет интенсивность оглушения на указанный момент.
explosivefx_getHearingIntensity = {
	params ["_now"];
	if (_now >= explosivefx_hearingEnd) exitWith {0};
	private _elapsed = _now - explosivefx_hearingStart;
	if (_elapsed <= explosivefx_hearingSteadyDuration) exitWith {
		explosivefx_hearingBase
	};
	explosivefx_hearingBase * linearConversion [
		explosivefx_hearingSteadyDuration,
		explosivefx_hearingDuration,
		_elapsed,
		1,
		0,
		true
	]
};

// Обновляет интенсивность оглушения и удаляет истёкшие отладочные снимки.
explosivefx_update = {
	#ifdef DEBUG_EXPLOSIONS
	call explosivefx_expireDebugExplosions;
	#endif
	private _now = tickTime;
	if (explosivefx_hearingEnd > 0) then {
		if (_now >= explosivefx_hearingEnd) then {
			call explosivefx_resetHearingEffect;
		} else {
			explosivefx_hearingIntensity = [_now] call explosivefx_getHearingIntensity;
		};
	};
};

// Перезапускает звон и сохраняет более сильное оглушение при повторном взрыве.
explosivefx_startHearingEffect = {
	params ["_intensity","_now"];
	private _remaining = [_now] call explosivefx_getHearingIntensity;
	explosivefx_hearingBase = _remaining max _intensity;
	explosivefx_hearingIntensity = explosivefx_hearingBase;
	explosivefx_hearingStart = _now;
	explosivefx_hearingEnd = _now + explosivefx_hearingDuration;

	if (explosivefx_tinnitusHandle != "0") then {
		explosivefx_tinnitusHandle call vs_audio_stopSound;
	};
	// Звон воспроизводится один раз на взрыв. Его длительность не зависит от расстояния.
	explosivefx_tinnitusHandle = [
		PATH_SOUND("effects\grenade_tinnitus"),
		1,
		0,
		clamp(explosivefx_tinnitusVolume * explosivefx_hearingBase,0,2),
		false,
		false
	] call vs_audio_playSound2d;
};

// Принимает от сервера интенсивность оглушения для локального игрока.
explosivefx_onExplosion = {
	params ["_origin","_intensity"];
	_intensity = clamp(_intensity,0,1);
	private _now = tickTime;
	[_intensity,_now] call explosivefx_startHearingEffect;
};

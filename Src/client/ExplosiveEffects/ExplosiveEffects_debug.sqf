// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

decl(any[]) explosivefx_debugRing = [];
for "_angle" from 0 to 345 step 15 do {
	explosivefx_debugRing pushBack [cos _angle,sin _angle];
};

// Маркер состоит из коротких отрезков, поэтому при очистке достаточно освободить массивы.
explosivefx_addDebugMark = {
	params ["_lines","_pos","_size","_color",["_cross",false]];
	private _u = ifcheck(_cross,vec3(_size,_size,0),vec3(_size,0,0));
	private _v = ifcheck(_cross,vec3(_size,-_size,0),vec3(0,_size,0));
	{
		_lines pushBack [_pos vectorDiff _x,_pos vectorAdd _x,_color];
	} forEach [_u,_v,[0,0,_size]];
};

// Собирает отладочные линии для одного взрыва по данным сервера.
explosivefx_onDebugExplosion = {
	if !(_this isEqualTypeArray [[],0,[],[]]) exitWith {};
	params ["_origin","_radius","_blastResults","_fragments"];
	private _positionType = [0,0,0];
	if !(_origin isEqualTypeArray _positionType) exitWith {};

	// Строим окружности и пунктир в ASL, чтобы перепады рельефа не меняли их форму.
	_origin = AGLToASL _origin;
	private _lines = [];
	private _ringColor = [0,0.65,1,1];
	private _blockedColor = [0.55,0.55,0.55,1];
	private _dashColor = [0.45,0.45,0.45,0.8];

	{
		_x params ["_u","_v"];
		private _points = explosivefx_debugRing apply {
			_x params ["_cos","_sin"];
			_origin vectorAdd ((_u vectorMultiply (_cos * _radius)) vectorAdd (_v vectorMultiply (_sin * _radius)))
		};
		private _count = count _points;
		{
			_lines pushBack [_x,_points select ((_forEachIndex + 1) mod _count),_ringColor];
		} forEach _points;
	} forEach [[[1,0,0],[0,1,0]],[[1,0,0],[0,0,1]],[[0,1,0],[0,0,1]]];
	[_lines,_origin,0.2,[1,1,1,1]] call explosivefx_addDebugMark;

	{
		// Пропускаем запись без координат, сохраняя остальные лучи снимка.
		if (isNullVar(_x) || {!(_x isEqualTypeArray [[],"",[]])}) then {continue};
		_x params ["_targetPos","_outcome","_blockerPos"];
		if !(_targetPos isEqualTypeArray _positionType) then {continue};
		_targetPos = AGLToASL _targetPos;
		if (_outcome == "blocked") then {
			if !(_blockerPos isEqualTypeArray _positionType) then {continue};
			_blockerPos = AGLToASL _blockerPos;
			_lines pushBack [_origin,_blockerPos,_blockedColor];
			[_lines,_blockerPos,0.14,_blockedColor,true] call explosivefx_addDebugMark;
			private _length = _blockerPos distance _targetPos;
			if (_length > 0) then {
				private _direction = vectorNormalized (_targetPos vectorDiff _blockerPos);
				private _dashStep = 0.3;
				private _dashCount = ceil (_length / _dashStep);
				for "_dashIndex" from 0 to (_dashCount - 1) do {
					private _offset = _dashIndex * _dashStep;
					private _start = _blockerPos vectorAdd (_direction vectorMultiply _offset);
					private _end = _blockerPos vectorAdd (_direction vectorMultiply ((_offset + 0.16) min _length));
					_lines pushBack [_start,_end,_dashColor];
				};
			};
		} else {
			private _color = switch (_outcome) do {
				case "damaged": {[1,0,0,1]};
				case "destroyed": {[0.75,0,1,1]};
				case "absorbed": {[0,0.8,0.2,1]};
				case "detonation": {[1,0.4,0,1]};
				default {[0.5,0.46,0.42,0.85]};
			};
			_lines pushBack [_origin,_targetPos,_color];
			[_lines,_targetPos,0.12,_color] call explosivefx_addDebugMark;
		};
	} forEach _blastResults;

	{
		if (isNullVar(_x) || {!(_x isEqualTypeArray [[],false])}) then {continue};
		_x params ["_endPos","_hit"];
		if !(_endPos isEqualTypeArray _positionType) then {continue};
		_endPos = AGLToASL _endPos;
		private _color = [0.5,0.5,0.5,0.4];
		if (_hit) then {_color = [1,0.85,0,1]};
		_lines pushBack [_origin,_endPos,_color];
		if (_hit) then {[_lines,_endPos,0.085,_color] call explosivefx_addDebugMark};
	} forEach _fragments;
	// drawLine3D принимает координаты AGL. Готовим параметры один раз при получении снимка.
	private _drawLines = [];
	{
		_x params ["_start","_end","_color"];
		_start = ASLToAGL _start;
		_end = ASLToAGL _end;
		if (_start isEqualTypeArray _positionType && {_end isEqualTypeArray _positionType}) then {
			_drawLines pushBack [_start,_end,_color,8];
		};
	} forEach _lines;
	explosivefx_debugExplosions pushBack [diag_tickTime + 15,_drawLines];
};

// У всех записей одинаковый срок показа, поэтому они истекают в порядке поступления.
explosivefx_expireDebugExplosions = {
	private _now = diag_tickTime;
	private _expired = explosivefx_debugExplosions findIf {(_x select 0) > _now};
	if (_expired == -1) exitWith {explosivefx_debugExplosions resize 0};
	if (_expired > 0) then {explosivefx_debugExplosions deleteRange [0,_expired]};
};

decl(int) explosivefx_debugDrawHandle = addMissionEventHandler ["Draw3D",{
	private _now = diag_tickTime;
	{
		_x params ["_expiresAt","_lines"];
		if (_expiresAt > _now) then {{drawLine3D _x} forEach _lines};
	} forEach explosivefx_debugExplosions;
}];

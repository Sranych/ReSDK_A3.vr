// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include <..\..\host\engine.hpp>
#include <..\Inventory\inventory.hpp>
#include <..\LightEngine\LightEngine.hpp>
#include <..\ClientRpc\clientRpc.hpp>

namespace(Traps,traps_)

/*
	Порядок работы:
		1. клиент во время подгрузки получает все известные ловушки (перед NOE загрузчиком)
		2. Когда создаётся объект он автоматически сверяется
		3. При добавлении новой ловушки вызывается событие syncTrap, второй параметр указывает видит ли клиент ловушку.
		
	Ремарки:
		- неактивные ловушки удаляются у всех клиентов из списка указателей.
		- у неактивных ловушек выключается освещение
		- при активации свет включается. После активации синхронизируются листы знающих клиентов.
		- если кто-то знал о ловушке вдалеке и она удалилась или отключилась, то
		при возврате ловушки не будет так как выгруженный свет будет удалять из памяти ловушку
		
	Метод ресинка должен вызываться только при авторизации клиента
*/
decl(set<string>)
traps_hashSet_pointers = hashSet_createEmpty();

//Загружает все известные ловушки
decl(void(set<string>))
traps_resyncAllTraps = {
	private _ptrlist = _this;
	call traps_unhideAll;
	//first clear prev
	traps_hashSet_pointers = hashSet_create(_ptrlist);
	call traps_syncAll;
	
}; rpcAdd("resyncTraps",traps_resyncAllTraps);

decl(void())
traps_unhideAll = {
	{
		[_x,true] call traps_syncObject;
	} foreach hashSet_toArray(traps_hashSet_pointers);
};

decl(void())
traps_syncAll = {
	{
		[_x] call traps_syncObject;
	} foreach hashSet_toArray(traps_hashSet_pointers);
};

decl(void(mesh))
traps_checkKnownObject = {
	params ["_o"];
	private _ref = _o getVariable "ref";
	if hashSet_exists(traps_hashSet_pointers,_ref) then {
		[_ref] call traps_syncObject;
	} else {
		[_ref] call traps_syncObject;
	};
};

decl(void(string))
traps_AutoDispose = {
	params ["_ptr"];
	hashSet_rem(traps_hashSet_pointers,_ptr);
};

//
decl(void(string;bool))
traps_syncObject = {
	params ["_ref","_doKnown"];
	private _obj = noe_client_allPointers getOrDefault [_ref,objNUll];
	if isNullReference(_obj) exitWith {};
	
	//sync state
	if isNullVar(_doKnown) then {
		_doKnown = _ref in traps_hashSet_pointers;
	} else {
		if (_doKnown) then {
			hashSet_add(traps_hashSet_pointers,_ref);
		} else {
			hashSet_rem(traps_hashSet_pointers,_ref);
		};
	};
	
	//visualize
	_obj hideObject (!_doKnown);
	
}; rpcAdd("syncTrap",traps_syncObject);

#ifdef EDITOR
// При горячей перезагрузке флаг отладки может быть уже снят.
if !isNullVar(traps_debugDrawHandle) then {
	removeMissionEventHandler ["Draw3D",traps_debugDrawHandle];
	traps_debugDrawHandle = null;
	traps_debugLines = null;
};
#ifdef DEBUG_TRAPS
/*
	Заранее строим контуры единичного радиуса. Вблизи рисуем кольца
	в трёх плоскостях, вдали оставляем только горизонтальное кольцо.
*/
private _makeRing = {
	params ["_step","_axes"];
	private _segments = [];
	{
		_x params ["_u","_v"];
		for "_angle" from 0 to (360 - _step) step _step do {
			private _next = _angle + _step;
			_segments pushBack [
				(_u vectorMultiply (cos _angle)) vectorAdd (_v vectorMultiply (sin _angle)),
				(_u vectorMultiply (cos _next)) vectorAdd (_v vectorMultiply (sin _next))
			];
		};
	} forEach _axes;
	_segments
};
private _horizontal = [[1,0,0],[0,1,0]];
traps_debugNearRing = [30,[_horizontal,[[1,0,0],[0,0,1]],[[0,1,0],[0,0,1]]]] call _makeRing;
traps_debugFarRing = [45,[_horizontal]] call _makeRing;
traps_debugLines = [];
traps_debugRefreshAt = 0;
traps_debugDrawHandle = addMissionEventHandler ["Draw3D",{
	// Видимость и координаты обновляем по таймеру. Готовые линии рисуем каждый кадр.
	if (diag_tickTime >= traps_debugRefreshAt) then {
		traps_debugRefreshAt = diag_tickTime + 0.15;
		private _camera = positionCameraToWorld [0,0,0];
		private _lines = [];
		private _triggers = missionNamespace getVariable ["trap_debugTriggers",[]];
		private _expired = false;
		{
			_x params ["_visual","_radius"];
			if isNullReference(_visual) then {_expired = true; continue};
			private _center = ASLToAGL (getPosASL _visual);
			private _distance = _camera distance _center;
			if (_distance > 40 || {worldToScreen _center isEqualTo []}) then {continue};
			private _ring = ifcheck(_distance < 8,traps_debugNearRing,traps_debugFarRing);
			{
				_x params ["_from","_to"];
				_lines pushBack [
					_center vectorAdd (_from vectorMultiply _radius),
					_center vectorAdd (_to vectorMultiply _radius),
					[0.1,0.85,1,0.9]
				];
			} forEach _ring;
		} forEach _triggers;
		if (_expired) then {
			missionNamespace setVariable ["trap_debugTriggers",_triggers select {!isNullReference(_x select 0)}];
		};
		traps_debugLines = _lines;
	};
	{drawLine3D _x} forEach traps_debugLines;
}];
#endif
#endif

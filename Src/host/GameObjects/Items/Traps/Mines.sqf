// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include "..\..\..\engine.hpp"
#include "..\..\..\oop.hpp"
#include "..\..\..\text.hpp"
#include "..\..\GameConstants.hpp"

/*
	Состояние мины хранится отдельно от состояния триггера ITrapItem.
	Запал и цепная детонация продолжают отсчёт после отключения триггера.
*/
#define MINE_STATE_SAFE 0
#define MINE_STATE_ARMED 1
#define MINE_STATE_FUSE 2
#define MINE_STATE_DETONATED 3
#define MINE_STATE_CHAIN_PENDING 4

// Урон получает сама мина. Её служебному триггеру не нужны материал и расчёт HP.
editor_attribute("HiddenClass")
class(MineVirtualStruct) extends(TrapVirtualStruct)
	// Радиус срабатывания триггера мины.
	var(tDistance,0.25);
	// Опрос продолжается после нажатия до схода персонажа.
	var(tCallDelay,0);
	// Единственный элемент хранит факт нажатия, даже если персонажа удалили.
	var_array(pressedBy);
	getterconst_func(canApplyDamage,false);

	func(onTriggerActivated)
	{
		objParams_1(_usr);
		if (!array_isempty(getSelf(pressedBy)) || {!isTypeOf(_usr,Mob)}) exitWith {};
		private _mine = getSelf(trapObj);
		if (isNullReference(_mine) || {isdeleted(_mine)}) exitWith {};
		if callFuncParams(_mine,onActivateTrap,_usr) then {
			setSelf(pressedBy,[_usr]);
		};
	};

	func(setTriggerWork)
	{
		objParams_1(_mode);
		// При выходе из чанка продолжаем ждать схода. Отключение мины прерывает опрос.
		if (!_mode && {!getSelf(__tLocker)} && {!array_isempty(getSelf(pressedBy))}) exitWith {};
		super();
	};

	func(__tOnUpdate)
	{
		updateParams();
		if getSelf(__tLocker) exitWith {};
		private _pressedBy = getSelf(pressedBy);
		if (array_isempty(_pressedBy)) exitWith {super()};

		private _mine = getSelf(trapObj);
		if (isNullReference(_mine) || {isdeleted(_mine)} || {!callFunc(_mine,isInWorld)} || {isNullReference(getVar(_mine,loc))}) exitWith {
			setSelf(pressedBy,[]);
			callSelfParams(setTriggerWork,false);
		};

		private _pressedMob = _pressedBy select 0;
		private _hasMob = !isNullReference(_pressedMob) && {!isdeleted(_pressedMob)};
		private _mobModel = ifcheck(_hasMob,getVar(_pressedMob,owner),objNull);
		if (!isNullReference(_mobModel) && {(_mobModel distance getSelf(loc)) <= getSelf(tDistance)}) exitWith {};

		setSelf(pressedBy,[]);
		// При пустом чанке повторного вызова onLeaveArea уже не будет.
		if (array_isempty(getSelf(tListInside))) then {
			callSelfParams(setTriggerWork,false);
		};
		private _activator = ifcheck(_hasMob,_pressedMob,nullPtr);
		callFuncParams(_mine,startMineFuse,_activator arg true);
	};
endclass

class(Mine) extends(ITrapItem)
	#include "..\..\Interfaces\IExplosive.Interface"

	var(name,"Пехотная мина");
	var(model,"a3\weapons_f\explosives\mine_ap.p3d");
	var(material,"MatMetal");
	var(desc,"Плоская металлическая мина с нажимной крышкой. Под ногой тихо щёлкает взрыватель.");
	var(size,ITEM_SIZE_MEDIUM);
	var(weight,gramm(530));
	var(hp,7); // Прочность задана отдельно от веса.
	var(dr,5);
	getterconst_func(objectHealthType,OBJECT_TYPE_COMPLEX);

	// === Ручки настройки мины ===
	// Задержка до взрыва после схода с мины или опасного обращения, в секундах.
	getterconst_func(getFuseDurationMin,0.2);
	getterconst_func(getFuseDurationMax,0.5);
	// Шанс, что попадание пули вызовет немедленный взрыв мины.
	getterconst_func(getBulletDetonateChance,10);
	// Шанс осечки в процентах. При успешном нажатии запал ждёт схода персонажа.
	getterconst_func(getStepDudChance,10);
	// Шанс цепной детонации от взрывной волны гранаты/другой мины.
	getterconst_func(getGrenadeDetonationChance,2);
	getterconst_func(getMineDetonationChance,2);
	// Задержка цепного взрыва от соседней мины.
	getterconst_func(getChainDetonationDelayMin,0.2);
	getterconst_func(getChainDetonationDelayMax,0.4);
	// Количество осколков мины и радиус взрыва
	getterconst_func(getShrapnelCount,50);
	getterconst_func(getBlastRadius,4);
	// Базовый урон одного попадания осколка d6
	getterconst_func(getShrapnelDamageDice,1);
	// Базовый урон взрывной волны d6
	getterconst_func(getBlastDamageDice,5);
	// Доля базового урона волны на границе радиуса. От центра до края множитель снижается линейно.
	getterconst_func(getBlastEdgeDamageFactor,0.1);
	// Имя осколка мины для текста попадания и причина урона в логах.
	getterconst_func(getShrapnelProjectileName,"осколок мины");
	getterconst_func(getExplosionDamageCause,di_mine);
	getterconst_func(getShrapnelMinElevation,10);
	getterconst_func(getShrapnelMaxElevation,90);
	// Множители урона мине от взрыва/осколков другой мины и гранаты.
	// Остальной урон (пули, огонь, ближний бой) наносится без изменений.
	getterconst_func(getMineExplosionDamageMultiplier,0.1);
	getterconst_func(getGrenadeShrapnelDamageMultiplier,0.2);
	getterconst_func(getGrenadeBlastDamageMultiplier,0.23);
	// Звук ручного взведения/обезвреживания мины.
	getterconst_func(getActivationSound,"electronics\click");
	getterconst_func(getActivationSoundPitchMin,0.9);
	getterconst_func(getActivationSoundPitchMax,1.1);
	getterconst_func(getActivationSoundDistance,35);
	// Звук чеки при наступании и при опасном обращении с миной.
	getterconst_func(getFuseSound,"guns\pin_pull");
	getterconst_func(getFuseSoundPitchMin,0.95);
	getterconst_func(getFuseSoundPitchMax,1.05);
	getterconst_func(getFuseSoundDistance,35);
	// Звук осечки — как у гранаты с бракованным запалом.
	getterconst_func(getDudSound,"electronics\click");
	getterconst_func(getDudSoundPitch,0.7);
	getterconst_func(getDudSoundDistance,15);
	getterconst_func(getTrapStructType,"MineVirtualStruct");

	// === Состояние мины ===
	var(mineState,MINE_STATE_SAFE);
	var(activator,nullPtr);

	getter_func(canApplyDamage,!(getSelf(mineState) in [MINE_STATE_DETONATED,MINE_STATE_CHAIN_PENDING]));
	getter_func(canUseMainAction,super() && {getSelf(mineState) in [MINE_STATE_SAFE,MINE_STATE_ARMED]});
	// Взведённую/горящую мину нельзя унести, даже если триггер ещё не
	// запустил свой поток опроса (например, рядом нет мобов).
	getter_func(isMovable,!callSelf(isTrapEnabled) && {getSelf(mineState) == MINE_STATE_SAFE});

	// Смена состояния при взведении и обезвреживании. После запуска
	// запала отключение триггера оставляет состояние запала в силе.
	func(setTrapEnable)
	{
		params ['this',"_mode",["_silent",false]];
		private _state = getSelf(mineState);
		if (_mode) exitWith {
			if (!callSelf(isInWorld) || {!(_state in [MINE_STATE_SAFE,MINE_STATE_ARMED])}) exitWith {};
			callSuper(ITrapItem,setTrapEnable);
			if (_state == MINE_STATE_SAFE && {callSelf(isTrapActive)}) then {
				setSelf(mineState,MINE_STATE_ARMED);
				if (!_silent) then {callSelf(playActivationSound)};
			};
		};
		callSuper(ITrapItem,setTrapEnable);
		if (_state == MINE_STATE_ARMED) then {
			setSelf(mineState,MINE_STATE_SAFE);
			callSelf(playActivationSound);
		};
	};

	func(canPickup)
	{
		objParams();
		// Брать можно только невзведённую мину. Попытка взять взведённую
		// приводит в onCantPickup к запуску запала.
		super() && {getSelf(mineState) == MINE_STATE_SAFE};
	};

	func(getDescFor)
	{
		objParams_1(_usr);
		private _desc = super();
		if (getSelf(mineState) == MINE_STATE_ARMED) then {
			_desc = _desc + sbr + "Мина <t color='#AD1D1D'>ВЗВЕДЕНА</t>";
		};
		if (getSelf(mineState) in [MINE_STATE_FUSE,MINE_STATE_CHAIN_PENDING]) then {
			_desc = _desc + sbr + "<t color='#AD1D1D'>Запал горит!</t>";
		};
		_desc
	};

	// === Активация и взрыв ===
	// Звук взведения/обезвреживания. В мире звук должен исходить из позиции
	// мины, а не из служебной локации OOP-объекта.
	func(playActivationSound)
	{
		objParams();
		private _pitch = rand(callSelf(getActivationSoundPitchMin),callSelf(getActivationSoundPitchMax));
		callSelfParams(playSound,callSelf(getActivationSound) arg _pitch arg callSelf(getActivationSoundDistance) arg 1 arg (getPosATL getSelf(loc)));
	};

	// Воспроизводит звук чеки с небольшим разбросом высоты тона.
	func(playFuseSound)
	{
		objParams();
		private _pitch = rand(callSelf(getFuseSoundPitchMin),callSelf(getFuseSoundPitchMax));
		callSelfParams(playSound,callSelf(getFuseSound) arg _pitch arg callSelf(getFuseSoundDistance) arg 1 arg (getPosATL getSelf(loc)));
	};

	// Звук осечки при наступании (как у гранаты с бракованным запалом).
	func(playDudSound)
	{
		objParams();
		callSelfParams(playSound,callSelf(getDudSound) arg callSelf(getDudSoundPitch) arg callSelf(getDudSoundDistance) arg 1 arg (getPosATL getSelf(loc)));
	};

	// Мина устойчивее к взрыву и осколкам гранаты или другой мины. Весь
	// остальной урон (пули, огонь, ближний бой) остаётся без изменений.
	func(getExplosionDamageMultiplier)
	{
		objParams_2(_source,_isBlast);
		if (isNullReference(_source) || {!isExistsObject(_source)}) exitWith {1};
		if isTypeOf(_source,Mine) exitWith {
			callSelf(getMineExplosionDamageMultiplier)
		};
		if isTypeOf(_source,Grenade) exitWith {
			if (_isBlast) exitWith {callSelf(getGrenadeBlastDamageMultiplier)};
			callSelf(getGrenadeShrapnelDamageMultiplier)
		};
		1
	};

	// Мина, пережившая попадание пули, может взорваться без задержки запала.
	// Осколки исключены, чтобы взрыв соседней мины не запускал остальные мины.
	func(onBulletAct)
	{
		objParams_6(_dam,_type,_sel,_usr,_dist,_throwed);
		private _isShrapnel = !isNullReference(_throwed) && {isTypeOf(_throwed,GrenadeShrapnelProjectile)};
		private _state = getSelf(mineState);
		private _shouldDetonate = !_isShrapnel
			&& {_state != MINE_STATE_CHAIN_PENDING}
			&& {prob_new(callSelf(getBulletDetonateChance))};
		// Базовый метод наносит обычный урон, играет звук рикошета и удаляет
		// пулю/осколок. Запал для пули не запускаем: взрыв должен быть сразу.
		super();
		if (_shouldDetonate && {!isNullReference(this)} && {!isdeleted(this)} && {getSelf(mineState) != MINE_STATE_DETONATED}) then {
			if !isNullReference(_usr) then {setSelf(activator,_usr);};
			callSelf(detonateMine);
		};
	};

	// Ближний бой активирует мину так же, как пинок, но обычный урон по мине
	// сохраняется (super()).
	func(applyDamage)
	{
		objParams_4(_amount,_type,_worldPos,_cause);
		private _state = getSelf(mineState);
		// До взрыва по цепной мине нельзя нанести урон/уничтожить её.
		if (_state == MINE_STATE_CHAIN_PENDING) exitWith {};

		private _chained = false;
		if (_state == MINE_STATE_ARMED
			&& {_type == DAMAGE_TYPE_BLAST}
			&& {!isNullVar(_cause)} && {_cause in [di_grenade,di_mine]}) then {
			private _chance = if (equals(_cause,di_grenade)) then {
				callSelf(getGrenadeDetonationChance)
			} else {
				callSelf(getMineDetonationChance)
			};
			if (prob_new(_chance)) then {
				_chained = callSelfParams(startChainDetonation,equals(_cause,di_grenade));
			};
		};
		// При успешной цепной реакции пропускаем урон от взрыва, запустившего детонацию.
		if (_chained) exitWith {
			#ifdef DEBUG_EXPLOSIONS
			private _blastOutcome = _this param [5,[]];
			if (count _blastOutcome > 0) then {_blastOutcome set [0,"detonation"]};
			#endif
		};

		if (!isNullVar(_cause) && {equalTypes(_cause,"")} && {equals(_cause,"attack")}) then {
			// _caller передаётся боевой системой только при атаке персонажа.
			if (!isNullVar(_caller) && {getSelf(mineState) == MINE_STATE_ARMED}) then {
				callSelfParams(onCantPickup,_caller);
			};
		};
		super();
	};

	/*
		Переводит мину в ожидание цепного взрыва и снимает триггер.
		До детонации мина защищена от урона, подъёма и обезвреживания.
	*/
	func(startChainDetonation)
	{
		objParams_1(_immediate);
		if !callSelf(isInWorld) exitWith {false};
		if (getSelf(mineState) != MINE_STATE_ARMED) exitWith {false};

		setSelf(mineState,MINE_STATE_CHAIN_PENDING);
		callSelfParams(setTrapEnable,false);

		// Нулевая задержка откладывает детонацию до завершения обработки взрыва гранаты.
		private _delay = if (_immediate) then {0} else {
			rand(callSelf(getChainDetonationDelayMin),callSelf(getChainDetonationDelayMax)) max 0
		};
		callSelfAfter(detonateMine,_delay);
		true
	};

	// Запускает отложенный взрыв при сходе с мины или при опасном обращении.
	func(startMineFuse)
	{
		params ['this',"_usr",["_steppedOff",false]];
		if (!(getSelf(mineState) in [MINE_STATE_SAFE,MINE_STATE_ARMED]) || {!callSelf(isInWorld)} || {isNullReference(getSelf(loc))}) exitWith {};

		setSelf(mineState,MINE_STATE_FUSE);
		if (!isNullReference(_usr)) then {
			setSelf(activator,_usr);
		};
		if (_steppedOff) then {
			callSelfParams(playSound,"electronics\lightswitch" arg 1 arg 7 arg 0.65 arg (getPosATL getSelf(loc)));
		} else {
			callSelf(playFuseSound);
		};
		callSelfParams(setTrapEnable,false);

		private _duration = rand(callSelf(getFuseDurationMin),callSelf(getFuseDurationMax)) max 0;
		callSelfAfter(detonateMine,_duration);
	};

	// Возвращает true, если триггер должен дождаться схода персонажа.
	func(onActivateTrap)
	{
		objParams_1(_usr);
		if (getSelf(mineState) != MINE_STATE_ARMED || {!callSelf(isInWorld)} || {isNullReference(getSelf(loc))}) exitWith {false};
		if (prob_new(callSelf(getStepDudChance))) exitWith {
			// Сухой щелчок, как у гранаты с бракованным запалом.
			setSelf(mineState,MINE_STATE_SAFE);
			callSelf(playDudSound);
			callSelfParams(worldSay,"Мина сухо щёлкает. Взрыватель не сработал." arg "event" arg 20 arg false);
			callSelfParams(setTrapEnable,false);
			false
		};

		callSelf(playFuseSound);
		private _message = pick [
			"Мина издаёт леденящий щелчок.",
			"Мина отзывается резким щелчком.",
			"Из мины раздаётся металлический щелчок."
		];
		callSelfParams(worldSay,"<t color='#AD1D1D' size='1.3'>" + _message + "</t>" arg "default" arg 7 arg false);
		true
	};

	// Опасное обращение с взведённой миной (например, попытка поднять).
	func(onCantPickup)
	{
		objParams_1(_usr);
		if (getSelf(mineState) != MINE_STATE_ARMED) exitWith {};
		callSelfParams(startMineFuse,_usr);
	};

	// Ошибка при обезвреживании (вызывается базовым onChangeTrapState).
	// Для мины фатальная ошибка запускает запал.
	func(onActivateHandTrap)
	{
		objParams_1(_usr);
		callSelfParams(startMineFuse,_usr);
	};

	// У обоих отложенных сценариев один выход. Попадание пули может
	// вызвать его раньше таймера, поэтому проверяем существование мины.
	func(detonateMine)
	{
		objParams();
		if (isNullReference(this) || {isdeleted(this)} || {getSelf(mineState) == MINE_STATE_DETONATED} || {!callSelf(isInWorld)}) exitWith {};
		setSelf(mineState,MINE_STATE_DETONATED);
		callSelf(performExplosion);
		// После взрыва мина удаляется; её trapStruct подчищается autoref-ом.
		delete(this);
	};

endclass

// Вариант мины, который автоматически взводится сразу после создания в мире.
// Нужен для размещения уже готовых мин на карте и в гейммодах.
class(MineEnabled) extends(Mine)
	getterconst_func(activateOnCreate,true);

	// Массовое создание поля не должно рассылать звук ручного взведения каждой мины.
	func(__initTrap)
	{
		objParams();
		if (isNullReference(this) || {!callSelf(isInWorld)}) exitWith {};
		callSelfParams(setTrapEnable,true arg true);
	};
endclass

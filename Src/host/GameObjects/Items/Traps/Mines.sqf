// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include "..\..\..\engine.hpp"
#include "..\..\..\oop.hpp"
#include "..\..\..\text.hpp"
#include "..\..\GameConstants.hpp"

// Состояния мины. Взрывная часть (урон, осколки, эффекты) приходит из
// IExplosive.Interface, а взведение/обезвреживание - из ITrapItem.
#define MINE_STATE_SAFE 0
#define MINE_STATE_ARMED 1
#define MINE_STATE_FUSE 2
#define MINE_STATE_DETONATED 3
#define MINE_STATE_CHAIN_PENDING 4

class(Mine) extends(ITrapItem)
	#include "..\..\Interfaces\IExplosive.Interface"

	var(name,"Противотанковая мина");
	var(model,"a3\weapons_f\explosives\mine_at.p3d");
	var(material,"MatMetal");
	var(desc,"Тяжёлая металлическая мина с нажимной крышкой. Ошибка при установке может стоить жизни.");
	var(size,ITEM_SIZE_MEDIUM);
	var(weight,gramm(9500));
	var(dr,5);
	getter_func(objectHealthType,OBJECT_TYPE_COMPLEX);

	// === Ручки настройки мины ===
	// Время от срабатывания (наступания/попытки снять) до взрыва.
	// Случайная задержка запала (значения можно менять при балансировке).
	getterconst_func(getFuseDurationMin,8.0);
	getterconst_func(getFuseDurationMax,10.0);
	// Шанс, что попадание пули вызовет немедленный взрыв мины.
	getterconst_func(getBulletDetonateChance,10);
	// Шанс осечки при наступании: 10 = 10% несрабатываний, 90% запуск запала.
	getterconst_func(getStepDudChance,10);
	// Шанс цепной детонации от взрывной волны гранаты/другой мины.
	getterconst_func(getGrenadeDetonationChance,5);
	getterconst_func(getMineDetonationChance,3);
	// Задержка перед взрывом при цепной детонации.
	getterconst_func(getChainDetonationDelayMin,0.2);
	getterconst_func(getChainDetonationDelayMax,0.4);
	// Имя осколка мины для текста попадания и причина урона в логах.
	getterconst_func(getShrapnelProjectileName,"осколок мины");
	getterconst_func(getExplosionDamageCause,di_mine);
	// Множители урона мине от взрыва/осколков другой мины и гранаты.
	// Остальной урон (пули, огонь, ближний бой) наносится без изменений.
	getterconst_func(getMineExplosionDamageMultiplier,0.1);
	getterconst_func(getGrenadeExplosionDamageMultiplier,0.2);
	// Звук ручного взведения/обезвреживания мины.
	getterconst_func(getActivationSound,"electronics\click");
	getterconst_func(getActivationSoundPitchMin,0.9);
	getterconst_func(getActivationSoundPitchMax,1.1);
	getterconst_func(getActivationSoundDistance,35);
	// Звук успешного срабатывания запала — отдельный звук, не похожий на осечку.
	getterconst_func(getFuseSound,"guns\pin_pull");
	getterconst_func(getFuseSoundPitchMin,0.95);
	getterconst_func(getFuseSoundPitchMax,1.05);
	getterconst_func(getFuseSoundDistance,35);
	// Звук осечки — как у гранаты с бракованным запалом.
	getterconst_func(getDudSound,"electronics\click");
	getterconst_func(getDudSoundPitch,0.7);
	getterconst_func(getDudSoundDistance,15);
	// Радиус срабатывания триггера и параметры его опроса (см. ITrigger.Interface).
	getterconst_func(getTriggerDistance,0.4);
	getterconst_func(getTriggerUpdateDelay,0.1);
	getterconst_func(getTriggerCallDelay,0.2);

	// === Состояние мины ===
	var(mineState,MINE_STATE_SAFE);
	var(fuseGeneration,0);
	var(activator,nullPtr);

	getter_func(isMineTriggered,getSelf(mineState) == MINE_STATE_FUSE);
	getter_func(isMineDetonated,getSelf(mineState) == MINE_STATE_DETONATED);
	getter_func(isMineChainPending,getSelf(mineState) == MINE_STATE_CHAIN_PENDING);
	getter_func(canApplyDamage,!(getSelf(mineState) in [MINE_STATE_DETONATED,MINE_STATE_CHAIN_PENDING]));
	getter_func(canUseMainAction,super() && {getSelf(mineState) in [MINE_STATE_SAFE,MINE_STATE_ARMED]});
	// Взведённую/горящую мину нельзя унести, даже если триггер ещё не
	// запустил свой поток опроса (например, рядом нет мобов).
	getter_func(isMovable,!callSelf(isTrapEnabled) && {getSelf(mineState) == MINE_STATE_SAFE});

	// Применяет к созданному TrapVirtualStruct настраиваемый радиус/задержки.
	func(configureTrapStruct)
	{
		objParams_1(_struct);
		setVar(_struct,tDistance,callSelf(getTriggerDistance));
		setVar(_struct,tDelay,callSelf(getTriggerUpdateDelay));
		setVar(_struct,tCallDelay,callSelf(getTriggerCallDelay));
	};

	// Переопределяем только смену состояния мины вокруг базового включения
	// триггера. Важно не сбрасывать FUSE в SAFE, когда триггер выключается
	// уже после срабатывания мины.
	func(setTrapEnable)
	{
		objParams_1(_mode);
		if (_mode) then {
			// Не создаём триггер в инвентаре и не перевзводим уже горящую мину.
			if (!callSelf(isInWorld) || {getSelf(mineState) in [MINE_STATE_FUSE,MINE_STATE_CHAIN_PENDING,MINE_STATE_DETONATED]}) exitWith {};
			callSuper(ITrapItem,setTrapEnable);
			if (callSelf(isTrapActive) && {getSelf(mineState) == MINE_STATE_SAFE}) then {
				setSelf(mineState,MINE_STATE_ARMED);
				callSelf(playActivationSound);
			};
		} else {
			if (getSelf(mineState) == MINE_STATE_DETONATED) exitWith {};
			// Для невзведённой мины в мире нечего выключать.
			if callSelf(isTrapActive) then {
				callSuper(ITrapItem,setTrapEnable);
			};
			if (getSelf(mineState) == MINE_STATE_ARMED) then {
				setSelf(mineState,MINE_STATE_SAFE);
				callSelf(playActivationSound);
			};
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

	// Отдельный звук успешного запуска запала (не совпадает со звуком осечки).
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
		objParams_1(_source);
		if (!isNullReference(_source) && {isExistsObject(_source)} && {isTypeOf(_source,Mine)}) exitWith {
			callSelf(getMineExplosionDamageMultiplier)
		};
		if (!isNullReference(_source) && {isExistsObject(_source)} && {isTypeOf(_source,Grenade)}) exitWith {
			callSelf(getGrenadeExplosionDamageMultiplier)
		};
		1
	};

	// Попадание пули: с шансом вызывает немедленный взрыв без задержки запала.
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
		if (_shouldDetonate && {!isdeleted(this)} && {getSelf(mineState) != MINE_STATE_DETONATED}) then {
			if !isNullReference(_usr) then {setSelf(activator,_usr);};
			callSelf(detonateMine);
		};
	};

	// Цепная детонация возможна только от взрывной волны гранаты или мины,
	// но не от осколков (осколки приходят через onBulletAct как попадание).
	func(isChainDetonationCause)
	{
		objParams_1(_cause);
		!isNullVar(_cause) && {(equals(_cause,di_grenade) || {equals(_cause,di_mine)})}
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
			&& {callSelfParams(isChainDetonationCause,_cause)}) then {
			private _chance = if (equals(_cause,di_grenade)) then {
				callSelf(getGrenadeDetonationChance)
			} else {
				callSelf(getMineDetonationChance)
			};
			if (prob_new(_chance)) then {
				_chained = callSelf(startChainDetonation);
			};
		};
		if (_chained) exitWith {};

		if (!isNullVar(_cause) && {equalTypes(_cause,"")} && {equals(_cause,"attack")}) then {
			private _damMob = _caller;
			if (!isNullVar(_damMob) && {getSelf(mineState) == MINE_STATE_ARMED}) then {
				callSelfParams(onCantPickup,_damMob);
			};
		};
		super();
	};

	// Запускает короткую задержку перед цепным взрывом. Мина на это время
	// становится неуязвимой и не может быть обезврежена/поднята.
	func(startChainDetonation)
	{
		objParams();
		if !callSelf(isInWorld) exitWith {false};
		if (getSelf(mineState) != MINE_STATE_ARMED) exitWith {false};

		setSelf(mineState,MINE_STATE_CHAIN_PENDING);
		modSelf(fuseGeneration,+1);
		private _generation = getSelf(fuseGeneration);

		if callSelf(isTrapActive) then {
			callSelfParams(setTrapEnable,false);
		};

		private _delay = rand(callSelf(getChainDetonationDelayMin),callSelf(getChainDetonationDelayMax)) max 0;
		callSelfAfterParams(onMineChainExpired,_delay,_generation);
		true
	};

	func(onMineChainExpired)
	{
		objParams_1(_generation);
		if (_generation != getSelf(fuseGeneration)) exitWith {};
		if (getSelf(mineState) != MINE_STATE_CHAIN_PENDING) exitWith {};
		if !callSelf(isInWorld) exitWith {};
		callSelf(detonateMine);
	};

	// Запускает запал: звук срабатывания и отложенный взрыв.
	// Вызывается при наступании (TrapVirtualStruct) или при опасном обращении.
	func(startMineFuse)
	{
		objParams_1(_usr);
		if !callSelf(isInWorld) exitWith {false};
		if (!(getSelf(mineState) in [MINE_STATE_SAFE,MINE_STATE_ARMED])) exitWith {false};

		setSelf(mineState,MINE_STATE_FUSE);
		if (!isNullReference(_usr)) then {
			setSelf(activator,_usr);
		};
		modSelf(fuseGeneration,+1);
		private _generation = getSelf(fuseGeneration);
		callSelf(playFuseSound);

		// Таймер ставится всегда, даже при нулевой задержке: так взрыв не
		// происходит повторно внутри вызова триггера до его выключения.
		private _duration = rand(callSelf(getFuseDurationMin),callSelf(getFuseDurationMax)) max 0;
		callSelfAfterParams(onMineFuseExpired,_duration,_generation);
		true
	};

	// Срабатывание триггера при наступании. Отключение триггера после этого
	// делает TrapVirtualStruct.
	func(onActivateTrap)
	{
		objParams_1(_usr);
		if (getSelf(mineState) != MINE_STATE_ARMED) exitWith {};
		if (prob_new(callSelf(getStepDudChance))) exitWith {
			// Сухой щелчок, как у гранаты с бракованным запалом.
			setSelf(mineState,MINE_STATE_SAFE);
			callSelf(playDudSound);
			callSelfParams(worldSay,"Мина сухо щёлкает. Взрыватель не сработал." arg "event" arg 20 arg false);
		};
		callSelfParams(startMineFuse,_usr);
	};

	// Опасное обращение с взведённой миной (например, попытка поднять).
	func(onCantPickup)
	{
		objParams_1(_usr);
		if (getSelf(mineState) != MINE_STATE_ARMED) exitWith {};
		if (callSelfParams(startMineFuse,_usr)) then {
			if callSelf(isTrapActive) then {
				callSelfParams(setTrapEnable,false);
			};
		};
	};

	// Ошибка при обезвреживании (вызывается базовым onChangeTrapState).
	// Для мины фатальная ошибка запускает запал.
	func(onActivateHandTrap)
	{
		objParams_1(_usr);
		if !callSelf(isInWorld) exitWith {};
		if (callSelfParams(startMineFuse,_usr)) then {
			if callSelf(isTrapActive) then {
				callSelfParams(setTrapEnable,false);
			};
		};
	};

	// Немедленный подрыв мины (используется при срабатывании пули).
	// Сначала помечаем мину взорванной, чтобы урон взрыва не задел её саму.
	func(detonateMine)
	{
		objParams();
		if (getSelf(mineState) == MINE_STATE_DETONATED) exitWith {};
		if !callSelf(isInWorld) exitWith {};
		setSelf(mineState,MINE_STATE_DETONATED);
		modSelf(fuseGeneration,+1);
		callSelf(performExplosion);
		// После взрыва мина удаляется; её trapStruct подчищается autoref-ом.
		delete(this);
	};

	// Таймер запала. Проверка поколения защищает от устаревших таймеров
	// после повторной активации или удаления предмета.
	func(onMineFuseExpired)
	{
		objParams_1(_generation);
		if (_generation != getSelf(fuseGeneration)) exitWith {};
		if (getSelf(mineState) != MINE_STATE_FUSE) exitWith {};
		if !callSelf(isInWorld) exitWith {};
		callSelf(detonateMine);
	};

	func(destructor)
	{
		objParams();
		// Инвалидируем возможный отложенный таймер, если предмет удалили раньше.
		// Базовый деструктор вызывать не нужно: движок сам обходит цепочку __dtors.
		modSelf(fuseGeneration,+1);
	};

endclass

// Вариант мины, который автоматически взводится сразу после создания в мире.
// Нужен для размещения уже готовых мин на карте и в гейммодах.
class(MineEnabled) extends(Mine) 
	getterconst_func(activateOnCreate,true); 
endclass

// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include <..\..\..\engine.hpp>
#include <..\..\..\oop.hpp>
#include <..\..\..\text.hpp>
#include <..\..\GameConstants.hpp>

#define GRENADE_STATE_SAFE 0
#define GRENADE_STATE_PIN_PULLED 1
#define GRENADE_STATE_FUSE 2
#define GRENADE_STATE_DUD 3
#define GRENADE_STATE_DETONATED 4

// Raycasts are cheap enough to resolve together. Projectile hit processing is
// not, so confirmed impacts are consumed in small batches on later frames.
grenade_processShrapnelImpact = {
	params ["_target","_hitPos","_damage","_usr","_distance",["_projectileName","осколок гранаты"],["_damageCause",nullPtr]];
	if (isNullReference(_target) || {!isExistsObject(_target)}) exitWith {};
	if (isNullReference(_damageCause)) then {_damageCause = di_grenade;};

	private _projectile = instantiate("GrenadeShrapnelProjectile");
	setVar(_projectile,shooter,_usr);
	setVar(_projectile,projectileName,_projectileName);
	setVar(_projectile,damageCause,_damageCause);
	// onBulletAct reads the impact point through its legacy _p exref and owns
	// deletion of the temporary projectile instance.
	private _p = _hitPos;
	// Scoped exref: also covers container contents and destruction effects.
	private _suppressObjectDamageSounds = true;
	callFuncParams(_target,onBulletAct,_damage arg DAMAGE_TYPE_PIERCING_NO arg TARGET_ZONE_RANDOM arg _usr arg _distance arg _projectile);
};

grenade_processShrapnelQueue = {
	params ["_queue","_batchSize"];
	private _count = (count _queue) min _batchSize;
	for "_i" from 1 to _count do {
		(_queue deleteAt 0) call grenade_processShrapnelImpact;
	};
	if (count _queue > 0) then {
		private _nextFrameArgs = [_queue,_batchSize];
		nextFrameParams(grenade_processShrapnelQueue,_nextFrameArgs);
	};
};

editor_attribute("HiddenClass")
class(GrenadeShrapnelProjectile) extends(IAmmoBase)
	var(name,"Осколок гранаты");
	var(projectileName,"осколок гранаты");
	var(damageCause,"");
	getter_func(getProjectileName,getSelf(projectileName));

	func(onDamageBulletProcess)
	{
		objParams_5(_targ,_dam,_type,_sel,_dir);
		private _cause = getSelf(damageCause);
		if equalTypes(_cause,"") then {_cause = di_grenade;};
		callFuncParams(_targ,applyDamage,_dam arg _type arg _sel arg _dir arg _cause);
	};
endclass

class(Grenade) extends(Item)
	#include "..\..\Interfaces\IExplosive.Interface"

	var(name,"Разрывная осколочная граната");
	var(desc,"Тяжёлая ручная граната с предохранительной чекой и рычагом. Говорят, что одна из таких десяти может иметь сырую воду в своем составе.");
	var(model,"relicta_models\models\weapons\rgd5.p3d");
	var(weight,gramm(310));
	var(size,ITEM_SIZE_SMALL);
	var(dr,4);
	getterconst_func(processInventoryTransitions,true);

	verbList("replacegrenadepin",Item);

	var(grenadeState,GRENADE_STATE_SAFE);
	var(fuseDuration,5);
	var(isDud,false);
	var(fuseGeneration,0);
	var(resolveOnStopFlying,false);
	var(activator,nullPtr);

	// Container damage must not delete the grenade during its own explosion.
	// resolveFuse owns deletion after all explosion processing has finished.
	getter_func(canApplyDamage,getSelf(grenadeState) != GRENADE_STATE_DETONATED);

	getterconst_func(activateSound,"guns\pin_pull");
	getterconst_func(leverSound,"electronics\click");
	getterconst_func(replacePinSound,"updown\keyring_up");
	getterconst_func(getThrowSkillModifier,3);

	region(state_and_interaction)

	func(constructor)
	{
		objParams();
		setSelf(fuseDuration,rand(4,6));
		setSelf(isDud,prob_new(10));
	};

	getter_func(canReplacePin,getSelf(grenadeState) == GRENADE_STATE_PIN_PULLED);
	func(canUseGrenadeAction)
	{
		objParams_1(_usr);
		getSelf(grenadeState) in [GRENADE_STATE_SAFE,GRENADE_STATE_PIN_PULLED]
			&& {callSelf(isInWorld) || {equals(getSelf(loc),_usr)}}
	};
	getter_func(canUseMainAction,callSelfParams(canUseGrenadeAction,_usr) && super());
	getter_func(getMainActionName,ifcheck(getSelf(grenadeState) == GRENADE_STATE_SAFE,"Вырвать чеку","Отпустить рычаг"));

	func(getDescFor)
	{
		objParams_1(_usr);
		private _desc = callSuper(Item,getDescFor);
		if (getSelf(grenadeState) == GRENADE_STATE_DUD) then {
			_desc = _desc + sbr + "Запал уже прогорел. Граната оказалась бракованной.";
		};
		_desc
	};

	func(useGrenadeAction)
	{
		objParams_1(_usr);
		if !callSelfParams(canUseGrenadeAction,_usr) exitWith {false};
		if (getSelf(grenadeState) == GRENADE_STATE_SAFE) exitWith {
			callSelfParams(pullPin,_usr);
		};
		callSelfParams(releaseLever,_usr)
	};

	// E works both in the world and on a grenade directly owned by the user.
	// LMB inventory interaction is routed through onInventoryClick below.
	func(onMainAction)
	{
		objParams_1(_usr);
		callSelfParams(useGrenadeAction,_usr);
	};

	func(onItemClick)
	{
		objParams_1(_usr);
		callSelfParams(onInventoryClick,_usr);
	};

	func(onItemSelfClick)
	{
		objParams_1(_usr);
		callSelfParams(onInventoryClick,_usr);
	};

	// Opt-in hook used by the inventory click RPC. This bypasses the ordinary
	// "active item interacts with clicked item" routing for this grenade only.
	func(onInventoryClick)
	{
		objParams_1(_usr);
		callSelfParams(useGrenadeAction,_usr);
	};

	func(isHeldByMob)
	{
		objParams();
		private _loc = getSelf(loc);
		if (isNullReference(_loc) || {!isExistsObject(_loc)}) exitWith {false};
		callFunc(_loc,isMob) && {getSelf(slot) in INV_LIST_HANDS}
	};

	func(pullPin)
	{
		objParams_1(_usr);
		if (getSelf(grenadeState) != GRENADE_STATE_SAFE) exitWith {false};
		setSelf(grenadeState,GRENADE_STATE_PIN_PULLED);
		callSelfParams(playSound,callSelf(activateSound) arg rand(0.8,1.2) arg 35);
		private _actorName = callFuncParams(_usr,getNameEx,"кто");
		private _message = format["%1 ВЫДЁРГИВАЕТ ЧЕКУ ИЗ ГРАНАТЫ!",_actorName];
		_message = setstyle(_message,style_redbig);
		callSelfParams(worldSay,_message arg "combat" arg 25 arg false);
		if !callSelf(isHeldByMob) then {
			callSelfParams(releaseLever,_usr);
		};
		true
	};

	func(replacePin)
	{
		objParams_1(_usr);
		if (getSelf(grenadeState) != GRENADE_STATE_PIN_PULLED) exitWith {false};
		setSelf(grenadeState,GRENADE_STATE_SAFE);
		callSelfParams(playSound,callSelf(replacePinSound) arg rand(0.9,1.1) arg 20);
		if !isNullReference(_usr) then {
			private _actorName = callFuncParams(_usr,getNameEx,"кто");
			private _message = format["%1 вставляет чеку обратно в гранату.",_actorName];
			callSelfParams(worldSay,_message arg "info" arg 20 arg false);
		};
		true
	};

	func(releaseLever)
	{
		objParams_1(_usr);
		if (getSelf(grenadeState) != GRENADE_STATE_PIN_PULLED) exitWith {false};
		if !isNullReference(_usr) then {
			setSelf(activator,_usr);
		};
		setSelf(grenadeState,GRENADE_STATE_FUSE);
		modSelf(fuseGeneration,+1);
		private _generation = getSelf(fuseGeneration);
		callSelfParams(playSound,callSelf(leverSound) arg rand(0.9,1.1) arg 25);
		callSelfParams(worldSay,setstyle("РЫЧАГ ГРАНАТЫ ОТПУЩЕН — ЗАПАЛ ГОРИТ!",style_redbig) arg "combat" arg 25 arg false);
		callSelfAfterParams(onFuseExpired,getSelf(fuseDuration),_generation);
		true
	};

	func(onFuseExpired)
	{
		objParams_1(_generation);
		if (_generation != getSelf(fuseGeneration)) exitWith {};
		if (getSelf(grenadeState) != GRENADE_STATE_FUSE) exitWith {};

		if callSelf(isFlying) exitWith {
			setSelf(resolveOnStopFlying,true);
			callSelf(stopFlying);
		};

		callSelf(resolveFuse);
	};

	func(resolveFuse)
	{
		objParams();
		if (getSelf(grenadeState) != GRENADE_STATE_FUSE) exitWith {};
		if getSelf(isDud) exitWith {
			setSelf(grenadeState,GRENADE_STATE_DUD);
			callSelfParams(playSound,callSelf(leverSound) arg 0.7 arg 15);
			callSelfParams(worldSay,"Граната сухо щёлкает. Бракованный запал." arg "event" arg 20 arg false);
		};

		setSelf(grenadeState,GRENADE_STATE_DETONATED);
		callSelf(onExplosionAct);
		delete(this);
	};

	func(onStopFlying)
	{
		objParams();
		if !getSelf(resolveOnStopFlying) exitWith {};
		setSelf(resolveOnStopFlying,false);
		callSelf(resolveFuse);
	};

	func(onInventorySlotChanged)
	{
		objParams_4(_usr,_oldLoc,_oldSlot,_newSlot);
		if (getSelf(grenadeState) != GRENADE_STATE_PIN_PULLED) exitWith {};
		private _oldOwner = callSelfParams(getMobOwnerFromLoc,_oldLoc);
		private _ownerChanged = !isNullReference(_oldOwner) && {not_equals(_oldOwner,_usr)};
		if (!(_newSlot in INV_LIST_HANDS) || {_ownerChanged}) then {
			callSelfParams(releaseLever,_oldOwner);
		};
	};

	func(onMovedToContainer)
	{
		objParams_2(_container,_oldLoc);
		if (getSelf(grenadeState) != GRENADE_STATE_PIN_PULLED) exitWith {};
		private _oldOwner = callSelfParams(getMobOwnerFromLoc,_oldLoc);
		callSelfParams(releaseLever,_oldOwner);
	};

	func(onBeforeThrow)
	{
		objParams_1(_usr);
		callSelfParams(releaseLever,_usr);
	};

	func(onPutdown)
	{
		objParams_1(_usr);
		callSelfParams(releaseLever,_usr);
		callSuper(Item,onPutdown);
	};

	func(onDrop)
	{
		objParams_2(_usr,_isDropFromFly);
		callSelfParams(releaseLever,_usr);
		callSuper(Item,onDrop);
	};

	endregion

	region(explosion)

	func(getHeldArmTarget)
	{
		objParams();
		if !callSelf(isHeldByMob) exitWith {[]};
		private _holder = getSelf(loc);
		private _bodyPart = ifcheck(equals(getSelf(slot),INV_HAND_L),BP_INDEX_ARM_L,BP_INDEX_ARM_R);
		[_holder,_bodyPart]
	};

	func(annihilateHeldArm)
	{
		objParams_1(_heldArmTarget);
		if (count _heldArmTarget == 0) exitWith {};
		_heldArmTarget params ["_holder","_bodyPart"];
		if (isNullReference(_holder) || {!isExistsObject(_holder)}) exitWith {};
		if callFuncParams(_holder,hasPart,_bodyPart) then {
			callFuncParams(_holder,destroyLimb,_bodyPart);
		};
	};

	// Точка входа взрыва гранаты. Общая часть взрыва вынесена в IExplosive.Interface,
	// а здесь остаётся только гранатная специфика: если граната была в руке,
	// после детонации соответствующая рука уничтожается.
	func(onExplosionAct)
	{
		objParams();
		private _heldArmTarget = callSelf(getHeldArmTarget);
		callSelf(performExplosion);
		callSelfParams(annihilateHeldArm,_heldArmTarget);
	};

	endregion

endclass

class(GrenadeFragment) extends(Grenade)
	var(name,"Осколочная граната");
	var(model,"relicta_models\models\weapons\m21.p3d");
	var(weight,gramm(280));
endclass

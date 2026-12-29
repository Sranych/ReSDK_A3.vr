// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include <..\GameMode.h>

class(GM_OkopovoV2_BasicRole) extends(BasicRole)
	getterconst_func(canStoreNameAndFaceForValidate,true);
endclass

class(RSoldier) extends(GM_OkopovoV2_BasicRole)
	var(name,"Штурмовик");
	var(desc,"Бравый боец");
	getterconst_func(spawnLocation,"pos:RSoldier");
	getterconst_func(getSkills,"st:12-15; iq:8-11; dx:11-15; ht:11-13");
	getterconst_func(getOtherSkills,"rifle:3-6;throw:0-3;surgery:5-7;healing:2-4;craft:8-12;cavelore:2-4;");

	func(getEquipment)
	{
		objParams_1(_mob);
		private _cloth = ["NewArmyStdCloth",_mob,INV_CLOTH] call createItemInInventory;
		["CombatHat",_mob,INV_HEAD] call createItemInInventory;
		["ArmorHeavy",_mob,INV_ARMOR] call createItemInInventory;

		private _rifle = ["RifleAuto1",_mob,INV_BACK] call createItemInInventory;
		callFuncParams(_rifle,createMagazine,"MagazineAutoLoaded");
		callFunc(_rifle,prepareBullet);

		private _backpack = ["SoldierSatchel",_mob,INV_BACKPACK] call createItemInInventory;
		private _magCount = randInt(1,3);
		for "_i" from 1 to _magCount do {
			["MagazineAutoLoaded",_backpack] call createItemInContainer;
		};

		private _ammo = ["AmmoRifle",_cloth] call createItemInContainer;
		if !isNullReference(_ammo) then {
			callFuncParams(_ammo,initCount,randInt(10,16));
		};
	};
endclass
// ======================================================
// Copyright (c) 2017-2026 the ReSDK_A3 project
// sdk.relicta.ru
// ======================================================

#include <..\GameMode.h>

// Базовая роль для режима GM_OkopovoV2. Рекомендуется именовать все дочерние роли для этого режима с постфиксом имени режима и префиксом R (Role)
// Пример: RCaveExplorer_GM_OkopovoV2
class(GM_OkopovoV2_BasicRole) extends(BasicRole)
	getter_func(canStoreNameAndFaceForValidate,true);
endclass

class(RSoldier) extends(GM_OkopovoV2_BasicRole) // BasicRole - базовая роль, от которой унаследованы все возможные роли.
	var(name,"Штурмовик");
	var(desc,"Бравый боец");
	
	getter_func(spawnLocation,"pos:RSoldier");  // Позиция спавна

	// Навыки
	getter_func(getSkills,"st:12-15; iq:8-11; dx:11-15; ht:11-13");
	func(getOtherSkills) {
    	"rifle:3-6;"
        +"throw:0-3;"
        +"surgery:5-7;"
        +"healing:2-4;"
        +"craft:8-12;"
        +"cavelore:2-4;"
};

	// Функция выдачи экипировки
	func(getEquipment)
	{
		objParams_1(_mob);
		private _cloth = ["NewArmyStdCloth",_mob,INV_CLOTH] call createItemInInventory; // Создание одежды на слоте одежды
		
		["CombatHat",_mob,INV_HEAD] call createItemInInventory;
		["RifleAuto1",_mob,INV_BACK] call createItemInInventory;

		private _rifle = ["RifleAuto1",_mob,INV_BACK] call createItemInInventory; // Оружие на слоте рюкзака
		callFuncParams(_rifle,createAmmoInMagazine,"AmmoRifle"); // Вызов метода, создающий патроны в "магазине" дробовика

		["WoolCoat",_mob,INV_BACK] call createItemInInventory;
		["ArmorHeavy",_mob,INV_ARMOR] call createItemInInventory;
		private _backpack = ["SoldierSatchel",_mob,INV_BACKPACK] call createItemInInventory;

		_gm = ["SoldierSatchel",_mob,INV_BACKPACK] call createItemInInventory;
		callFuncParams(_gm,createMagazine,"MagazineAutoLoaded");

		_ammo = ["AmmoRifle",_cloth] call createItemInContainer; // Патроны в инвентаре
		callFuncParams(_ammo,initCount,randInt(10,16));

		_mag = ["MagazineAutoLoaded",_backpack] call createItemInContainer; // Магазины в инвентаре
		callFuncParams(_mag,initCount,randInt(1,3));
	};
endclass
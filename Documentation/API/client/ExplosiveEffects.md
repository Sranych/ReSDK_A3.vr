# ExplosiveEffects_debug.sqf

## explosivefx_addDebugMark

Type: function

Description: Маркер состоит из коротких отрезков, поэтому при очистке достаточно освободить массивы.
- Param: _lines
- Param: _pos
- Param: _size
- Param: _color
- Param: _cross (optional, default false)

File: [client\ExplosiveEffects\ExplosiveEffects_debug.sqf at line 12](../../../Src/client/ExplosiveEffects/ExplosiveEffects_debug.sqf#L12)
## explosivefx_onDebugExplosion

Type: function

Description: Собирает отладочные линии для одного взрыва по данным сервера.


File: [client\ExplosiveEffects\ExplosiveEffects_debug.sqf at line 22](../../../Src/client/ExplosiveEffects/ExplosiveEffects_debug.sqf#L22)
## explosivefx_expireDebugExplosions

Type: function

Description: У всех записей одинаковый срок показа, поэтому они истекают в порядке поступления.


File: [client\ExplosiveEffects\ExplosiveEffects_debug.sqf at line 108](../../../Src/client/ExplosiveEffects/ExplosiveEffects_debug.sqf#L108)
# ExplosiveEffects_functions.sqf

## explosivefx_cleanupLegacyVisualState

Type: function

Description: При обычном запуске клиента этого состояния нет.


File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 8](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L8)
## explosivefx_resetHearingEffect

Type: function

Description: Сбрасывает состояние оглушения и останавливает звон.


File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 33](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L33)
## explosivefx_getHearingIntensity

Type: function

Description: Вычисляет интенсивность оглушения на указанный момент.
- Param: _now

File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 45](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L45)
## explosivefx_update

Type: function

Description: Обновляет интенсивность оглушения и удаляет истёкшие отладочные снимки.


File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 63](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L63)
## explosivefx_startHearingEffect

Type: function

Description: Перезапускает звон и сохраняет более сильное оглушение при повторном взрыве.
- Param: _intensity
- Param: _now

File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 78](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L78)
## explosivefx_onExplosion

Type: function

Description: Принимает от сервера интенсивность оглушения для локального игрока.
- Param: _origin
- Param: _intensity

File: [client\ExplosiveEffects\ExplosiveEffects_functions.sqf at line 101](../../../Src/client/ExplosiveEffects/ExplosiveEffects_functions.sqf#L101)
# ExplosiveEffects_init.sqf

## explosivefx_unload

Type: function

Description: Прежняя версия модуля снимает свои подписки даже после изменения флага отладки.


File: [client\ExplosiveEffects\ExplosiveEffects_init.sqf at line 44](../../../Src/client/ExplosiveEffects/ExplosiveEffects_init.sqf#L44)

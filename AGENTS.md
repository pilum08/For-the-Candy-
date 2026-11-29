# Sir_DON — карта проекта (кратко)

2D-игра на Godot 4.7 (GDScript), главная сцена `main.tscn`. Арт 1:1, единый масштаб —
`ArtScale.gd`. Ручные настройки — `docs/SETUP.md`.

## Игрок
- `Player.gd` — герой «Дон»: движение, прицел, стрельба, подбор/носка предметов, HP, смерть. @export: art_scale, player_scale, speed, projectile_scene, pickup_radius, max_hp, hp, knockback_speed, knockback_time, cannon_shoot_face_time, cannon_result_face_time, smile_face_time; signals died, hp_changed; урон — `take_damage(amount, direction)` (отскок + лицо урона, при hp<=0 — `die()`); лица — `_update_face` (старшинство: урон → исход выстрела → выстрел пушки → ноша → камень → покой)
- `Player.tscn` — герой (CharacterBody2D, группа `player`: Collider, PickupZone, Visual, Camera)
- `Rig.gd` — сборка куклы из PNG по таблице частей (для Player.RIG)
- `Corpse.gd` — труп врага (RigidBody2D), носимый предмет; группы `corpses`, `carryables`. @export: mob_rig, enemy_scale, corpse_world_z
- `Corpse.tscn` — сцена трупа
- `CameraFollow.gd` — камера уровня, герой не по центру. @export: anchor_x, left_limit, shake_enabled (тряска `shake(intensity, duration)` — зовёт пушка)
- `HUD.gd` / `HUD.tscn` — HUD героя: сердечки HP в левом низу экрана (CanvasLayer, группа `hud`, узел Hearts); сердечки рисуются программно; подписан на `Player.hp_changed`

## Мобы
- `Enemy.gd` — враг: погоня, удар рукой (замах), урон, смерть, труп. @export: max_hp, speed, contact_damage, attack_anim_time, attack_damage_mult, attack_reach, corpse_scene; signals died, attacked; нет места под труп — разлёт частей (MobDeathBurst.gd)
- `Enemy.tscn` — базовый враг (CharacterBody2D, группа `enemies`, Visual.rig = enemy_yellow.tres)
- `Enemy_knife.tscn` — ножевой враг (Visual.rig = enemy_knife.tres; attack_damage_mult = 1.0, attack_reach = 40.0)
- `MobRigData.gd` — паспорт вида моба (.tres): parts, art_scale, walk/idle_poses, лица (idle/damage/attack), труп
- `MobVisual.gd` — визуал моба: строит суставы по паспорту, листает позы, подменяет лицо
- `enemy_yellow.tres` — паспорт жёлтого моба
- `enemy_knife.tres` — паспорт ножевого моба (копия enemy_yellow.tres; у ArmL картинка руки с ножом)

## Предметы и снаряды
- `Cannon.gd` — пушка: носится, наводится дулом за курсором в руках (только `Body`), стреляет ядром по углу дула, ломается и покидает руки ПОСЛЕ анимации выстрела (сигнал CannonFire.animation_finished), после чего падает сквозь землю и удаляется за экраном; группа `carryables`. signals fire_started, shot_result(hit_tower) — по ним Player ставит лицо выстрела и лицо исхода. @export: ball_scene, ball_data, carry_offset, fall_fail_depth, aim_up_limit_deg, aim_down_limit_deg, aim_speed_deg
- `Cannon.tscn` — сцена пушки
- `CannonFire.gd` — вспышка/дымок из дула в момент выстрела (ставит, масштабирует и поворачивает Cannon по углу дула — `setup(art_scale, mirror, fire_rotation)`); в конце шлёт `animation_finished` — по нему пушка ломается. @export: fire_textures, smoke_textures, fire_offsets, smoke_offsets, fire_frame_duration, smoke_frame_duration, fire_frame_durations, smoke_frame_durations, smoke_delay, post_animation_delay
- `CannonFire.tscn` — сцена вспышки (спрайты Fire, Smoke)
- `Spear.gd` / `Spear.tscn` — копьё-находка за упавшей башней: RigidBody2D, слой 7 «обломки», маска «земля», группа `carryables`; pickup/put_down/use_action — заготовка (подобрать нельзя). @export: native_mult, size_mult, carry_offset, carried_scale_mult, carry_speed_mult
- `Projectile.gd` — снаряд по дуге: попадание/промах. signals hit_target, hit_tower, missed
- `Projectile.tscn` — снаряд (Area2D)
- `ProjectileData.gd` — данные типа снаряда. @export: texture, speed, damage, pierce_enemies, can_damage_tower, report_miss
- `stone_projectile.tres` — камень; `cannonball.tres` — ядро пушки
- `SpikeZone.gd` — шипы: касание = Player.die()
- `SpikeZone.tscn` — не используется (скрипт применён прямо в Pit.tscn / PitSection.tscn)

## Уровень
- `main.tscn` — уровень: ParallaxBackground, Ground, Pit, Fortification, Tower, Player+Camera, Encounter1/2, WaveTrigger, PlayersWall, MobSpawner, WaveManager, LevelController, Cannon, HUD
- `ParallaxBackground.tscn` — фон уровня: ParallaxBackground (CanvasLayer, `layer = -100` — позади мира), небо `SkyLayer`/`SkySprite` (`motion_scale (0,0)`, `scale (1.152,1.0357)` — растянуто на весь экран 1152×464, `z -10`), горы `MountLayer`/`MountSprite` (`motion_scale (0.15,0.15)`, `motion_mirroring (1000,0)`, `position.y -53.6` — низ картинки на полу (экран `y = 464` при герое на world `y = 0`), `z -5`), пустые `Layer3`–`Layer5`; пол на экране считается в SETUP.md, разд. 18
- `Tower.gd` — башня: спавн из двери, HP, разрушение (взрыв и копьё после него); группа `tower`; signal destroyed. @export: max_hp, group_size, group_interval, max_alive, activation_size, explosion_scene, spear_scene
- `Tower.tscn` — сцена башни (Visual/Body = Sprite2D `tower.png`)
- `TowerExplosion.gd` / `TowerExplosion.tscn` — взрыв башни: 5 кадров, кирпичи `brick*.png`; signals first_frame_shown (Tower гасит корпус после 1-го кадра), explosion_finished. @export: explosion_textures, frame_duration, post_animation_delay, debris_count, debris_stay_count, brick_textures, speed_min, speed_max, spin_max
- `Pit.gd` — яма из секций. signals section_filled(index), pit_completed. @export: section_count, pit_width, pit_depth; корень в группе `pits`
- `Pit.tscn` — сцена ямы (Bottom, SpikeZone, Visual — рисунок ямы `Sprites/background/pit.png`, Sections)
- `PitSection.gd` — ячейка ямы: ловит труп, гасит смерть, включает пол; signal filled(index)
- `PitSection.tscn` — сцена ячейки (DeathZone, CatchZone, Floor)
- `MobSpawner.gd` — спавн мобов по таблице за краем экрана; группа `mobs`; signals mob_spawned, mob_died. @export: default_table, prototype_scene, spawn_margin
- `SpawnTable.gd` — взвешенная таблица спавна; `SpawnEntry.gd` — запись (mob_scene / mob_data, weight)
- `spawn_table_level1.tres` — таблица уровня 1
- `WaveManager.gd` — волны по расписанию. signals wave_started, wave_cleared, all_waves_cleared. @export: waves, common_table
- `WaveData.gd` — паспорт волны; `wave_1.tres`, `wave_2.tres`, `wave_3.tres` — волны
- `WaveTrigger.gd` — запуск волн + запор камеры и стена. @export: lock_camera, связи (wave_manager, camera, left_wall)
- `WaveTrigger.tscn` — сцена триггера укрепления
- `EncounterTrigger.gd` — засада: спавн 1–2 мобов. @export: count, spawn_interval, once, spawn_table
- `EncounterTrigger.tscn` — сцена засады
- `LevelController.gd` — исход забега. signals level_won, level_failed(reason). @export: fail_reload_delay, corpse_reserve, decay_chance_when_pit_full; get_max_corpses(), can_spawn_corpse(), is_any_pit_full() (подписка на pit_completed ям)
- `ArtScale.gd` — единый масштаб арта (hero_scale / scale_of) — утилита

## Утилиты
- `DeathBurst.gd` — разлёт частей на обломки при смерти героя. @export: debris_scene, speed_min/max, debris_layer/mask
- `Debris.tscn` — обломок (RigidBody2D, слой 7)
- `DebugKeys.gd` — единый выключатель отладочных клавиш (ENABLED)
- `MobDeathBurst.gd` — разлёт частей моба вместо трупа при исчерпании лимита (обломки моба падают сквозь землю и гаснут за экраном)

## Слои столкновений (project.godot)
1 игрок, 2 враги, 3 земля и стены, 4 снаряды, 5 тела, 6 замороженные тела (не используется),
7 обломки (обломки смерти, кирпичи башни, копьё-находка), 8 предметы, 9 башня. Бит слоя = 2^(номер−1).
Маски сцен — docs/SETUP.md, разд. 1.

## Управление (project.godot → Ввод)
move_left — A / ←, move_right — D / →, shoot — ЛКМ, interact — E.
Отладка (только при DebugKeys.ENABLED / флагах): F1 — спавн моба, F2 — волны, F3 — урон башне.

## Группы (names)
player — герой; hud — HUD героя (сердечки); enemies — враги; mobs — все заспавненные мобы; corpses — трупы; carryables — носимые
(трупы, пушка, копьё); tower — башня; mob_spawner, wave_manager, level_controller — узлы уровня;
camera — камера; wave_wall — стена волн; pits — ямы (для расчёта лимита трупов).


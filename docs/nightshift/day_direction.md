# Night Shift: режиссура дня

**Единственная авторская точка входа:** `scripts/nightshift/day_config.gd`, словарь `DAYS`.
Дни идут подряд. В текущем кандидате добавлен третий день «Контрольная связь»: меню тестов и переход после завершения второго учитывают его автоматически. Приведённые ниже примеры — формы авторской конфигурации, а не полный текст фактической главы.

## Структура

```gdscript
3:{
 "title":"Контрольная связь",
 "duration_minutes":20, # пример, не фактический третий день
 "mission":{
  "activity":"Солитер", "games":["freecell"], "loan":"cards",
  "required":2, "call_after":4.0,
  "rewards":[15,25,40], "default_reward":15, "failure_fraction":0.5,
  "brief":"Сегодня требуется дважды выиграть в солитер. Доложите.",
  "report":"Доклад принят."
 },
 "calls":[
  {"id":"warning", "time":"02:00", "caller":"Начальство",
   "text":"Сегодня будьте особенно внимательны.", "answer":"Принято.", "until":"02:25"}
 ],
 "radio":[
  {"id":"control", "time":"02:15", "caller":"Палыч", "text":"Проверка связи, приём.",
   "duration":8.0, "condition":{"event":"warning","result":"answered"}},
  {"id":"missed", "time":"02:20", "caller":"Палыч", "text":"Дежурный, вы на связи?",
   "condition":{"event":"warning","result":"missed"}, "expires_after":40.0}
 ],
 "enemies":{
  "timeline":[{"id":"roof_story","kind":"coordinator","time":"02:30"}]
 },
 "weather":{"mode":"scripted","initial":"clear","changes":[
  {"time":"00:00","state":"rain"}, {"time":"02:30","state":"storm"},
  {"time":"06:00","state":"clear"}
 ]}
}
```

`duration_minutes` задаётся независимо для каждого дня, любое целое число
от 1 до 1440 минут (технический предел существующего режиссёра — 24 реальных
часа). Например, 1000 минут полностью поддерживаются; если поле опущено,
смена длится 14 минут. Текущие Дни 1–3 по-прежнему по 14 минут.
Для будущего пасьянса достаточно одной строки `"duration_minutes":24`.

**Новые смены другой длительности не растягивают ночь.** Фиксированный
гражданский профиль 2: 20:00–09:00 за 14 реальных минут с той же ночной
кривой, 09:00–20:00 за 10 минут; полный цикл 24 минуты. Дополнительные
сутки повторяются, реальная смена заканчивается строго по таймеру (а не
обязательно в 09:00). 1000 минут — 41 полный цикл и 16 минут, конец в 11:12.
Астрономические данные исходной ночи неизменны; дневной возврат циклически
замыкает свет, солнце, звёзды и Луну (см. SCIENCE-CREDITS). Квартирные сутки
не меняются. Сохранения с историческими профилями 0/1 не переинтерпретируются.
Длительность и профиль фиксируются при создании смены, а не при загрузке.

Время `HH:MM` по умолчанию относится к первому циклу от 20:00. Дополнительный
`"cycle":1` назначает то же время следующему 20:00–20:00 циклу (индексация с
нуля); работает для звонков, радио, погоды и событий противников.
При необходимости у звонка с `until` можно задать `until_cycle`. Числовое
`at`, длительность реплик и `expires_after` — абсолютные активные секунды,
не растягиваются. Противники дискретны по реальным секундам и никогда не
назначаются раньше заданного времени (округление вперёд менее секунды).
Нельзя назначать физическую сцену за пределами слишком короткой смены:
режиссёр отвергает невозможное расписание.

Обычный бюджет воров растёт пропорционально реальному времени, а случайные
координатор/инфестация сохраняют заданную вероятность на смену. До пяти
одновременных актёров, даже при сотнях визитов; IDs не конфликтуют с радио
и разведчиками. Случайные прогнозы погоды теперь детерминированы на каждый
полный цикл; физические интервалы и усталость имеют обычный темп.
Старые 12/14/16/24-минутные и ранее сохранённые растянутые конфиги сохраняют
свои исходные таймеры и расписания.

A short variant inherits **only** the previous mission (including its payout,
loan and briefing), not its duration, while defining a fresh narrative schedule:

```gdscript
3:{"title":"Контрольная связь", "mission_from":2,
 "calls":[{"id":"warning","time":"02:00","text":"Будьте внимательнее","answer":"Принято"}],
 "enemies":{"timeline":[{"id":"roof","kind":"coordinator","time":"02:30"}]}}
```

`mission` may then patch any inherited mission fields. `mission_from` must
point to an earlier authored day; weather, enemies and communications never
inherit implicitly.

## Supported fields, defaults and semantics

* `title` governs chapter card and technical menu.
* `mission` contains `activity`, eligible game IDs `games`, issued kit `loan`,
  `required` wins, `call_after` (active seconds after check-in), `brief`,
  `report`, permitted `rewards`, `default_reward`, and failed shift
  `failure_fraction`. Existing game/kit providers only; rules and payouts
  still go through their real victory/physical checkout. Company-safe models
  currently exist for the Fifteen case and the 104-card carton; mismatched
  or unknown kit/game IDs are authoring errors. A card game whose existing
  victory signal carries zero prize needs explicit `reward_unpriced_win:true`
  to use `default_reward`; default day behavior is unchanged. The mission spec is
  snapshotted for the watch. Legacy records without spec use immutable V1_DAYS
  and are upgraded on restore; never edit V1_DAYS when authoring new chapters.
* `calls`: list of `id`, `time` (or `at`), `caller`, `text`, optional `answer`
  (authored hero reply, not a dialogue-choice menu), `until` (civil clock)
  or `expires_after` (active seconds), and `condition`. Default caller is
  Начальство, default expiration is the end of watch. Pending calls queue;
  the mandatory assignment and terminal checkout retain priority. Incoming
  narrative calls precede optional outbound reports/code repeat. The actual
  physical rotary phone animates and plays the existing recorded mumbling;
  no remote answer or extra duplicate phone.
* `radio`: same `id`, `time`/`at`, `caller`, `text`, `until`/`expires_after`,
  `condition`; `duration` (seconds of caption; default 8), default caller
  Thrashers Radio, expiration default 30 active seconds after appointment.
  Uses the existing real spatial radio voice. Ordinary actual raid warning
  has priority, narrative dispatch waits for a free voice. Nearby audible
  captions only; existing randomized casual radio chatter is preserved.
* Communications `condition`: `{ "event":"other_id", "result":"answered" }`
  with `answered`, `missed`, `broadcast`, `skipped`, optionally
  `mission_phase` (`awaiting`, `ringing`, `assigned`, `reported`). Scheduled
  time is the earliest time; conditional events wait for prerequisite until
  expiration, and are skipped if prerequisite resolves to the opposite
  result. Unknown references, duplicate IDs and cycles are invalid. No
  arbitrary method calls/eval in day data. Maximum 64 narrative entries.
* `enemies`: reuses `enemy_director_profiles.gd`, no new actor supervisor.
  `policies` for `thief`, `raccoons`, `observer`, `coordinator` with
  `mode` (`legacy`/`directed`), `enabled`, `chance`, `min_count`, `max_count`,
  `earliest`/`latest` (active seconds) or `earliest_time`/`latest_time`
  (civil clock), optional `route_id`, and `options`. `timeline` rows have
  `id`, `kind`, `time` or `at`, `count` (default 1; raccoons require 2–25),
  `route_id`, `options` (e.g. encounter style). The actual dangerous rooftop
  scout (radio interference, flashlight counter, conditional blackout and
  reserved theft wave) is `coordinator`. The legacy `observer` (old saves/fixtures only, not for new chapters) is a scenic
  actor; authored rows with no route default to the neighboring tenement
  rooftop, not a random yard route. For a guaranteed coordinator, ensure
  enough ordinary future appointments; e.g. after 02:30, directed thief
  rows at 03:45 and 06:00 satisfy the initial reservation window. Explicit
  observer/raccoon or
  coordinator appointment switches that kind to directed, unless an
  explicitly authored policy says otherwise. Existing ordinary thieves stay
  classic unless explicitly overridden. Scripted thief rows require directed
  thief policy, which replaces old quotas; combine authored rows with seeded
  random count/chance in the same policy. Existing physical caps, spacing and
  coordination budgets still apply, see `enemy_director.md`. An appointment
  is due at the time, physical spawn may wait for its actor slot. Enemy
  dependencies remain the existing encounter state machine (not arbitrary
  communication result conditions).
* `weather`: `mode:random` = unmodified seeded forecast; `mode:scripted`
  with `initial` and sorted `changes` (same time/at syntax, each `state` in
  `clear`, `rain`, `storm`); both rain onset and drying use actual existing
  transitions and already warmed resources. Max 64 changes, no duplicate
  timestamps. Storm strikes are seeded and limited to storm intervals.

Day 1 retains its Fifteen mission. New Day 2 watches issue Mastermind (4 positions,
6 colors, 10 guesses, one win, 15 per win). Both have empty scripted
communications, ordinary legacy enemy profile, and random weather. Frozen
old Day 2 solitaire missions remain valid until the current shift is finished.
The optional mission `variant` locks just the issued puzzle, not personal
practice kits; `reward_unpriced_win` pays a configured sum on a real win.
Existing short/long in-progress shifts without a timeline do not get newly
inserted story events. The compiled communication statuses, enemy plan and
weather script are durable save data. No per-frame random re-rolls, no
separate clock, no extra actor squad for fiction. Pausing pauses watch time.
New day texts for newspaper/handover remain authored by their own existing
physical readers; no new issue is claimed for a not-yet-authored day.

## Reuse and tests

`DayConfig` is the declarative authoring registry. `DayDirector` owns only
narrative queue status; `EnemyDirector` and `GuardWeather` remain the
respective authoritative simulations. `GuardNight` delegates civil/inverse
clock math to `GuardShiftPolicy`. Phone uses the existing `CampaignHud`,
`guard_free_look` reach and real handset; radio uses `GuardChatter`, the
existing supply voice and caption; mission uses `Campaign`, `CampaignLoan`,
existing ledger. The production Day 3 is only the entry in `DayConfig.DAYS[3]`; the other schedule examples and isolated fixtures remain tests.

```sh
godot --headless --path . --script res://tests/nightshift/day_director.gd
godot --headless --path . --script res://tests/nightshift/day_weather_script.gd
godot --headless --path . --script res://tests/nightshift/day_radio_live.gd -- --nightshift-test
godot --headless --path . --script res://tests/nightshift/story_phone_live.gd -- --nightshift-test
```

## Ветвистые разговоры: телефон, радио, будущие NPC

`DialogueGraph` (`scripts/systems/dialogue_graph.gd`) — общий независимый
движок. У события `calls` или `radio` можно вместо фиксированного `answer`
описать дерево/граф `dialogue`. Старый формат `text` + `answer` работает
без изменений; одноуровневый `choices` — короткая форма, где каждый ответ
завершает разговор. Текст первого узла полного графа становится первой
репликой, поле события `text` можно опустить.

```gdscript
{"id":"boss_report", "time":"02:00", "caller":"Начальство",
 "dialogue":{"start":"greeting", "nodes":{
   "greeting":{"text":"Сторож, всё в порядке?", "choices":[
     {"id":"fine", "text":"Да, всё тихо.", "next":"check"},
     {"id":"strange", "text":"Был странный шум.", "next":"details"}]},
   "check":{"text":"Не расслабляйтесь. Отбой."},
   "details":{"text":"Что именно слышали?", "choices":[
     {"id":"roof", "text":"На крыше.", "next":"roof_reply"},
     {"id":"yard", "text":"Во дворе.", "next":"yard_reply"}]},
   "roof_reply":{"speaker":"Диспетчер", "text":"Мы проверим. Оставайтесь на связи.", "next":"end"},
   "yard_reply":{"text":"Проверьте окна и мешки.", "next":"end"},
   "end":{"text":"Принято. До связи."}}}}
```

Для `radio` тот же граф, например:

```gdscript
{"id":"palych_radio", "time":"02:15", "caller":"Палыч", "expires_after":100,
 "dialogue":{"start":"q", "nodes":{
  "q":{"text":"Седьмой, принимаешь?", "choices":[
    {"id":"copy", "text":"Принимаю.", "next":"good"},
    {"id":"bad_signal", "text":"Связь плохая.", "next":"retry"}]},
  "good":{"text":"Тогда до связи.", "duration":4},
  "retry":{"text":"Повторяю сообщение.", "next":"good", "duration":6}}}}
```

- Узлы: стабильный ID, `speaker` (необязательно, по умолчанию caller),
  `text`, `choices` / `next`, `duration` (опционально для радио и удалённого завершения), `end:"remote"` (финальная реплика; другая сторона сама кладёт трубку).
  `choices` состоит из `{id,text,next}`. Пустой `next` завершает выбранную
  ветку. Узел без choices и без next — финальная реплика; узел с next —
  следующая реплика без решения игрока. Телефон показывает «Продолжить», кроме `end:"remote"`, когда часы смены сами завершают разговор даже вне поля взгляда;
  радио проходит такие узлы автоматически после длительности реплики.
  Склеивать и разветвлять пути можно без дублирования узлов. До 64 узлов,
  до 6 вариантов на узел; на день до 256 узлов и 1 MiB текста; неизвестные ссылки, недостижимые узлы, циклы и
  повторные ID ответов отвергаются до создания смены. Длительные тексты лучше
  разбивать на главы/узлы; компактный UI прокручивает длинные варианты.
- Ответ — только решение игрока через настоящее физическое устройство.
  Телефон сохраняет позицию при уходе из зоны и предлагает «Продолжить
  разговор». Радио принимает выбор только у приёмника; старый голос
  прерывается, звучит реальный записанный squelch, затем следующая реплика.
  Реальное предупреждение о налёте приоритетно; оно завершает прерванный
  диалог без выдуманного ответа. Радиодиалог по умолчанию ожидает 90 активных
  секунд (или `until`/`expires_after`), телефон до конца смены, если не задан
  предел. Пауза замораживает часы.
- Выбранный путь, текущий узел, последовательность выбора, отметка первого
  проигрывания реплики и завершение сериализуются. Не повторяем уже
  начатую/произнесённую реплику на reload; не теряем ещё не начатую.
- В следующих событиях можно проверять конкретный ответ:
  `{ "condition":{"event":"boss_report","choice":"roof"} }`.
  Дополнительно допустимо `result:"answered"` или `result:"broadcast"`.
  Если выбрана другая ветка и диалог завершён, связанное событие пропускается;
  если ещё можно выбрать требуемый ответ, оно ждёт до срока. `ended_by` позволяет различать `remote`, `player`, `expired`, `interrupted`, `completed`. Игрок может физически положить трубку или завершить связь на рации без фиктивного выбора. Зависимость
  касается текущей смены; перенос сюжетных флагов между главами в будущем
  использует тот же граф, но отдельное состояние кампании пока не введено.
- `DialogueChoices` — одна компактная, ограниченная по высоте панель
  вариантов с прокруткой, и для рации, и для телефона. Не новый модальный
  экран и не отдельная система управления. Граф сам не привязан к сцене и
  пригоден для будущего диалога с NPC, когда будет добавлен его адаптер.
- В текущих днях 1–2 новых авторских разговоров нет. Тестовые графы живут
  только в `tests/nightshift/dialogue_graph.gd`, `story_phone_graph_live.gd`
  и тесте реальной рации. Сохранения director schema1 сохраняют старые
  фиксированные ответы; новый план schema2 содержит графы при их наличии.


## Глава 3: Контрольная связь

Задание третьего дня — Lights Out 4×4: один раз погасить все 16 ламп,
$15 за каждую победу и доклад. Дефолтная сложность — 2, решаемый
расклад с целевой минимальной длиной 4 хода. День 2 после успешного
доклада переходит на День 3; после третьего дня пока повторяется третий.
Случайная погода и обычный бюджет воров не заменяются новым профилем.

- 21:30 — знакомство с Палычем, два ответа игрока, короткий разговор.
- 02:00 — звонок Палыча с предупреждением обратить внимание на крыши,
  две ветки ответа и физическое завершение разговора со стороны звонящего.
- 02:30 — гарантированное назначение обычного координатора на одной из
  шести существующих точек крыш соседних домов. Это тот же тип события,
  что у редкого координатора обычной смены: записанная радиопомеха,
  возможность спугнуть фонарём и при игнорировании — диверсия с отключением
  электричества и скоординированной волной из двух обычных визитов.
  Гарантия заменяет случайный бросок, не добавляет второго NPC и не меняет
  общую численность воров. Если случайный график был слишком ранним,
  только последние необходимые назначения сдвигаются в допустимое
  окно; слишком короткий конфиг с невозможной волной отклоняется явно.
  Назначение не телепортирует персонажа в видимую точку: реальное
  появление зависит от доступной ёмкости сцены и видимости входа.
- Новая газета (восемь статей) и третья запись в физическом блокноте.
  Палыч говорит утверждённой записью неразборчивой речи CC0; субтитры
  являются авторским текстом, а не расшифровкой записи. Начальство
  использует прежний звук без изменений.

Дни 1–2, их формулировки, выплаты, график обычных визитов и прежние
материалы чтения не изменены. Проверка: `day_director.gd`,
`technical_day_menu_live.gd`, `day3_story_live.gd`.

### Day 0 — home prologue

The first play of a new profile (including the first Start Game press) is an
apartment chapter, not a paid watch. Its durable value-only state is
`{schema:1, phase:"bed", clock_hour:9.0}`. Its ordered milestones are
`bed → unread → ringing → hired → complete`. The real apartment interaction
commits each milestone; exit is rejected until complete. The phone call is
not marked finished until the dialogue finishes. The saved prologue is
removed when the first real shift is created. The ordinary Day 1 Fifteen
mission, loan, guard warmup and check-in remain unchanged. Existing saves
without the prologue field continue as before.

The main menu offers Continue Story while the prologue is saved. The
technical menu includes Day 0 as a disposable in-memory profile, using the
same apartment and then the same first watch. Its progress never writes to the
normal save. The apartment civil clock remains separate from the watch clock.

The home correspondence and remote-ending call are authored in
`scripts/nightshift/apartment_story_data.gd` (MAIL, LETTER_CALL_DELAY, CALL_GRAPH).
`apartment_crt.gd` draws a retained TUI on the actual curved screen; tapping the last
page acknowledgement marks the letter read, while opening the inbox/first page does
not. The physical phone uses the existing recorded bell, pickup, mumbling and hangup.
The existing guard eyelid shader is shared with the bed pose; camera/touch ownership
remains on the apartment controller.

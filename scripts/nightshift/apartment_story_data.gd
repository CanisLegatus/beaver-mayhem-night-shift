extends RefCounted
## Fictional apartment correspondence/call authored separately from the CRT
## and location input. Later residential story events can supply other data.
const MAIL:={
 "id":"day0_friend_job",
 "sender":"Богдан",
 "subject":"Есть подработка",
 "pages":[
  "Привет!\n\nВчера ты сказал, что за квартиру второй месяц не платишь. Потом прикидывал, на сколько дней ещё хватит макарон. А на моё «как ты?» ответил: «Нормально».\n\nОдолжить ещё я сейчас не могу. Зато нашёл кое-что для тебя.",
  "В EvoCorp ищут ночного сторожа. Говорят, сиди да присматривай за складом, платят без задержек. На первое время, думаю, сгодится.\n\nЯ уже отправил им твоё резюме. Прости, что без спроса. Не могу больше делать вид, что у тебя и правда всё нормально.\n\nДай знать, если позвонят.\nБогдан."
 ]
}
const LETTER_CALL_DELAY:=1.15
const CALL_DURATION:=5.15
const CALL_GRAPH:={"start":"hire","nodes":{"hire":{"speaker":"EvoCorp","text":"Вы приняты. Прибудьте на объект завтра к двадцати часам.","duration":CALL_DURATION,"end":"remote"}}}

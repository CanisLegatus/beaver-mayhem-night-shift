extends RefCounted
## Chess lobby presets and common standalone match settlement. The wallet
## records only fictional in-game cash; persistent/multi-seat pots own their
## distinct settlement and save policies.
const ELO_MIN:=1320
const ELO_MAX:=3190
const ELO_STEP:=10
const BRACKETS:=[1600,1900,2200,2600]
const MIN_STAKES:=[5,20,50,100,200]

static func opponent_index(elo:int)->int:
 for i in range(BRACKETS.size()):
  if elo<BRACKETS[i]:return i
 return BRACKETS.size()

static func minimum(elo:int)->int:
 return MIN_STAKES[opponent_index(elo)]

static func valid(elo:int,wager:int,wallet:int)->bool:
 return elo>=ELO_MIN and elo<=ELO_MAX and wager>=minimum(elo) and wager<=wallet

static func payout(held:int,result:String)->int:
 if held<=0:return 0
 if result=="win":return held*2
 if result in ["draw","void"]:return held
 return 0


## Settle the actual still-held stake exactly once. Clear its existing owner
## field before crediting the wallet, so another terminal/cancel callback can
## never repeat the payout. Callers own result semantics, stake debit,
## pending request fields and the room-specific lifecycle/feedback.
static func settle_held(holder:Object,field:StringName,wallet:Object,result:String)->int:
 if not is_instance_valid(holder) or not is_instance_valid(wallet):return 0
 var amount:int=int(holder.get(field))
 if amount<=0:
  holder.set(field,0)
  return 0
 var credit:=payout(amount,result)
 holder.set(field,0)
 if credit>0:wallet.money+=credit
 return credit

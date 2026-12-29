-- Run from repository root with Lua 5.1+:
-- lua Testing/Model_Tests/Run_Farm_Biosecurity.lua

dofile("Farm_Biosecurity/scripts/core/Config.lua")
dofile("Farm_Biosecurity/scripts/core/DiseaseModel.lua")
dofile("Farm_Biosecurity/scripts/core/Quarantine.lua")
dofile("Farm_Biosecurity/scripts/core/Hygiene.lua")
dofile("Farm_Biosecurity/scripts/core/BiosecurityScore.lua")
dofile("Farm_Biosecurity/scripts/core/Simulation.lua")

local root=AgriSystemsFarmBiosecurity
local function near(a,b) assert(math.abs(a-b)<0.0001,string.format("expected %.4f, got %.4f",b,a)) end

local config=root.Config.validate({disease={baseRate=5,arrivalRisk="x"}})
near(config.disease.baseRate,1)
near(config.disease.arrivalRisk,0.1)

local risk,accepted=root.DiseaseModel.evaluateExposure(1,1,1,1,1,0.5,0.25)
near(risk,0.5)
assert(accepted)
local disease=root.DiseaseModel.applyExposure(root.DiseaseModel.createGroupState("group-A"),"respiratory",risk)
assert(disease.status=="incubating")
disease=root.DiseaseModel.advance(disease,24)
assert(disease.status=="infectious")
disease=root.DiseaseModel.advance(disease,120)
assert(disease.status=="recovering")
disease=root.DiseaseModel.advance(disease,72)
assert(disease.status=="recovered")

local quarantine=root.Quarantine.createState("group-A",0,48)
quarantine=root.Quarantine.setHygieneCompliance(quarantine,true)
quarantine=root.Quarantine.requestRelease(quarantine)
assert(root.Quarantine.advance(quarantine,24).active)
assert(not root.Quarantine.advance(quarantine,48).active)

local hygiene=root.Hygiene.createState()
hygiene=root.Hygiene.setLoad(hygiene,"barn-door",0.5,0.8,1)
local disinfected
hygiene,disinfected=root.Hygiene.disinfect(hygiene,"barn-door",0.75,0.2,10,0.25,1)
assert(not disinfected)
hygiene=root.Hygiene.cleanDirt(hygiene,"barn-door",0.8,1)
hygiene,disinfected=root.Hygiene.disinfect(hygiene,"barn-door",0.75,0.2,10,0.25,1)
assert(disinfected)
near(root.Hygiene.getSurface(hygiene,"barn-door",1).contamination,0.8)
local completed
hygiene,completed=root.Hygiene.completeDisinfection(hygiene,"barn-door",10.24,1)
assert(not completed)
hygiene,completed=root.Hygiene.completeDisinfection(hygiene,"barn-door",10.25,1)
assert(completed)
near(root.Hygiene.getSurface(hygiene,"barn-door",1).contamination,0.2)

disease=root.DiseaseModel.advance(disease,700,720)
assert(disease.status=="recovered")
assert(root.DiseaseModel.advance(disease,20,720).status=="susceptible")

local weights=config.scoreWeights
assert(root.BiosecurityScore.calculate({quarantine=1,disease=1,barnHygiene=1},weights)==100)
assert(root.BiosecurityScore.calculate({barnHygiene=1},weights)==100,"unmeasured components must not count")

-- Simulation
local Sim=root.Simulation
config=root.Config.createDefaults()
local function never() return 0.999 end
local function always() return 0 end
local function status(record) return Sim.getDisease("X",record).status end
-- Gives the first animals of a cohort an illness.
local function infect(record,count,name,hours,severity)
    for i=1,count do
        record.animals[i].disease={groupId="X",status=name,diseaseId="respiratory",elapsedHours=hours,severity=severity}
    end
end

local adopted=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,true)
assert(adopted.groups.COW.quarantine==nil and status(adopted.groups.COW)=="susceptible" and #adopted.groups.COW.animals==10)
local state,changed=Sim.addCohorts(adopted,{COW=10,PIG=5},0,config,always,false)
assert(changed and state.groups.PIG.quarantine.active and state.groups.PIG.animals[1].disease.status=="incubating")
assert(state.groups.PIG.animals[2].disease.status=="susceptible","one arrival infects the whole group")
assert(adopted.groups.PIG==nil,"input state was modified")
state,changed=Sim.addCohorts(state,{COW=10,PIG=5},0,config,always,false)
assert(not changed)

-- A clean healthy barn stays healthy whatever the dice say, a neglected one does not.
local healthy=adopted
for hour=1,200 do
    healthy.hygiene=root.Hygiene.setLoad(healthy.hygiene,"barn",0,0)
    config.hygiene.dirtPerHour,config.hygiene.dirtPerHourFullBarn,config.animals.dirtPerHour=0,0,0
    healthy=Sim.advanceHour(healthy,hour,config,always)
end
config=root.Config.createDefaults()
assert(status(healthy.groups.COW)=="susceptible","spontaneous infection")
local neglected=adopted
for hour=1,200 do neglected=Sim.advanceHour(neglected,hour,config,never) end
assert(Sim.getBarn(neglected).dirt>0.5 and status(neglected.groups.COW)=="susceptible")
assert(Sim.advanceHour(neglected,201,config,always).groups.COW.animals[1].disease.diseaseId=="digestive")
local first,second=neglected.groups.COW.animals[1].dirt,neglected.groups.COW.animals[2].dirt
assert(first>0.5 and first~=second,"all animals get dirty alike")

-- Infection passes from the sick cohort to the healthy one, not without luck.
for hour=1,30 do state=Sim.advanceHour(state,hour,config,never) end
assert(Sim.getNumSick(state.groups.PIG)==1 and Sim.getBarn(state).contamination>0)
assert(status(state.groups.COW)=="susceptible")
assert(Sim.advanceHour(state,31,config,always).groups.COW.animals[1].disease.status=="incubating")

-- Quarantine ends only on request, after its time and once the cohort is healthy.
state=Sim.runAction(state,"requestRelease","PIG",31,config)
local releasedAt
for hour=31,400 do
    if hour%24==0 then state=Sim.runAction(state,"cleanBarn",nil,hour,config) end
    state=Sim.advanceHour(state,hour,config,never)
    if state.groups.PIG.quarantine==nil and releasedAt==nil then
        releasedAt=hour
        assert(status(state.groups.PIG)=="recovered","sick cohort released")
    end
end
assert(releasedAt~=nil and releasedAt>48,"quarantine never released")
local _,done=Sim.runAction(state,"startQuarantine","PIG",400,config)
assert(done)
_,done=Sim.runAction(state,"startQuarantine","SHEEP",400,config)
assert(not done)
_,done=Sim.runAction(state,"unknown","PIG",400,config)
assert(not done)

-- Disinfection needs a clean barn and one hour.
state=Sim.createState()
state.hygiene=root.Hygiene.setLoad(state.hygiene,"barn",0.5,0.8)
state,done=Sim.runAction(state,"disinfectBarn",nil,10,config)
assert(not done)
state=Sim.runAction(state,"cleanBarn",nil,10,config)
state,done=Sim.runAction(state,"disinfectBarn",nil,10,config)
assert(done and not Sim.canRunAction(state,"disinfectBarn",nil,config))
state=Sim.advanceHour(state,11,config,never)
assert(Sim.getBarn(state).contamination<0.13)

-- Treatment is paid per infectious animal, shortens the illness and lowers the loss of output.
local sick=Sim.addCohorts(Sim.createState(),{COW=10,PIG=30},0,config,always,true)
assert(Sim.getProductivity(sick,config)==1)
infect(sick.groups.COW,4,"infectious",10,0.6)
-- Output falls with the severity down to nothing, a badly sick animal has no offspring.
assert(math.abs(Sim.getProductivity(sick,config)-(1-4/40))<0.001)
assert(math.abs(Sim.getFertileShare(sick,"COW",config)-0.6)<0.001 and Sim.getFertileShare(sick,"PIG",config)==1)
assert(math.abs(Sim.getFertileShare(sick,nil,config)-0.9)<0.001)
local mild=Sim.validateState(sick)
infect(mild.groups.COW,4,"infectious",10,0.1)
assert(Sim.getFertileShare(mild,"COW",config)==1 and math.abs(Sim.getProductivity(mild,config)-(1-4*0.2/40))<0.001)
assert(Sim.getCost(sick,"treatGroup","COW",config)==100 and Sim.getCost(sick,"treatGroup",nil,config)==0)
assert(not Sim.canRunAction(sick,"treatGroup","PIG",config))
-- Only the vet's diagnosis allows a treatment, and it ends with the illness.
assert(not Sim.canRunAction(sick,"treatGroup","COW",config))
assert(not Sim.canRunAction(sick,"examineGroup","PIG",config))
local known,seen=Sim.runAction(sick,"examineGroup","COW",10,config)
assert(seen and known.groups.COW.diagnosed and known.log[1].name=="examineGroup" and known.log[1].cost==80)
assert(not Sim.canRunAction(known,"examineGroup","COW",config))
sick=known
local treated,ok=Sim.runAction(sick,"treatGroup","COW",10,config)
assert(ok and status(treated.groups.COW)=="recovering" and status(sick.groups.COW)=="infectious")
assert(Sim.getProductivity(treated,config)>Sim.getProductivity(sick,config))
local healed=treated
for hour=11,46 do healed=Sim.advanceHour(healed,hour,config,never) end
assert(status(healed.groups.COW)=="recovered" and not healed.groups.COW.diagnosed)
assert(healed.log[1].name=="recovered")

-- Dead animals raise the germ load until somebody pays for the pickup.
local dead=Sim.killAnimal(Sim.addCohorts(Sim.createState(),{COW=3},0,config,always,true),"COW",1)
assert(dead.carcasses==1 and Sim.getCost(dead,"removeCarcasses",nil,config)==60)
dead=Sim.advanceHour(dead,1,config,never)
assert(Sim.getBarn(dead).contamination>0.01)
dead,done=Sim.runAction(dead,"removeCarcasses",nil,1,config)
assert(done and dead.log[1].cost==60)
assert(dead.carcasses==0 and dead.log[1].count==1 and not Sim.canRunAction(dead,"removeCarcasses",nil,config))
for hour=2,20 do dead=Sim.runAction(dead,"examineGroup","COW",hour,config); dead=Sim.runAction(dead,"startQuarantine","COW",hour,config) end
assert(#Sim.validateState(dead).log<=8)

-- Messages: one per change, none for an infection nobody can see yet.
local function names(old,new)
    local list={}
    for _,event in ipairs(Sim.getEvents(old,new,config)) do list[#list+1]=event.name end
    return table.concat(list,",")
end
local quiet=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
local incubating=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
infect(incubating.groups.COW,1,"incubating",0,0)
assert(names(quiet,incubating)=="")
local outbreak=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
infect(outbreak.groups.COW,1,"infectious",0,0.5)
assert(names(incubating,outbreak)=="outbreak" and names(outbreak,outbreak)=="")
assert(string.find(names(outbreak,quiet),"recovered")==1)
local dirty=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
dirty.hygiene=root.Hygiene.setLoad(dirty.hygiene,"barn",0.6,0)
assert(names(quiet,dirty)=="dirty" and names(dirty,quiet)=="")

state,changed=Sim.removeEmptyCohorts(adopted,{})
assert(changed and next(state.groups)==nil and state.away.COW~=nil)
local back=Sim.addCohorts(state,{COW=4},1,config,always,false)
assert(back.groups.COW.quarantine==nil and back.groups.COW.numAnimals==4 and back.away.COW==nil)
for hour=1,24 do state=Sim.advanceHour(state,hour,config,never) end
assert(state.away.COW==nil,"sold animals are remembered forever")

-- Nobody pays for a barn that shows 0 %, and a high severity does not drop by itself.
local tiny=Sim.createState()
tiny.hygiene=root.Hygiene.setLoad(tiny.hygiene,"barn",0.004,0.004)
assert(not Sim.canRunAction(tiny,"cleanBarn",nil,config) and not Sim.canRunAction(tiny,"disinfectBarn",nil,config))
assert(Sim.getBarn(Sim.advanceHour(tiny,1,config,never)).contamination==0)
assert(root.DiseaseModel.advance({groupId="A",status="infectious",diseaseId="generic",severity=1},1).severity==1)

-- Work by hand cleans one animal or the floor, for free, and needs dirt.
local work=Sim.addCohorts(Sim.createState(),{COW=3},0,config,never,true)
assert(not Sim.canRunAction(work,"brushAnimal","COW",config,1) and not Sim.canRunAction(work,"washFloor",nil,config))
for _,animal in ipairs(work.groups.COW.animals) do animal.dirt=1 end
work.hygiene=root.Hygiene.setLoad(work.hygiene,"barn",1,0.5)
local steps=0
while Sim.canRunAction(work,"brushAnimal","COW",config,2) do work,steps=Sim.runAction(work,"brushAnimal","COW",1,config,2),steps+1 end
assert(steps>=20 and steps<=30 and work.groups.COW.animals[2].dirt==0 and work.groups.COW.animals[1].dirt==1)
assert(not Sim.canRunAction(work,"washAnimal","COW",config,0) and not Sim.canRunAction(work,"washAnimal","COW",config,4))
assert(Sim.getCost(work,"washAnimal","COW",config)==0)
work=Sim.runAction(work,"scrapeFloor",nil,1,config)
near(Sim.getBarn(work).dirt,1-config.care.scrapeFloor)
near(Sim.getBarn(work).contamination,0.5)

-- A long untreated illness kills, one animal at a time; the others keep their number.
local ill=Sim.addCohorts(Sim.createState(),{COW=5},0,config,never,true)
infect(ill.groups.COW,1,"infectious",10,0.6)
ill.groups.COW.animals[4].dirt=0.7
local _,early=Sim.advanceHour(ill,1,config,always)
assert(next(early)==nil,"died too early")
ill.groups.COW.animals[1].disease.elapsedHours=100
local dead,deaths=Sim.advanceHour(ill,1,config,function() return 0.0001 end)
assert(deaths.COW==1 and dead.groups.COW.numAnimals==4 and #dead.groups.COW.animals==4 and dead.groups.COW.deaths==1)
assert(dead.groups.COW.animals[4].dirt>0.7 and Sim.getNumSick(dead.groups.COW)==0)
assert(names(ill,dead)=="died" and #ill.groups.COW.animals==5)
-- Large herds: one entry stands for several animals.
local flock=Sim.addCohorts(Sim.createState(),{HEN=300},0,config,never,true)
assert(#flock.groups.HEN.animals==60)
infect(flock.groups.HEN,6,"infectious",0,0.5)
assert(Sim.getNumSick(flock.groups.HEN)==30)
local count
flock,count=Sim.killAnimal(flock,"HEN",1)
assert(count==5 and flock.groups.HEN.numAnimals==295 and #flock.groups.HEN.animals==60)
local last=Sim.addCohorts(Sim.createState(),{COW=1},0,config,never,true)
last,count=Sim.killAnimal(last,"COW",1)
last=Sim.removeEmptyCohorts(last,{})
assert(count==1 and next(last.groups)==nil and next(last.away)==nil,"dead cohort is remembered")

print("Farm Biosecurity model tests: PASS")

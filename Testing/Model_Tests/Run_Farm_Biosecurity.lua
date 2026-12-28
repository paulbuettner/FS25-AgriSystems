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

local adopted=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,true)
assert(adopted.groups.COW.quarantine==nil and adopted.groups.COW.disease.status=="susceptible")
local state,changed=Sim.addCohorts(adopted,{COW=10,PIG=5},0,config,always,false)
assert(changed and state.groups.PIG.quarantine.active and state.groups.PIG.disease.status=="incubating")
assert(adopted.groups.PIG==nil,"input state was modified")
state,changed=Sim.addCohorts(state,{COW=10,PIG=5},0,config,always,false)
assert(not changed)

-- A healthy barn stays healthy whatever the dice say.
local healthy=adopted
for hour=1,200 do healthy=Sim.advanceHour(healthy,hour,config,always) end
assert(healthy.groups.COW.disease.status=="susceptible","spontaneous infection")
assert(Sim.getBarn(healthy).dirt>0.5)

-- Infection passes from the sick cohort to the healthy one, not without luck.
for hour=1,30 do state=Sim.advanceHour(state,hour,config,never) end
assert(state.groups.PIG.disease.status=="infectious" and Sim.getBarn(state).contamination>0)
assert(state.groups.COW.disease.status=="susceptible")
assert(Sim.advanceHour(state,31,config,always).groups.COW.disease.status=="incubating")

-- Quarantine ends only on request, after its time and once the cohort is healthy.
state=Sim.runAction(state,"requestRelease","PIG",31,config)
local releasedAt
for hour=31,400 do
    if hour%24==0 then state=Sim.runAction(state,"cleanBarn",nil,hour,config) end
    state=Sim.advanceHour(state,hour,config,never)
    if state.groups.PIG.quarantine==nil and releasedAt==nil then
        releasedAt=hour
        assert(state.groups.PIG.disease.status=="recovered","sick cohort released")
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

-- Treatment is paid per animal, shortens the illness and lowers the loss of output.
local sick=Sim.addCohorts(Sim.createState(),{COW=10,PIG=30},0,config,always,true)
assert(Sim.getProductivity(sick,config)==1)
sick.groups.COW.disease={groupId="COW",status="infectious",diseaseId="respiratory",elapsedHours=10,exposureLoad=1,severity=0.6}
assert(Sim.getProductivity(sick,config)<1 and Sim.getProductivity(sick,config)>0.8)
assert(Sim.getCost(sick,"treatGroup","COW",config)==250 and Sim.getCost(sick,"treatGroup",nil,config)==0)
assert(not Sim.canRunAction(sick,"treatGroup","PIG",config))
local treated,ok=Sim.runAction(sick,"treatGroup","COW",10,config)
assert(ok and treated.groups.COW.disease.status=="recovering" and sick.groups.COW.disease.status=="infectious")
assert(Sim.getProductivity(treated,config)>Sim.getProductivity(sick,config))
local healed=treated
for hour=11,46 do healed=Sim.advanceHour(healed,hour,config,never) end
assert(healed.groups.COW.disease.status=="recovered")

-- Messages: one per change, none for an infection nobody can see yet.
local function names(old,new)
    local list={}
    for _,event in ipairs(Sim.getEvents(old,new,config)) do list[#list+1]=event.name end
    return table.concat(list,",")
end
local quiet=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
local incubating=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
incubating.groups.COW.disease.status="incubating"
assert(names(quiet,incubating)=="")
local outbreak=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
outbreak.groups.COW.disease=sick.groups.COW.disease
assert(names(incubating,outbreak)=="outbreak" and names(outbreak,outbreak)=="")
assert(string.find(names(outbreak,quiet),"recovered")==1)
local dirty=Sim.addCohorts(Sim.createState(),{COW=10},0,config,always,false)
dirty.hygiene=root.Hygiene.setLoad(dirty.hygiene,"barn",0.6,0)
assert(names(quiet,dirty)=="dirty" and names(dirty,quiet)=="")

state=Sim.removeEmptyCohorts(adopted,{})
assert(next(state.groups)==nil)

print("Farm Biosecurity model tests: PASS")

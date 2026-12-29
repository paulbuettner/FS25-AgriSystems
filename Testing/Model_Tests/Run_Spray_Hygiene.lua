-- Run from repository root with Lua 5.1+:
-- lua Testing/Model_Tests/Run_Spray_Hygiene.lua

dofile("Spray_Hygiene/scripts/core/SprayerCondition.lua")
dofile("Spray_Hygiene/scripts/core/Config.lua")
dofile("Spray_Hygiene/scripts/core/SprayerCleaning.lua")
dofile("Spray_Hygiene/scripts/core/NozzleModel.lua")
dofile("Spray_Hygiene/scripts/core/SprayDrift.lua")
dofile("Spray_Hygiene/scripts/core/FieldContamination.lua")
dofile("Spray_Hygiene/scripts/core/StateStore.lua")

local root=AgriSystemsSprayHygiene
local function near(a,b) assert(math.abs(a-b)<0.0001,string.format("expected %.4f, got %.4f",b,a)) end

local condition=root.SprayerCondition.createState()
condition=root.SprayerCondition.applyWork(condition,2,0.5)
near(condition.condition,99)
near(condition.wear,1)
near(condition.calibration,99.5)
assert(root.SprayerCondition.getCoverageFactor(condition,0.5)<1)

local operatingCondition=root.SprayerCondition.applyOperatingTime(
    root.SprayerCondition.createState(),3600000,0.75,0.5
)
near(operatingCondition.condition,99.25)
near(operatingCondition.wear,0.75)
near(operatingCondition.calibration,99.625)

local zeroWear=root.SprayerCondition.applyOperatingTime(
    operatingCondition,3600000,0,0
)
near(zeroWear.condition,operatingCondition.condition)
near(zeroWear.wear,operatingCondition.wear)
near(zeroWear.calibration,operatingCondition.calibration)

local cleaning=root.SprayerCleaning.createState()
cleaning=root.SprayerCleaning.addResidue(cleaning,"tank","herbicide",0.8)
cleaning=root.SprayerCleaning.cleanCompartment(cleaning,"tank",0.5)
near(cleaning.residues.tank.herbicide,0.4)
near(root.SprayerCleaning.getCarryOver(cleaning,"fertilizer",{herbicide={fertilizer=0.5}}),0.2)

local cleaningConfig=root.Config.createDefaults()
local staged, action=root.SprayerCleaning.startAction(cleaning,"rinseTank",cleaningConfig,5)
assert(action ~= nil and staged.activeAction ~= nil)
near(root.SprayerCleaning.getActionCost(action),2)
local rejected=root.SprayerCleaning.startAction(staged,"flushLines",cleaningConfig,5)
assert(rejected.activeAction.name=="rinseTank")
staged=root.SprayerCleaning.advanceAction(staged,29999,cleaningConfig)
assert(staged.activeAction ~= nil)
staged, action=root.SprayerCleaning.advanceAction(staged,1,cleaningConfig)
assert(action ~= nil and staged.activeAction == nil)
near(staged.residues.tank.herbicide,0.2)

-- Spraying builds up residues and blockage; cleaning filters clears both.
local Cleaning,Condition=root.SprayerCleaning,root.SprayerCondition
local sprayed=Cleaning.createState()
for _=1,3600 do sprayed=Cleaning.applySpraying(sprayed,"HERBICIDE",1000,cleaningConfig.residue) end
assert(sprayed.residues.tank.HERBICIDE>0.4 and sprayed.residues.tank.HERBICIDE<0.5)
near(Cleaning.getForeignResidue(sprayed,"HERBICIDE"),0)
assert(Cleaning.getForeignResidue(sprayed,"FERTILIZER")>1)
assert(Cleaning.getTotalResidue(Cleaning.applySpraying(nil,nil,1000,cleaningConfig.residue))==0)
assert(Condition.getAverageBlockage(Condition.createState())==nil)
near(Condition.getAverageBlockage(Condition.applyBlockage(Condition.createState(),1,3600000,4,1)),8)
local blocked=Condition.applyBlockage(Condition.createState(),1,3600000,4,0)
near(Condition.getAverageBlockage(blocked),4)
near(Condition.getAverageBlockage(Condition.cleanNozzles(blocked,0.5)),2)
assert(Cleaning.canStartAction(Cleaning.createState(),"cleanFilters",4))
assert(not Cleaning.canStartAction(Cleaning.createState(),"rinseTank",4))

local recommended=Cleaning.addResidue(Cleaning.createState(),"lines","HERBICIDE",0.5)
assert(Cleaning.getRecommendedAction(recommended,20)=="flushLines")
assert(Cleaning.getRecommendedAction(recommended,80)=="cleanFilters")
assert(Cleaning.getRecommendedAction(Cleaning.createState(),4)==nil)

-- Nozzles fail one after another, never all at once, and a single effect only sputters.
local Nozzle=root.NozzleModel
local function countSpraying(count,blockage,replaced)
    local working,sputtering=0,0
    for place=1,count do
        local on=0
        for time=0,1300,100 do if Nozzle.isSpraying(place,place,blockage,replaced,time,count>1) then on=on+1 end end
        if on==14 then working=working+1 elseif on>0 then sputtering=sputtering+1 end
    end
    return working,sputtering
end
assert(countSpraying(24,0)==24)
local working,sputtering=countSpraying(24,50)
assert(working>4 and working<18 and sputtering>0)
assert(countSpraying(24,90)<working)
near(Nozzle.getFailedShare(1,24,0),0)
near(Nozzle.getFailedShare(1,24,100),1)
assert(not Nozzle.hasSymptoms(1,24,0) and Nozzle.hasSymptoms(1,24,30))
working,sputtering=countSpraying(1,100)
assert(working==0 and sputtering==1)
-- A wide part of the spray stops when half of its nozzles have failed.
assert(not Nozzle.isSpraying(1,12,95,nil,0,true) and Nozzle.isSpraying(1,12,0,nil,0,true))

-- Places cover the boom from end to end in both directions.
local first,last=Nozzle.getPlaces(-18,18)
assert(last-first+1==36 and Nozzle.getPlaces(18,-18)==first)
for _,ends in ipairs({{-18,18},{18,-18},{3.4,-9.7},{0,0.2}}) do
    local all=Nozzle.getWorkingParts(ends[1],ends[2],0)
    assert(#all==1 and all[1][1]==0 and all[1][2]==1,"gap in a clean boom")
    assert(#Nozzle.getWorkingParts(ends[1],ends[2],100)==0)
end
local covered=0
for _,part in ipairs(Nozzle.getWorkingParts(-18,18,50)) do
    assert(part[1]>=0 and part[2]<=1 and part[1]<part[2])
    covered=covered+part[2]-part[1]
end
near(covered,1-Nozzle.getFailedShare(first,last,50))

-- A replaced nozzle works again until it has blocked itself. Cleaning keeps this lead.
local boom=Condition.setNozzleBlockage(Condition.createState(),1,60)
local bad=first
while not Nozzle.hasFailed(bad,60) do bad=bad+1 end
boom=Condition.replaceNozzle(boom,bad)
assert(not Nozzle.hasSymptom(bad,60,boom.replacedNozzles) and Nozzle.hasFailed(bad,60))
boom=Condition.cleanNozzles(boom,0.5)
near(boom.replacedNozzles[bad],30)
assert(next(Condition.setNozzleBlockage(boom,1,0).replacedNozzles)==nil)
assert(next(Condition.validateState({replacedNozzles={[0]=5,[65]=5,[1.5]=5,x=5}}).replacedNozzles)==nil)

near(Condition.addOutside(Condition.createState(),3600000,30,3).outside,60)
near(Condition.washOutside({outside=60},0.2).outside,40)

local x,z,distance=root.SprayDrift.getOffset(0,2,5)
near(x,0) near(z,1) near(distance,1)
near(select(3,root.SprayDrift.getOffset(1,0,100)),3)
near(select(3,root.SprayDrift.getOffset(1,0,2)),0)
near(select(3,root.SprayDrift.getOffset(0/0,0,9)),0)

local field=root.FieldContamination.createState()
local transferred
field,transferred=root.FieldContamination.transferToField(field,7,"weedSeed",0.5,0.2,0.5,1)
near(transferred,0.05)
near(root.FieldContamination.getLoad(field,7,"weedSeed",1),0.05)
field=root.FieldContamination.washField(field,7,0.5,1)
near(root.FieldContamination.getLoad(field,7,"weedSeed",1),0.025)

local store=root.StateStore.new(true,1)
local record=store:ensureVehicleState("sprayer-A")
assert(record~=nil and store:isDirty())
record.condition.condition=75
assert(store:setVehicleState("sprayer-A",record.condition,record.cleaning))
local exported=store:exportState()
exported.vehicles["sprayer-A"].condition.condition=1
near(store:getVehicleState("sprayer-A").condition.condition,75)
for index=2,root.StateStore.MAX_VEHICLES do
    assert(store:ensureVehicleState("sprayer-" .. tostring(index))~=nil)
end
assert(store:ensureVehicleState("sprayer-overflow")==nil)
assert(root.StateStore.new(false,1):ensureVehicleState("client-write")==nil)

print("Spray & Hygiene model tests: PASS")

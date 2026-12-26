-- =============================================================================
-- Lab 4 (Main Variant 2 - Pioneer P3DX Line Following)
-- Base scene: tutorials/LineFollowingBubbleRob + Pioneer P3DX
-- Compatibility: CoppeliaSim 4.11 rev 2
-- Student: Shylenko M. P., group SPm-25-1
-- =============================================================================

sim = require('sim')

local function findObj(name)
    local candidates = {
        './' .. name,
        '../' .. name,
        '/PioneerP3DX/' .. name,
        '/' .. name,
    }
    for _, path in ipairs(candidates) do
        local ok, h = pcall(sim.getObject, path)
        if ok and h then
            return h
        end
    end
    error('Object not found: ' .. name)
end

function sysCall_init()
    pioneerHandle = findObj('PioneerP3DX')
    motorLeft = findObj('leftMotor')
    motorRight = findObj('rightMotor')

    floorSensorHandles = {
        findObj('leftSensor'),
        findObj('middleSensor'),
        findObj('rightSensor'),
    }

    -- Place 3 floor vision sensors in front of Pioneer P3DX bumper, pointing down
    local pPos = sim.getObjectPosition(pioneerHandle, -1)
    local origMidPos = sim.getObjectPosition(floorSensorHandles[2], -1)
    local targetWorldZ = origMidPos[3]
    if targetWorldZ < 0.02 or targetWorldZ > 0.08 then
        targetWorldZ = 0.04
    end
    local zRel = targetWorldZ - pPos[3]

    local sensorOffsets = {
        {0.25,  0.045, zRel}, -- leftSensor
        {0.25,  0.000, zRel}, -- middleSensor
        {0.25, -0.045, zRel}, -- rightSensor
    }
    for i = 1, 3 do
        sim.setObjectPosition(floorSensorHandles[i], pioneerHandle, sensorOffsets[i])
        sim.setObjectOrientation(floorSensorHandles[i], pioneerHandle, {math.pi, 0, 0})
    end

    -- Line following control parameters
    nominalSpeed = 2.0      -- base wheel angular velocity (rad/s)
    darkThreshold = 0.45    -- dark line intensity threshold (floor ~0.8, line ~0.25)
    lastTurn = 'left'       -- remembered turn direction for sharp bends

    print('[PioneerP3DX] Line following script started!')
end

function sysCall_actuation()
    local sensorReading = {false, false, false}
    for i = 1, 3 do
        local result, data = sim.readVisionSensor(floorSensorHandles[i])
        if (result >= 0) and data then
            -- data[11] is the average image intensity of the vision sensor
            sensorReading[i] = (data[11] < darkThreshold)
        end
    end

    local leftOn = sensorReading[1]
    local midOn = sensorReading[2]
    local rightOn = sensorReading[3]

    local leftV = nominalSpeed
    local rightV = nominalSpeed

    if leftOn and not rightOn then
        -- Line is to the left -> turn LEFT
        lastTurn = 'left'
        if midOn then
            leftV = 0.2 * nominalSpeed
            rightV = 1.15 * nominalSpeed
        else
            leftV = -0.5 * nominalSpeed
            rightV = 1.25 * nominalSpeed
        end
    elseif rightOn and not leftOn then
        -- Line is to the right -> turn RIGHT
        lastTurn = 'right'
        if midOn then
            leftV = 1.15 * nominalSpeed
            rightV = 0.2 * nominalSpeed
        else
            leftV = 1.25 * nominalSpeed
            rightV = -0.5 * nominalSpeed
        end
    elseif (not leftOn) and (not midOn) and (not rightOn) then
        -- All 3 sensors left the line -> recover in the last turn direction
        if lastTurn == 'left' then
            leftV = -0.45 * nominalSpeed
            rightV = 0.85 * nominalSpeed
        else
            leftV = 0.85 * nominalSpeed
            rightV = -0.45 * nominalSpeed
        end
    end

    sim.setJointTargetVelocity(motorLeft, leftV)
    sim.setJointTargetVelocity(motorRight, rightV)
end

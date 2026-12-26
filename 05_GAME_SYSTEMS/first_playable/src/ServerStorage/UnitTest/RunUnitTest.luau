-- รันใน Play ฝั่ง Server: require(game.ServerStorage.UnitTest.RunUnitTest)()
local expect = {}
function expect.equal(actual, expected)
	if actual ~= expected then error(`expected {expected}, got {actual}`, 2) end
end
function expect.near(actual, expected, tolerance)
	if math.abs(actual - expected) > (tolerance or 1e-6) then error(`expected ~{expected}, got {actual}`, 2) end
end

return function(filter: string?)
	local totals = { run = 0, passed = 0, failures = {} }
	for _, module in script.Parent.Cases:GetChildren() do
		if filter and not string.find(module.Name, filter, 1, true) then continue end
		require(module)({
			expect = expect,
			test = function(name, fn)
				totals.run += 1
				local ok, err = pcall(fn)
				if ok then
					totals.passed += 1
				else
					table.insert(totals.failures, `{module.Name} > {name}: {err}`)
				end
			end,
		})
	end
	return totals
end

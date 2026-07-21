local iter = require("../src")

local testing = zune.testing
local expect = testing.expect
local expectEqual = testing.expectEqual

testing.describe("iter", function()
	testing.test("creation", function()
		local iterator = iter.new(function()
			return nil
		end, function(): (number, number?)
			return 0, 0
		end)
		expectEqual(nil, iterator.next())
	end)

	testing.test("empty", function()
		local iterator = iter.empty()
		expectEqual(nil, iterator.next())
	end)

	testing.test("values", function()
		local iterator = iter.values({ 1, 2, 3 })
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(3, iterator.next())
		expectEqual(nil, iterator.next())
	end)

	testing.test("values [empty table]", function()
		local iterator = iter.values({})
		expectEqual(nil, iterator.next())
	end)

	testing.test("keys", function()
		local iterator = iter.keys({ a = 1, b = 2 })
		expectEqual("a", iterator.next())
		expectEqual("b", iterator.next())
		expect(iterator.next())
	end)

	testing.test("iota", function()
		local iterator = iter.iota(0, 1)
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(3, iterator.next())
	end)

	testing.test("iota [step]", function()
		local iterator = iter.iota(10, 5)
		expectEqual(15, iterator.next())
		expectEqual(20, iterator.next())
		expectEqual(25, iterator.next())
	end)

	testing.test("iota [negative step]", function()
		local iterator = iter.iota(5, -1)
		expectEqual(4, iterator.next())
		expectEqual(3, iterator.next())
		expectEqual(2, iterator.next())
	end)
end)

testing.describe("Iter.map", function()
	testing.test("transforms each value", function()
		local iterator = iter.values({ 1, 2, 3 }):map(function(v)
			return v * 2
		end)
		expectEqual(2, iterator.next())
		expectEqual(4, iterator.next())
		expectEqual(6, iterator.next())
		expectEqual(nil, iterator.next())
	end)

	testing.test("type conversion", function()
		local iterator = iter.values({ 1, 2, 3 }):map(function(v)
			return tostring(v)
		end)
		expectEqual("1", iterator.next())
		expectEqual("2", iterator.next())
		expectEqual("3", iterator.next())
	end)

	testing.test("on empty iterator", function()
		local iterator = iter.empty():map(function(v)
			return v
		end)
		expectEqual(nil, iterator.next())
	end)
end)

testing.describe("Iter.filter", function()
	testing.test("keeps only matching values", function()
		local iterator = iter.values({ 1, 2, 3, 4, 5 }):filter(function(v)
			return v % 2 == 0
		end)
		expectEqual(2, iterator.next())
		expectEqual(4, iterator.next())
		expectEqual(nil, iterator.next())
	end)

	testing.test("no matches returns nil", function()
		local iterator = iter.values({ 1, 3, 5 }):filter(function(v)
			return v % 2 == 0
		end)
		expectEqual(nil, iterator.next())
	end)

	testing.test("all matches returns all", function()
		local iterator = iter.values({ 2, 4, 6 }):filter(function(v)
			return v % 2 == 0
		end)
		expectEqual(2, iterator.next())
		expectEqual(4, iterator.next())
		expectEqual(6, iterator.next())
	end)
end)

testing.describe("Iter.take", function()
	testing.test("limits to count", function()
		local iterator = iter.iota(0, 1):take(3)
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(3, iterator.next())
		expectEqual(nil, iterator.next())
	end)

	testing.test("count larger than source stops naturally", function()
		local iterator = iter.values({ 1, 2 }):take(10)
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(nil, iterator.next())
	end)

	testing.test("count zero yields nothing", function()
		local iterator = iter.values({ 1, 2, 3 }):take(0)
		expectEqual(nil, iterator.next())
	end)
end)

testing.describe("Iter.zip", function()
	testing.test("pairs up values from both iterators", function()
		local iterator = iter.values({ 1, 2, 3 }):zip(iter.values({ "a", "b", "c" }))

		local first = iterator.next()
		expectEqual(1, first.first)
		expectEqual("a", first.second)

		local second = iterator.next()
		expectEqual(2, second.first)
		expectEqual("b", second.second)

		local third = iterator.next()
		expectEqual(3, third.first)
		expectEqual("c", third.second)

		expectEqual(nil, iterator.next())
	end)

	testing.test("stops at the shorter iterator", function()
		local iterator = iter.values({ 1, 2, 3 }):zip(iter.values({ "a" }))

		local first = iterator.next()
		expectEqual(1, first.first)
		expectEqual("a", first.second)

		expectEqual(nil, iterator.next())
	end)
end)

testing.describe("Iter.enumerate", function()
	testing.test("pairs index with value", function()
		local iterator = iter.values({ "a", "b", "c" }):enumerate()

		local first = iterator.next()
		expectEqual(1, first.first)
		expectEqual("a", first.second)

		local second = iterator.next()
		expectEqual(2, second.first)
		expectEqual("b", second.second)

		local third = iterator.next()
		expectEqual(3, third.first)
		expectEqual("c", third.second)

		expectEqual(nil, iterator.next())
	end)

	testing.test("on empty iterator", function()
		local iterator = iter.empty():enumerate()
		expectEqual(nil, iterator.next())
	end)
end)

testing.describe("Iter.fold", function()
	testing.test("accumulates values", function()
		local sum = iter.values({ 1, 2, 3, 4 }):fold(0, function(acc, v)
			return acc + v
		end)
		expectEqual(10, sum)
	end)

	testing.test("uses initial value when empty", function()
		local sum = iter.empty():fold(100, function(acc, v)
			return acc + v
		end)
		expectEqual(100, sum)
	end)

	testing.test("can change accumulator type", function()
		local result = iter.values({ 1, 2, 3 }):fold("", function(acc, v)
			return `{acc}{v}`
		end)
		expectEqual("123", result)
	end)
end)

testing.describe("Iter.reduce", function()
	testing.test("combines values without initial", function()
		local result = iter.values({ 1, 2, 3, 4 }):reduce(function(a, b)
			return a + b
		end)
		expectEqual(10, result)
	end)

	testing.test("single element returns that element", function()
		local result = iter.values({ 42 }):reduce(function(a, b)
			return a + b
		end)
		expectEqual(42, result)
	end)

	testing.test("empty iterator returns nil", function()
		local result = iter.empty():reduce(function(a, b)
			return a + b
		end)
		expectEqual(nil, result)
	end)
end)

testing.describe("Iter.for_each", function()
	testing.test("calls callback for every value in order", function()
		local seen = {}
		iter.values({ 1, 2, 3 }):for_each(function(v)
			table.insert(seen, v)
		end)
		expectEqual(3, #seen)
		expectEqual(1, seen[1])
		expectEqual(2, seen[2])
		expectEqual(3, seen[3])
	end)

	testing.test("does not call on empty iterator", function()
		local calls = 0
		iter.empty():for_each(function(v)
			calls += 1
		end)
		expectEqual(0, calls)
	end)
end)

testing.describe("Iter.reset", function()
	testing.test("restarts the iterator from the first value", function()
		local iterator = iter.values({ 1, 2, 3, 4, 5 })
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(3, iterator.next())
		iterator:reset() -- back to 1
		expectEqual(1, iterator.next())
		expectEqual(2, iterator.next())
		expectEqual(3, iterator.next())
		expectEqual(4, iterator.next())
	end)
end)

testing.describe("Iter.any", function()
	testing.test("true if any value matches", function()
		local result = iter.values({ 1, 2, 3 }):any(function(v)
			return v == 2
		end)
		expectEqual(true, result)
	end)

	testing.test("false if no value matches", function()
		local result = iter.values({ 1, 2, 3 }):any(function(v)
			return v == 5
		end)
		expectEqual(false, result)
	end)

	testing.test("false on empty iterator", function()
		local result = iter.empty():any(function(v)
			return true
		end)
		expectEqual(false, result)
	end)
end)

testing.describe("Iter.all", function()
	testing.test("true if all values match", function()
		local result = iter.values({ 2, 4, 6 }):all(function(v)
			return v % 2 == 0
		end)
		expectEqual(true, result)
	end)

	testing.test("false if any value fails to match", function()
		local result = iter.values({ 2, 3, 6 }):all(function(v)
			return v % 2 == 0
		end)
		expectEqual(false, result)
	end)

	testing.test("true on empty iterator (vacuous truth)", function()
		local result = iter.empty():all(function(v)
			return false
		end)
		expectEqual(true, result)
	end)
end)

testing.describe("Iter.find", function()
	testing.test("returns first matching value", function()
		local result = iter.values({ 1, 2, 3, 4 }):find(function(v)
			return v > 2
		end)
		expectEqual(3, result)
	end)

	testing.test("returns nil when nothing matches", function()
		local result = iter.values({ 1, 2, 3 }):find(function(v)
			return v > 10
		end)
		expectEqual(nil, result)
	end)
end)

testing.describe("Iter.position", function()
	testing.test("returns index of first match", function()
		local result = iter.values({ 10, 20, 30 }):position(function(v)
			return v == 20
		end)
		expectEqual(2, result)
	end)

	testing.test("returns nil when nothing matches", function()
		local result = iter.values({ 10, 20, 30 }):position(function(v)
			return v == 99
		end)
		expectEqual(nil, result)
	end)
end)

testing.describe("Iter.count", function()
	testing.test("counts remaining values", function()
		local result = iter.values({ 1, 2, 3, 4, 5 }):count()
		expectEqual(5, result)
	end)

	testing.test("zero on empty iterator", function()
		local result = iter.empty():count()
		expectEqual(0, result)
	end)

	testing.test("counts after partial consumption", function()
		local iterator = iter.values({ 1, 2, 3, 4, 5 })
		iterator.next()
		iterator.next()
		expectEqual(3, iterator:count())
	end)
end)

testing.describe("Iter.collect", function()
	testing.test("gathers remaining values into an array", function()
		local result = iter.values({ 1, 2, 3 }):collect()
		expectEqual(3, #result)
		expectEqual(1, result[1])
		expectEqual(2, result[2])
		expectEqual(3, result[3])
	end)

	testing.test("empty iterator collects to empty array", function()
		local result = iter.empty():collect()
		expectEqual(0, #result)
	end)

	testing.test("collects mapped/filtered chain", function()
		local result = iter.values({ 1, 2, 3, 4, 5, 6 })
			:filter(function(v)
				return v % 2 == 0
			end)
			:map(function(v)
				return v * 10
			end)
			:collect()
		expectEqual(3, #result)
		expectEqual(20, result[1])
		expectEqual(40, result[2])
		expectEqual(60, result[3])
	end)
end)

testing.describe("Iter.unzip", function()
	testing.test("splits pairs into two arrays", function()
		local iterator = iter.values({ 1, 2, 3 }):zip(iter.values({ "a", "b", "c" }))
		local a, b = iterator:unzip()
		expectEqual(3, #a)
		expectEqual(3, #b)
		expectEqual(1, a[1])
		expectEqual(2, a[2])
		expectEqual(3, a[3])
		expectEqual("a", b[1])
		expectEqual("b", b[2])
		expectEqual("c", b[3])
	end)

	testing.test("empty iterator unzips to two empty arrays", function()
		local a, b = iter.empty():unzip()
		expectEqual(0, #a)
		expectEqual(0, #b)
	end)
end)

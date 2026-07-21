-- @glaphyre/iter

--!native
local iter = {}

local Iter = {}
Iter.__index = Iter

export type IterProps<T> = {
	--[=[
		Advances the iterator and returns the next value.
		
		Returns `nil` when iteration is finished.
	]=]
	next: () -> T?,

	--[=[
		Returns the bounds on the remaining length of the iterator.

		Specifically, `size_hint()` returns a `Pair` where the first element is the lower bound, and the second element is the upper bound.

		The second value of the `Pair` that is returned is a `number`. A `nil` here means that either there is no known upper bound.
	]=]
	size_hint: (() -> (number, number?))?,
}
export type Iter<T = unknown> = typeof(iter.new(...))

export type Iterable<K, V> = { [K]: V }
export type Pair<A, B> = { first: A, second: B }

function Iter.__call<T>(self: Iter<T>): T?
	return self.next()
end

function len(iterable: { [unknown]: unknown }): number
	local i = 0
	for k, v in iterable do
		i += 1
	end
	return i
end

-- Iterator Constructors

--[=[
	Creates a new iterator, given the `next` and `size_hint` methods.
]=]
function iter.new<T>(next: () -> T?, size_hint: () -> (number, number?))
	local self = setmetatable({
		next = next,
		size_hint = size_hint,
	}, Iter)
	return self
end

--[=[
	Creates and returns an iterator of the keys of the given iterable.
]=]
function iter.keys<K, V>(iterable: { [K]: V }): Iter<K>
	local size = len(iterable)
	local key: K?, _: V?

	return iter.new(function(): K?
		key, _ = next(iterable, key)
		return key
	end, function(): (number, number?)
		return size, size
	end)
end

--[=[
	Creates and returns an iterator of the values of the given iterable.
]=]
function iter.values<K, V>(iterable: { [K]: V }): Iter<V>
	local size = len(iterable)
	local key: K?, value: V?

	return iter.new(function(): V?
		key, value = next(iterable, key)
		return value
	end, function(): (number, number?)
		return size, size
	end)
end

--[=[
	Creates and returns an empty iterator.
]=]
function iter.empty(): Iter
	return iter.new(function()
		return nil
	end)
end

--[=[
	Creates a sequential iterator, starting at `start` and incrementing by `step`.
	
	The first value returned will always be `start + step` and not `start`.

	Its bounds are defined by `(start, inf]`
]=]
function iter.iota(start: number, step: number): Iter<number>
	return iter.new(function(): number
		start += step
		return start
	end)
end

-- iterator methods

--[=[
	Takes a function and creates an iterator which calls that function on each element.
	
	If you have an iterator that gives you elements of some type `A`, and you want an iterator of some other type `B`,
	you can use `map()`, passing a function that takes an `A` and returns a `B`.

	```luau
	local a = { 1, 2, 3 }

	local iterator = iter.values(a):map(function(val: number): number
		return val * 2
	end)

	assert(iterator.next() == 2)
	assert(iterator.next() == 4)
	assert(iterator.next() == 6)
	assert(iterator.next() == nil)
	```
]=]
function Iter.map<A, B>(self: Iter<A>, f: (A) -> B): Iter<B>
	return iter.new(function(): B?
		local item = self.next()
		if not item then
			return nil
		end
		return f(item)
	end, self.size_hint)
end

--[=[
	Creates an iterator which uses a function to determine if an element should be yielded.

	Given an element the function must return `true` or `false`. The returned iterator will yield only the elements for which the
	function returns `true`.

	```luau
	local a = { -1, 0, 1, 2 }

	local iterator = iter.values(a):filter(function(val: number): boolean
		return val > 0
	end)

	assert(iterator.next() == 1)
	assert(iterator.next() == 2)
	assert(iterator.next() == nil)
	```
]=]
function Iter.filter<T>(self: Iter<T>, predicate: (T) -> boolean): Iter<T>
	return iter.new(function(): T?
		for item in self.next do
			if predicate(item) then
				return item
			end
		end
		return nil
	end, function(): (number, number?)
		local min, max = 0, nil
		if self.size_hint then
			_, max = self.size_hint()
		end
		return min, max
	end)
end

--[=[
	Creates an iterator that yields the first `n` elements, or fewer if the underlying iterator ends sooner.

	`take(n)` yields elements until n elements are yielded or the end of the iterator is reached (whichever happens first). The returned iterator is a prefix of length `n`
	if the original iterator contains at least `n` elements, otherwise it contains all of the (fewer than `n`) elements of the original iterator.

	```luau
	local a = { 1, 2, 3 }
	local iterator = iter.values(a):take(2)

	assert(iterator.next() == 1)
	assert(iterator.next() == 2)
	assert(iterator.next() == nil)
	```

	`take()` is often used with an infinite iterator, to make it finite:
	```luau
	local iterator = iter.iota(0, 1):take(3)

	assert(iterator.next() == 1)
	assert(iterator.next() == 2)
	assert(iterator.next() == 3)
	assert(iterator.next() == nil)
	```
]=]
function Iter.take<T>(self: Iter<T>, count: number): Iter<T>
	return iter.new(function(): T?
		count -= 1
		if count < 0 then
			return nil
		end
		return self.next()
	end, function(): (number, number?)
		return count, count
	end)
end

--[=[
	"Zips up" two iterators into a single iterator of pairs.

	`zip()` returns a new iterator that will iterate over two other iterators, returning a `Pair` where the first element comes from the first iterator, and the second
	element comes from the second iterator.

	In other words, it zips two iterators together, into a single one.

	If either iterator returns `nil`, next from the zipped iterator will return `nil`. If the zipped iterator has no more elements to return then each further attempt to
	advance it will first try to advance the first iterator at most one time and if it still yielded an item try to advance the second iterator at most one time.

	```luau
	local a = iter.values({ 1, 2, 3 })
	local b = iter.values({ 4, 5, 6 })

	local zipped = a:zip(b)

	-- Ideally this will not work in actual luau code, but you get the gist of it.
	assert(zipped.next() == { first = 1, second = 4 })
	assert(zipped.next() == { first = 2, second = 5 })
	assert(zipped.next() == { first = 3, second = 6 })
	assert(zipped.next() == nil)
	```
]=]
function Iter.zip<A, B>(self: Iter<A>, other: Iter<B>): Iter<Pair<A, B>>
	return iter.new(function(): Pair<A, B>?
		local first = self.next()
		local second = other.next()
		
		if not first or not second then
			return nil
		end
		return { first = first, second = second }
	end, function(): (number, number?)
		local min, max = 0, nil
		if self.size_hint and other.size_hint then
			local min1, max1 = self.size_hint()
			local min2, max2 = other.size_hint()
			min = math.min(min1, min2)
			max = math.min(max1 or min1, max2 or min2)
		elseif self.size_hint then
			min, max = self.size_hint()
		elseif other.size_hint then
			min, max = other.size_hint()
		end
		return min, max
	end)
end

--[=[
	Creates an iterator which gives the current iteration count as well as the next value.

	The iterator returned yields pairs `(i, val)`, where `i` is the current index of iteration and `val` is the value returned by the iterator.

	```luau
	local a = { "a", "b", "c" }

	local enumerated = iter.values(a):enumerate()

	-- Ideally this will not work in actual luau code, but you get the gist of it.
	assert(enumerated.next() == { first = 1, second = "a" })
	assert(enumerated.next() == { first = 2, second = "b" })
	assert(enumerated.next() == { first = 3, second = "c" })
	assert(enumerated.next() == nil)
	```
]=]
function Iter.enumerate<T>(self: Iter<T>): Iter<Pair<number, T>>
	return iter.iota(0, 1):zip(self)
end

-- Iterator Consumers

--[=[
	Folds every element into an accumulator by applying an operation, returning the final result.

	`fold()` takes two arguments: an initial value, and a function with two arguments: an `accumulator`, and an element. The function returns the value that the
	accumulator should have for the next iteration.

	The initial value is the value the accumulator will have on the first call.

	After applying this function to every element of the iterator, `fold()` returns the accumulator.

	Folding is useful whenever you have a collection of something, and want to produce a single value from it.

	```luau
	local a = { 1, 2, 3 }

	local sum = iter.values(a):fold(0, function(acc: number, x: number)
		return acc + x
	end)

	assert(sum == 6)
	```
]=]
function Iter.fold<T, A>(self: Iter<T>, initial: T, folder: (A, T) -> A): A
	local accumulated = initial
	for item in self.next do
		accumulated = folder(accumulated, item)
	end
	return accumulated
end

--[=[
	Reduces the elements to a single one, by repeatedly applying a reducing operation.

	If the iterator is empty, returns `nil`; otherwise, returns the result of the reduction.

	The reducing function is a function with two arguments: an ‘accumulator’, and an element. For iterators with at least one element, this is the same as `fold()` with
	the first element of the iterator as the initial accumulator value, folding every subsequent element into it.

	```luau
	local reduced = iter.iota(0, 1):take(10):reduce(function(acc: number, e: number)
		return acc + e
	end)
	assert(reduced == 45)

	-- Which is equivalent to doing it with `fold`:
	local folded = iter.iota(0, 1):take(10):fold(0, function(acc: number, e: number)
		return acc + e
	end)
	assert(reduced == folded)
	```
]=]
function Iter.reduce<T>(self: Iter<T>, reducer: (T, T) -> T): T?
	local initial = self.next()
	if not initial then
		return
	end
	return self:fold(initial, reducer)
end

--[=[
	Calls a function on each element of an iterator.
	
	```luau
	-- Prints all the values from the iterator.
	local a = iter.values({ 1, 2, 3, 4, 5 }):for_each(print)
	```
]=]
function Iter.for_each<T>(self: Iter<T>, callback: (T) -> ()): ()
	for item in self.next do
		callback(item)
	end
end

--[=[
	Resets the value of the iterator back to its first value.
]=]
function Iter.reset<T>(self: Iter<T>): ()
	while self.next() ~= nil do
	end
end

--[=[
	Tests if any element of the iterator matches a predicate.

	`any()` takes a function that returns `true` or `false`. It applies this function to each element of the iterator, and if any of them return `true`, then so does `any()`.
	If they all return `false`, it returns `false`.

	`any()` is short-circuiting; in other words, it will stop processing as soon as it finds a `true`, given that no matter what else happens, the result will also be `true`.

	An empty iterator returns `false`.

	```luau
	local a = iter.values({ 1, 2, 3 })

	local function f(x: number): boolean
		return x > 0
	end
	local function g(x: number): boolean
		return x > 5
	end

	assert(a:any(f))
	assert(not a:any(g))
	```
]=]
function Iter.any<T>(self: Iter<T>, predicate: (T) -> boolean): boolean
	for item in self.next do
		if predicate(item) then
			return true
		end
	end
	return false
end

--[=[
	Tests if every element of the iterator matches a predicate.

	`all()` takes a function that returns true or `false`. It applies this function to each element of the iterator, and if they all return `true`, then so does `all()`.
	If any of them return `false`, it returns `false`.

	`all()` is short-circuiting; in other words, it will stop processing as soon as it finds a `false`, given that no matter what else happens, the result will also be `false`.

	An empty iterator returns `true`.

	```luau
	local a = iter.values({ 1, 2, 3 })
	
	local function predicate(x: number)
		return x > 2
	end

	assert(not a:all(predicate))
	```
]=]
function Iter.all<T>(self: Iter<T>, predicate: (T) -> boolean): boolean
	for item in self.next do
		if not predicate(item) then
			return false
		end
	end
	return true
end

--[=[
	Searches for an element of an iterator that satisfies a predicate.

	`find()` takes a function that returns `true` or `false`. It applies this function to each element of the iterator, and if any of them
	return `true`, then `find()` returns the element. If they all return `false`, it returns `nil`.

	`find()` is short-circuiting; in other words, it will stop processing as soon as the function returns `true`.

	```luau
	local a = iter.values({ 1, 2, 3, 4 })

	assert(a:find(function(x) return x == 2 end) == 2)
	assert(a:find(function(x) return x == 5 end) == nil)
	```
]=]
function Iter.find<T>(self: Iter<T>, predicate: (T) -> boolean): T?
	for item in self.next do
		if predicate(item) then
			return item
		end
	end
	return nil
end

--[=[
	Searches for an element in an iterator, returning its index.

	`position()` takes a function that returns `true` or `false`. It applies this function to each element of the iterator, and if one
	of them returns `true`, then `position()` returns the index. If all of them return `false`, it returns `nil`.

	`position()` is short-circuiting; in other words, it will stop processing as soon as it finds a `true`.
]=]
function Iter.position<T>(self: Iter<T>, predicate: (T) -> boolean): number?
	local index = 1
	for item in self.next do
		if predicate(item) then
			return index
		end
		index += 1
	end
	return nil
end

--[=[
	Consumes the iterator, counting the number of iterations and returning it.

	```luau
	local a = iter.values({ 1, 2, 3 })
	assert(a:count() == 3)

	local b = iter.values({ 1, 2, 3, 4, 5 })
	assert(b:count() == 5)
	```
]=]
function Iter.count<T>(self: Iter<T>): number
	local count = 0
	for item in self.next do
		count += 1
	end
	return count
end

--[=[
	Transforms an iterator into a collection.

	In other words, this method `collects` all the elements of the iterator, and returns them in a `table`.

	```luau
	local a = iter.values({ 1, 2, 3 })
	local doubled = a:map(function(x: number)
		return x * 2
	end):collect()

	assert(doubled[1] == 2)
	assert(doubled[2] == 4)
	assert(doubled[3] == 6)
	```
]=]
function Iter.collect<T>(self: Iter<T>): { T }
	local size = 0
	if self.size_hint then
		local min, max = self.size_hint()
		size = max or min
	end

	local result = table.create(size)
	for item in self.next do
		table.insert(result, item)
	end
	return result
end

--[=[
	Converts an iterator of pairs into a pair of tables.

	`unzip()` consumes an entire iterator of pairs, producing two collections: one from the left elements of the pairs, and one from
	the right elements.

	This function is, in some sense, the opposite of `zip()`.

	```luau
	
	```
]=]
function Iter.unzip<A, B>(self: Iter<Pair<A, B>>): ({ A }, { B })
	local size = 0
	if self.size_hint then
		local min, max = self.size_hint()
		size = max or min
	end
	local first = table.create(size)
	local second = table.create(size)
	
	for pair: Pair<A, B> in self.next do
		table.insert(first, pair.first)
		table.insert(second, pair.second)
	end
	return first, second
end

return iter

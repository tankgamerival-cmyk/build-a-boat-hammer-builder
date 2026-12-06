local HammerAutobuilderLoader = true
-- Download and run the full Hammer Autobuilder. Review the individual parts before use.
local parts = {}
parts[1] = game:HttpGet("https://raw.githubusercontent.com/tankgamerival-cmyk/build-a-boat-hammer-builder/main/parts/part1.lua")
parts[2] = game:HttpGet("https://raw.githubusercontent.com/tankgamerival-cmyk/build-a-boat-hammer-builder/main/parts/part2.lua")
parts[3] = game:HttpGet("https://raw.githubusercontent.com/tankgamerival-cmyk/build-a-boat-hammer-builder/main/parts/part3.lua")
parts[4] = game:HttpGet("https://raw.githubusercontent.com/tankgamerival-cmyk/build-a-boat-hammer-builder/main/parts/part4.lua")
local source = table.concat(parts)
local run, err = loadstring(source)
assert(run, err)
run()

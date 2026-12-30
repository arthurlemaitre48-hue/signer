--!strict
-- Where the play layer reaches the screen and the pose system. Main fills these in.
-- Until it does they do nothing, so one broken module can not take the others with it.
local Ports = {
	setPrompt = function(_text: string?) end,
	setLockTarget = function(_model: Model?) end,
	playLocal = function(_moveId: string, _speed: number) end,
	cancelLocal = function() end,
	flinch = function(_model: Model, _strength: number) end,
}

return Ports

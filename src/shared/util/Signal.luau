--!strict
local Signal = {}
Signal.__index = Signal

type Connection = {
	Disconnect: (self: Connection) -> (),
	Connected: boolean,
}

type SignalImpl = {
	_listeners: { (...any) -> () },
	Connect: (self: SignalImpl, callback: (...any) -> ()) -> Connection,
	Fire: (self: SignalImpl, ...any) -> (),
	Destroy: (self: SignalImpl) -> (),
}

function Signal.new(): SignalImpl
	local self = setmetatable({}, Signal) :: any
	self._listeners = {}
	return self
end

function Signal.Connect(self: SignalImpl, callback: (...any) -> ()): Connection
	local listeners = self._listeners
	table.insert(listeners, callback)

	local connection = { Connected = true, Disconnect = nil :: any }

	function connection.Disconnect(conn: Connection)
		if not conn.Connected then
			return
		end
		conn.Connected = false
		local idx = table.find(listeners, callback)
		if idx then
			table.remove(listeners, idx)
		end
	end

	return connection
end

function Signal.Fire(self: SignalImpl, ...: any)
	local listeners = table.clone(self._listeners)
	for _, callback in listeners do
		task.spawn(callback, ...)
	end
end

function Signal.Destroy(self: SignalImpl)
	table.clear(self._listeners)
end

function Signal.DestroyAll(signal: SignalImpl)
	signal:Destroy()
end

return Signal

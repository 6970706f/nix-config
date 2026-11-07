"""BlueZ pairing agent for the quickshell Bluetooth panel.

While it runs, it is the default org.bluez.Agent1 and forwards every request
to the panel as one JSON line on stdout; the panel answers with one JSON line
on stdin ({"id": N, "accept": bool, "value": str}). Nothing is approved
without an answer: an unanswered request is cancelled by BlueZ's own timeout.
"""

import asyncio
import json
import sys

from dbus_fast import BusType, DBusError
from dbus_fast.aio import MessageBus
from dbus_fast.service import ServiceInterface, method

AGENT_PATH = "/quickshell/bluetooth/agent"
CAPABILITY = "KeyboardDisplay"


def emit(**event):
    print(json.dumps(event), flush=True)


def address(device):
    return device.rsplit("/", 1)[-1].removeprefix("dev_").replace("_", ":")


class Rejected(DBusError):
    def __init__(self, text="Rejected by user"):
        super().__init__("org.bluez.Error.Rejected", text)


class Agent(ServiceInterface):
    def __init__(self):
        super().__init__("org.bluez.Agent1")
        self.pending = {}
        self.last_id = 0

    async def ask(self, kind, device, **extra):
        self.last_id += 1
        request_id = self.last_id
        future = asyncio.get_running_loop().create_future()
        self.pending[request_id] = future
        emit(event="request", id=request_id, type=kind, address=address(device), **extra)
        try:
            reply = await future
        finally:
            self.pending.pop(request_id, None)
        if reply.get("accept") is not True:
            raise Rejected()
        return str(reply.get("value", ""))

    def answer(self, reply):
        future = self.pending.get(reply.get("id"))
        if future and not future.done():
            future.set_result(reply)

    def reject_all(self):
        for future in self.pending.values():
            if not future.done():
                future.set_result({"accept": False})

    @method()
    def Release(self):
        self.reject_all()
        emit(event="release")

    @method()
    async def RequestPinCode(self, device: "o") -> "s":
        pin = await self.ask("pin", device)
        if not 1 <= len(pin) <= 16:
            raise Rejected("Invalid PIN")
        return pin

    @method()
    async def RequestPasskey(self, device: "o") -> "u":
        value = await self.ask("passkey", device)
        if not value.isdigit() or int(value) > 999999:
            raise Rejected("Invalid passkey")
        return int(value)

    @method()
    def DisplayPinCode(self, device: "o", pincode: "s"):
        emit(event="display", address=address(device), code=pincode)

    @method()
    def DisplayPasskey(self, device: "o", passkey: "u", entered: "q"):
        emit(event="display", address=address(device), code=f"{passkey:06d}", entered=entered)

    @method()
    async def RequestConfirmation(self, device: "o", passkey: "u"):
        await self.ask("confirm", device, code=f"{passkey:06d}")

    @method()
    async def RequestAuthorization(self, device: "o"):
        await self.ask("authorize", device)

    @method()
    async def AuthorizeService(self, device: "o", uuid: "s"):
        await self.ask("service", device, uuid=uuid)

    @method()
    def Cancel(self):
        self.reject_all()
        emit(event="cancel")


async def main():
    agent = Agent()
    try:
        bus = await MessageBus(bus_type=BusType.SYSTEM).connect()
        bus.export(AGENT_PATH, agent)
        introspection = await bus.introspect("org.bluez", "/org/bluez")
        manager = bus.get_proxy_object("org.bluez", "/org/bluez", introspection).get_interface(
            "org.bluez.AgentManager1"
        )
        await manager.call_register_agent(AGENT_PATH, CAPABILITY)
        await manager.call_request_default_agent(AGENT_PATH)
    except (DBusError, OSError) as error:
        emit(event="error", message=str(error))
        return 1

    emit(event="ready")

    # the panel closes stdin (or kills us) when pairing ends; BlueZ drops the
    # agent by itself when this connection goes away
    reader = asyncio.StreamReader()
    loop = asyncio.get_running_loop()
    await loop.connect_read_pipe(lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
    while line := await reader.readline():
        try:
            reply = json.loads(line)
        except ValueError:
            continue
        if isinstance(reply, dict):
            agent.answer(reply)

    agent.reject_all()
    try:
        await manager.call_unregister_agent(AGENT_PATH)
    except DBusError:
        pass
    bus.disconnect()
    return 0


sys.exit(asyncio.run(main()))

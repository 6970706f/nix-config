"""A media player for the headless session (qs-test.sh). It does what it reads from stdin, one
command a line, and writes the MPRIS calls it gets to $QS_FAKE_STATE/calls.

    play | pause | stop | quit
    track {"title": …, "artist": …, "art": …, "length": seconds, "position": seconds}
    can {"GoNext": false, …}
"""

import asyncio
import json
import os
import sys

from dbus_fast import PropertyAccess, Variant
from dbus_fast.aio import MessageBus
from dbus_fast.service import ServiceInterface, dbus_property, method

SECOND = 1000000


class App(ServiceInterface):
    def __init__(self, name):
        super().__init__("org.mpris.MediaPlayer2")
        self.player = name

    @dbus_property(access=PropertyAccess.READ)
    def Identity(self) -> "s":
        return self.player


class Player(ServiceInterface):
    def __init__(self, name):
        super().__init__("org.mpris.MediaPlayer2.Player")
        self.player = name
        self.status = "Stopped"
        self.metadata = {}
        self.position = 0
        self.tracks = 0
        self.can = dict.fromkeys(["Control", "Play", "Pause", "Seek", "GoNext", "GoPrevious"], True)

    def called(self, call):
        with open(os.environ["QS_FAKE_STATE"] + "/calls", "a") as calls:
            print(self.player, call, file=calls)

    def set_status(self, status):
        self.status = status
        self.emit_properties_changed({"PlaybackStatus": status})

    def set_track(self, track):
        self.tracks += 1
        self.position = int(track.get("position", 0) * SECOND)
        self.metadata = {"mpris:trackid": Variant("o", f"/track/{self.tracks}")}
        if "title" in track:
            self.metadata["xesam:title"] = Variant("s", track["title"])
        if "artist" in track:
            self.metadata["xesam:artist"] = Variant("as", [track["artist"]])
        if "art" in track:
            self.metadata["mpris:artUrl"] = Variant("s", track["art"])
        if "length" in track:
            self.metadata["mpris:length"] = Variant("x", int(track["length"] * SECOND))
        self.emit_properties_changed({"Metadata": self.metadata})

    def set_can(self, changes):
        self.can.update(changes)
        self.emit_properties_changed({"Can" + key: value for key, value in changes.items()})

    @method()
    def Play(self):
        self.called("Play")
        self.set_status("Playing")

    @method()
    def Pause(self):
        self.called("Pause")
        self.set_status("Paused")

    @method()
    def Next(self):
        self.called("Next")

    @method()
    def Previous(self):
        self.called("Previous")

    @method()
    def SetPosition(self, track: "o", position: "x"):
        self.called(f"SetPosition {position // SECOND}")
        self.position = position

    @dbus_property(access=PropertyAccess.READ)
    def PlaybackStatus(self) -> "s":
        return self.status

    @dbus_property(access=PropertyAccess.READ)
    def Metadata(self) -> "a{sv}":
        return self.metadata

    @dbus_property(access=PropertyAccess.READ)
    def Position(self) -> "x":
        return self.position

    @dbus_property(access=PropertyAccess.READ)
    def Rate(self) -> "d":
        return 1.0

    @dbus_property(access=PropertyAccess.READ)
    def CanControl(self) -> "b":
        return self.can["Control"]

    @dbus_property(access=PropertyAccess.READ)
    def CanPlay(self) -> "b":
        return self.can["Play"]

    @dbus_property(access=PropertyAccess.READ)
    def CanPause(self) -> "b":
        return self.can["Pause"]

    @dbus_property(access=PropertyAccess.READ)
    def CanSeek(self) -> "b":
        return self.can["Seek"]

    @dbus_property(access=PropertyAccess.READ)
    def CanGoNext(self) -> "b":
        return self.can["GoNext"]

    @dbus_property(access=PropertyAccess.READ)
    def CanGoPrevious(self) -> "b":
        return self.can["GoPrevious"]


async def main():
    name = sys.argv[1]
    bus = await MessageBus().connect()
    player = Player(name)
    bus.export("/org/mpris/MediaPlayer2", App(name))
    bus.export("/org/mpris/MediaPlayer2", player)
    await bus.request_name(f"org.mpris.MediaPlayer2.{name}")
    print("ready", flush=True)

    loop = asyncio.get_running_loop()
    while line := await loop.run_in_executor(None, sys.stdin.readline):
        command, _, argument = line.strip().partition(" ")
        if command == "play":
            player.set_status("Playing")
        elif command == "pause":
            player.set_status("Paused")
        elif command == "stop":
            player.set_status("Stopped")
        elif command == "track":
            player.set_track(json.loads(argument))
        elif command == "can":
            player.set_can(json.loads(argument))
        elif command == "quit":
            break
    bus.disconnect()


asyncio.run(main())

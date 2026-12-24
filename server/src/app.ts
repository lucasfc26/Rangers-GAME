import { RoomName } from "@arrow-chaos/shared";
import { defineRoom, defineServer } from "@colyseus/core";
import { WebSocketTransport } from "@colyseus/ws-transport";
import { ArenaRoom } from "./rooms/arena-room.ts";

export function createGameServer() {
  return defineServer({
    greet: false,
    transport: new WebSocketTransport(),
    rooms: { [RoomName.arena]: defineRoom(ArenaRoom) },
  });
}

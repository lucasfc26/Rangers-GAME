import { RoomName } from "@arrow-chaos/shared";
import { createEndpoint, createRouter, defineRoom, defineServer } from "@colyseus/core";
import { WebSocketTransport } from "@colyseus/ws-transport";
import { ArenaRoom } from "./rooms/arena-room.ts";
import { listRooms } from "./rooms/room-list.ts";

export function createGameServer(room: typeof ArenaRoom = ArenaRoom) {
  return defineServer({
    greet: false,
    transport: new WebSocketTransport(),
    routes: createRouter({ rooms: createEndpoint("/rooms", { method: "GET" }, listRooms) }),
    rooms: { [RoomName.arena]: defineRoom(room) },
  });
}

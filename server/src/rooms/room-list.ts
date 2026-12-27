import { PROTOCOL_VERSION, RoomName } from "@arrow-chaos/shared";
import { matchMaker } from "@colyseus/core";

/** What a room tells about itself to people who are not inside. Never the password. */
export interface RoomNotice {
  /** Empty when the creator gave none. */
  title: string;
  host: string;
  mode: string;
  map: string;
  phase: string;
  hasPassword: boolean;
}

export interface ListedRoom extends RoomNotice {
  code: string;
  players: number;
  maxPlayers: number;
  /** Whether there is a seat, to play or to watch. */
  open: boolean;
}

const waiting = (room: ListedRoom) => room.open && room.phase !== "loading" && room.phase !== "countdown" && room.phase !== "playing";

/** Every room with someone in it: first the ones waiting for players, the fullest at the top. */
export async function listRooms(): Promise<{ version: number; rooms: ListedRoom[] }> {
  const found = await matchMaker.query({ name: RoomName.arena });
  const rooms: ListedRoom[] = found
    .filter((room) => room.clients > 0 && room.metadata)
    .map((room) => ({
      ...(room.metadata as RoomNotice),
      code: room.roomId,
      players: room.clients,
      maxPlayers: room.maxClients,
      open: !room.locked && room.clients < room.maxClients,
    }));
  rooms.sort((a, b) => Number(waiting(b)) - Number(waiting(a)) || Number(b.open) - Number(a.open) || b.players - a.players || (a.code < b.code ? -1 : 1));
  return { version: PROTOCOL_VERSION, rooms };
}

import protocolJson from "./protocol.json" with { type: "json" };

export const PROTOCOL_VERSION = protocolJson.version;
export const RoomName = protocolJson.rooms;
export const ClientMessage = protocolJson.messages;
export const ServerMessage = protocolJson.serverMessages;
export const Button = protocolJson.buttons;
export const LIMITS = protocolJson.limits;
export const PATCH_RATE_HZ = protocolJson.patchRateHz;

export const ALL_BUTTONS = Object.values(Button).reduce((mask, bit) => mask | bit, 0);

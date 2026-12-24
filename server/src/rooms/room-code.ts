import { randomInt } from "node:crypto";
import { MATCH } from "@arrow-chaos/shared";

/** A short code friends can read out loud; look-alike characters are left out. */
export function createRoomCode(isTaken: (code: string) => boolean): string {
  for (;;) {
    let code = "";
    for (let i = 0; i < MATCH.codeLength; i++) code += MATCH.codeAlphabet[randomInt(MATCH.codeAlphabet.length)];
    if (!isTaken(code)) return code;
  }
}

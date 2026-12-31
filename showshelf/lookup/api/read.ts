import { live } from "../src/live.ts";

export const config = { maxDuration: 300 };

export default { fetch: live(process.env) };

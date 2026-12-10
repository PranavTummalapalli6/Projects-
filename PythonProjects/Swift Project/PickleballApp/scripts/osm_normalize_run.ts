// Groups OSM pickleball features into facilities with the same normalizer the region-discovery function uses.
import { normalize } from "../supabase/functions/region-discovery/normalize.ts";
const [input, output] = Deno.args;
const out = normalize(JSON.parse(await Deno.readTextFile(input)));
await Deno.writeTextFile(output, JSON.stringify(out));
console.log(`   facilities: ${out.length}`);

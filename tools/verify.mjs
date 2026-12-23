import {readFileSync} from "node:fs";
import {join} from "node:path";
import {createHash} from "node:crypto";
import {strict as assert} from "node:assert";
import {bundle, root} from "./build.mjs";

const mapText=readFileSync(join(root,"src","Native.luau"),"utf8");
const profileCalls=[...mapText.matchAll(/^\s+(\w+) = \{"([A-Z]+::[A-Z_0-9]+)", "([^"]+)"\},/gm)];
const names=profileCalls.map(row=>row[2]);
assert.ok(names.length>=60,"incomplete native inventory");
assert.equal(new Set(names).size,names.length,"duplicate native entry");
const signatures=new Map(profileCalls.map(([_,key,name,sig])=>[key,{name,sig}]));
for (const [,alias] of bundle.matchAll(/\b(?:call|vector)\("([A-Za-z]+)"/g)) {
    assert.ok(signatures.has(alias),"Missing native alias "+alias);
}
const writes=new Set([
    "LAW::_CLEAR_PED_CRIMES_FOR_FACTION","LAW::_SET_INCIDENT_LAST_SEEN_COORDS",
    "LAW::_REQUEST_POLICE_SPAWN_AT_COORDS","TASK::TASK_ARREST_PED","TASK::TASK_GO_TO_ENTITY",
    "TASK::TASK_COMBAT_PED","TASK::TASK_STAND_STILL","TASK::TASK_HANDS_UP"
]);
for (const {name,sig} of signatures.values()) {
    if (sig.endsWith("->") && name!=="PED::GET_PED_NEARBY_PEDS") assert.ok(writes.has(name),"Review write "+name);
    assert.ok(!/(DIFFICULTY|ACCURACY|SEARCH_RADIUS|DISPATCH_DELAY|SET_PLAYER_WANTED|CLEAR_PLAYER_WANTED|SUPPRESS|IGNORE_PLAYER|MODIFIER|ESCALATE_INCIDENT)/.test(name),name);
    if (name.startsWith("LAW::") || name.startsWith("TASK::")) {
        assert.ok(writes.has(name) || /::_?(GET|HAS|IS|ARE)_/.test(name),"Unreviewed action "+name);
    }
}
assert.equal(signatures.get("correct").sig,"h,i32,h->");
assert.equal((bundle.match(/\bcall\("correct"/g)||[]).length,1);
assert.ok(bundle.includes('call("linked",a,faction,b,false)~=true'));
assert.ok(bundle.includes('call("correct",a,faction,b)'));
assert.equal((bundle.match(/\bv\.native\.call\b/g)||[]).length,1);
assert.ok(!/\brequire\s*\(|\bloadstring\s*\(|\bmemory\.write\b/.test(bundle));
console.log("Reviewed "+names.length+" native bindings. No difficulty settings or global wanted resets.");
const [profilePath,installedPath]=process.argv.slice(2);
if (profilePath) {
    const profile=JSON.parse(readFileSync(profilePath,"utf8").replace(/^\uFEFF/,""));
    assert.equal(profile.build,"1.0.2.1");
    assert.equal(profile.schema,"vise.native_map.v1");
    const available=new Map(profile.natives.map(row=>[row.name,row.hash]));
    for(const name of names) assert.match(available.get(name)??"",/^0x[0-9a-f]{16}$/i,"Unavailable "+name);
    console.log("Matched "+names.length+"/"+names.length+" names in VISE profile "+profile.build+".");
}
const bytes=readFileSync(join(root,"dist","scripts","FairWitness.luau"));
assert.ok(bytes.equals(Buffer.from(bundle)),"File and bundle differ");
if (installedPath) {
    assert.ok(readFileSync(installedPath).equals(bytes),"Installed script differs from build");
    console.log("The installed file is identical to the tested build.");
}
console.log("SHA-256  "+createHash("sha256").update(bytes).digest("hex"));

import {readFileSync, readdirSync} from "node:fs";
import {join} from "node:path";
import {LuauState} from "luau-web";
import {root, bundle, source} from "./build.mjs";
import {strict as assert} from "node:assert";
const state=await LuauState.createAsync({report: line=>console.log(line)});
try {
    const candidate=process.argv[2] ? readFileSync(process.argv[2],"utf8") : bundle;
    assert.ok(candidate===bundle,"File under test differs from the build.");
    state.loadstring(candidate, "FairWitness", true);
    const tests = readdirSync(join(root,"tests")).filter(f=>f.endsWith(".test.luau")).sort();
    if (!tests.length) throw Error("No tests discovered");
    const header=readFileSync(join(root,"tests","harness.luau"),"utf8");
    const fake=readFileSync(join(root,"tests","fake.luau"),"utf8");
    const suite=tests.map(file=>"do\n"+readFileSync(join(root,"tests",file),"utf8")+"\nend").join("\n");
    const run=state.loadstring([source,header,fake,suite,'return passed,failed'].join("\n"),"FairWitnessTests",true);
    const [passed,failed]=await run();
    if (failed || !passed) throw Error(passed+" passed, "+failed+" failed");
    // Run the unmodified distributable, including its real startup call.
    const smoke=state.loadstring([header,fake,
        "local h=fakeHost() local vise=h.v h.sim={enabled=true}",candidate,
        "assert(h.callback and h.unload) h.tick() h.punch() h.tick() h.ko() h.tick()",
        'eq(h.write("TASK_ARREST_PED")[2],h.a.id)',
        'eq(h.write("_CLEAR_PED_CRIMES_FOR_FACTION")[3],h.a.id)',
        'eq(h.contact,1) h.unload("removed") eq(h.contact,0) return true'
    ].join("\n"),"FairWitnessPackage",true);
    assert.equal((await smoke())[0],true);
    console.log("PASS  Unmodified distributable loads, handles a fight and unloads on simulated VISE");
    console.log("Total: "+(passed+1)+" passed, "+failed+" failed");
} catch (error) {
    console.error(String(error).slice(0,800));
    process.exitCode=1;
} finally {state.destroy()}

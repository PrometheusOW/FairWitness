import { readFileSync, mkdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
export const root = dirname(dirname(fileURLToPath(import.meta.url)));
export const modules = ['Config','Native','Memory','World','Policy','Actions','Hud','Interface','Host'];
export const source = modules.map(name => {
    const code = readFileSync(join(root,'src',name+'.luau'),'utf8').trim();
    return '-- '+name+'\nlocal '+name+' = (function()\n'+code+'\nend)()';
}).join('\n\n');
export const start = "Host.start(vise, Config, Native, World, Memory, Policy, Actions, Hud, Interface)";
export const bundle = "-- Fair Witness 0.1.1 | GTA VI 1.0.2.1 / VISE | offline story mode\n-- Generated from src. Change options in Config below.\n"+source+"\n\n"+start+"\n";
if (Buffer.byteLength(bundle)>262144) throw new Error('Exceeded VISE script size');
const dir=join(root,'dist','scripts');
mkdirSync(dir,{recursive:true});
writeFileSync(join(dir,'FairWitness.luau'),bundle);
console.log('Built FairWitness.luau, '+Buffer.byteLength(bundle)+' bytes.');

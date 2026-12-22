// tools/update-corpus.mjs <lines> — writes the records of the sample models in tests/assets/gltf/ that the tests printed
// (tools/update-corpus.sh runs them; kyoten's rendering.md § Decided, 2026-12-21, the owner's "25 in the suite"). Each
// line is `corpus-record <file> <base64>`, the loader's issues of the model file `tests/assets/<file>` as a record holds
// them. Each file is validated by glTF-Validator's npm build, the package `$GLTF_VALIDATOR` names, and its record,
// `<model>/<form>.txt` beside its form's folder, is written as the validator's counts, then the loader's lines, but only
// where those lines are the validator's issues, pointer, code and severity in its order, but for these departures:
//   - UNSUPPORTED_EXTENSION, on neither side: each names it for the extensions it does not read itself;
//   - a refusal at /extensionsRequired/<i>, where the file requires an extension the loader does not read: the loader
//     reads no further, and the validator, which never refuses, is not compared;
//   - NODE_SKINNED_MESH_PARENT_TRANSFORMS named by the loader alone, and NODE_SKINNED_MESH_NON_ROOT a Warning in the
//     validator's report where the loader names it Information: the npm build 2.0.0-dev.3.10 predates the validator's
//     2be17ea (#247), which added the first and made the second a note, and the loader follows its source at 40a561d;
//   - UNUSED_OBJECT named by the validator alone at an accessor a node's EXT_mesh_gpu_instancing attributes name, where
//     the file lists the extension: the validator's source (40a561d) loads it, and the npm build does not.
// Any other difference refuses that file's record, saying both lists, and the tool fails; the rest are written.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const [linesFile] = process.argv.slice(2);
const pkg = process.env.GLTF_VALIDATOR;
if (!linesFile || !pkg) {
    console.error('usage: GLTF_VALIDATOR=<gltf-validator package> node tools/update-corpus.mjs <lines>');
    process.exit(2);
}
const validator = createRequire(import.meta.url)(path.resolve(pkg));
const levels = ['Error', 'Warning', 'Information', 'Hint'];

// The validator's report on the file at `file`, its external files read beside it.
async function report(file) {
    const dir = path.dirname(file);
    return validator.validateBytes(new Uint8Array(fs.readFileSync(file)), {
        maxIssues: 0, writeTimestamp: false, uri: path.basename(file),
        externalResourceFunction: (uri) => new Promise((ok, no) => {
            fs.readFile(path.join(dir, decodeURIComponent(uri)), (e, d) => e ? no(e.toString()) : ok(new Uint8Array(d)));
        }),
    });
}

// The file's JSON, from a .gltf or a .glb's first chunk.
function documentOf(file) {
    const bytes = fs.readFileSync(file);
    if (bytes.length >= 12 && bytes.readUInt32LE(0) === 0x46546c67) {
        const length = bytes.readUInt32LE(12);
        return JSON.parse(bytes.subarray(20, 20 + length).toString('utf8'));
    }
    return JSON.parse(bytes.toString('utf8'));
}

// The accessors a node's EXT_mesh_gpu_instancing attributes name, as pointers.
function instancingAccessors(doc) {
    const out = new Set();
    if (!(doc.extensionsUsed ?? []).includes('EXT_mesh_gpu_instancing')) return out;
    for (const node of doc.nodes ?? []) {
        const attributes = node.extensions?.EXT_mesh_gpu_instancing?.attributes ?? {};
        for (const a of Object.values(attributes)) out.add(`/accessors/${a}`);
    }
    return out;
}

let written = 0, refused = 0;
const lines = fs.readFileSync(linesFile, 'utf8').split('\n').filter((l) => l.startsWith('corpus-record '));
for (const line of lines) {
    const [, file, encoded] = line.split(' ');
    const text = Buffer.from(encoded ?? '', 'base64').toString('utf8');
    const modelFile = path.join('tests/assets', file);
    const doc = documentOf(modelFile);
    const r = await report(modelFile);
    const found = r.issues.messages.map((m) => `issue ${m.pointer ?? `byte ${m.offset}`} ${m.code} ${levels[m.severity]}`);
    const loader = text.split('\n').filter((l) => l.length > 0);
    const departs = [];
    let problem = '';
    const refusal = loader.length === 1 ? /^refused glTF, at \/extensionsRequired\/(\d+): the file requires (\S+), which this loader does not read$/.exec(loader[0]) : null;
    if (loader.length === 1 && loader[0].startsWith('refused ')) {
        if (!refusal || (doc.extensionsRequired ?? [])[Number(refusal[1])] !== refusal[2]) {
            problem = `the loader refused it otherwise than at an extension the file requires: ${loader[0]}`;
        } else {
            departs.push(`refused at the required ${refusal[2]}`);
        }
    } else {
        const instanced = instancingAccessors(doc);
        const ours = loader.filter((l) => {
            if (l.includes(' UNSUPPORTED_EXTENSION ')) return false;
            if (l.includes(' NODE_SKINNED_MESH_PARENT_TRANSFORMS ') && !found.includes(l)) { departs.push(l); return false; }
            return true;
        });
        const theirs = found.map((l) => {
            if (!l.endsWith(' NODE_SKINNED_MESH_NON_ROOT Warning')) return l;
            const note = l.replace(/ Warning$/, ' Information');
            departs.push(`${note}, not a Warning`);
            return note;
        }).filter((l) => {
            if (l.includes(' UNSUPPORTED_EXTENSION ')) return false;
            const m = /^issue (\S+) UNUSED_OBJECT /.exec(l);
            if (m && instanced.has(m[1]) && !loader.includes(l)) { departs.push(`not ${l}`); return false; }
            return true;
        });
        if (ours.join('\n') !== theirs.join('\n')) {
            problem = `its issues are not glTF-Validator's:\n  the loader's:\n${ours.map((l) => '    ' + l).join('\n')}\n  the validator's:\n${theirs.map((l) => '    ' + l).join('\n')}`;
        }
    }
    const record = path.join('tests/assets', path.dirname(path.dirname(file)), path.basename(path.dirname(file)) + '.txt');
    if (problem) {
        console.error(`update-corpus: ${record} not written: ${problem}`);
        refused++;
        continue;
    }
    // A model the loader refuses has nothing loaded to count: its record is its refusal.
    const i = r.info;
    const counts = refusal ? [] : [
        `draw calls ${i.drawCallCount}`, `vertices ${i.totalVertexCount}`, `triangles ${i.totalTriangleCount}`,
        `uv sets ${i.maxUVs}`, `influences ${i.maxInfluences}`, `attributes ${i.maxAttributes}`,
        `materials ${i.materialCount}`, `animations ${i.animationCount}`,
    ];
    const head = refusal
        ? `# ${file}: the loader's refusal (tools/update-corpus.sh)`
        : `# ${file}: glTF-Validator ${r.validatorVersion}'s counts, then the loader's issues (tools/update-corpus.sh)`;
    fs.writeFileSync(record, [head, ...counts, ...loader].join('\n') + '\n');
    console.log(`wrote ${record}${departs.length ? ` (departing: ${departs.join('; ')})` : ''}`);
    written++;
}
console.log(`update-corpus: ${written} written, ${refused} refused`);
process.exit(refused ? 1 : 0);

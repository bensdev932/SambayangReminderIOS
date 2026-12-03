import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const versionJson = JSON.parse(fs.readFileSync(path.join(root, 'version.json'), 'utf8'));
const infoPlist = fs.readFileSync(path.join(root, 'Support', 'Info.plist'), 'utf8');
const altstoreSource = JSON.parse(fs.readFileSync(path.join(root, 'altstore-source.json'), 'utf8'));

function extractPlistValue(xml, key) {
  const regex = new RegExp(`<key>${key}<\\/key>\\s*<string>([^<]+)<\\/string>`);
  const match = xml.match(regex);
  return match ? match[1].trim() : null;
}

const plistVersion = extractPlistValue(infoPlist, 'CFBundleShortVersionString');
const plistBuild = extractPlistValue(infoPlist, 'CFBundleVersion');
const altVersion = altstoreSource?.apps?.[0]?.versions?.[0]?.version;

console.log('Auditing iOS Version Manifest Synchronization:');
console.log(`  • version.json (version): ${versionJson.version}`);
console.log(`  • version.json (code):    ${versionJson.versionCode}`);
console.log(`  • Support/Info.plist ver: ${plistVersion}`);
console.log(`  • Support/Info.plist bld: ${plistBuild}`);
console.log(`  • altstore-source ver:    ${altVersion}`);

const semverRegex = /^\d+\.\d+\.\d+(-[0-9A-Za-z-.]+)?$/;
if (!semverRegex.test(versionJson.version)) {
  console.error(`Invalid SemVer in version.json: ${versionJson.version}`);
  process.exit(1);
}

if (versionJson.version !== plistVersion) {
  console.error(`Mismatch: version.json (${versionJson.version}) != Support/Info.plist (${plistVersion})`);
  process.exit(1);
}

if (String(versionJson.versionCode) !== String(plistBuild)) {
  console.error(`Mismatch: version.json versionCode (${versionJson.versionCode}) != Support/Info.plist CFBundleVersion (${plistBuild})`);
  process.exit(1);
}

if (versionJson.version !== altVersion) {
  console.error(`Mismatch: version.json (${versionJson.version}) != altstore-source.json (${altVersion})`);
  process.exit(1);
}

if (!versionJson.downloadUrl?.includes(`v${versionJson.version}/`)) {
  console.error(`Mismatch: version.json downloadUrl does not match v${versionJson.version}`);
  process.exit(1);
}

console.log('All iOS version manifests and build numbers are strictly synchronized.');

// What building Flight's desktop library needs, checked before anything compiles (user, 2026-12-25): Haxe, Node, Rust
// through rustup and a C/C++ compiler are installed by the user; CMake, which only SDL's source build uses, is fetched
// here at a pinned version, checked against Kitware's published SHA-256 and cached in lime-flight's cache, so it is never
// an install requirement. preflight() lists every missing item at once, with the install command for this system, and
// stops before a compile can fail halfway.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { closeSync, existsSync, mkdirSync, openSync, readFileSync, readdirSync, renameSync, rmSync, statSync, utimesSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const cmakeVersion = '3.31.6';
// Kitware's cmake-3.31.6-SHA-256.txt
const cmakeReleases = {
  'linux-x64': { file: 'cmake-3.31.6-linux-x86_64.tar.gz', sha256: '5a1133ff103c71eb5120e2cc3de922733e7d8a26a98ae716397e8676adb367bf', bin: 'bin/cmake' },
  'linux-arm64': { file: 'cmake-3.31.6-linux-aarch64.tar.gz', sha256: 'b4cc788d63112b2749b40627e719eb5d3b8ed8f00c36d77189f4019cfe64bc9e', bin: 'bin/cmake' },
  'darwin-x64': { file: 'cmake-3.31.6-macos-universal.tar.gz', sha256: '330b9514f5112e5ed4fb08b8b05803b776fd9b539a6ae12927d14dcc0ee2ba8d', bin: 'CMake.app/Contents/bin/cmake' },
  'darwin-arm64': { file: 'cmake-3.31.6-macos-universal.tar.gz', sha256: '330b9514f5112e5ed4fb08b8b05803b776fd9b539a6ae12927d14dcc0ee2ba8d', bin: 'CMake.app/Contents/bin/cmake' },
  'win32-x64': { file: 'cmake-3.31.6-windows-x86_64.zip', sha256: 'd163cd3ab4959b0a53fa8988f2ddbd2e6c501658201e6a154386bad9dbe4f836', bin: 'bin/cmake.exe' },
};

// A cached build another checkout or project may still be using is kept: an entry goes only when nothing has used it for
// this long (review ruling, 2026-12-26). Two checkouts with different sources share the per-user cache.
const unusedDays = 14;

/** Records that the cached entry at directory was just used, in a stamp beside it (the entry's own files are read-only) */
export function markCacheUsed(directory) {
  const stamp = `${directory}.used`;
  const now = new Date();
  try {
    utimesSync(stamp, now, now);
  } catch {
    closeSync(openSync(stamp, 'a'));
  }
}

/**
  Removes the cache entries chosen by belongs(name) that nothing has used for unusedDays, never keep (the entry just
  built or used) nor one still being built. Call it only after building a new entry: a build that only reused one
  prunes nothing. An entry with no stamp counts from its own last change.
**/
export function pruneUnusedCache(cache, belongs, keep) {
  const cutoff = Date.now() - unusedDays * 24 * 60 * 60 * 1000;
  const entries = readdirSync(cache).filter(name => belongs(name) && !name.includes('.building-') && !name.endsWith('.used')
    && !name.endsWith('.symbols') && path.join(cache, name) !== keep);
  for (const name of entries) {
    const entry = path.join(cache, name);
    const stamp = `${entry}.used`;
    const lastUse = statSync(existsSync(stamp) ? stamp : entry).mtimeMs;
    if (lastUse >= cutoff) continue;
    for (const target of [entry, `${entry}.symbols`, stamp]) rmSync(target, { recursive: true, force: true });
  }
}

/** lime-flight's per-user cache: Lime's config value FLIGHT_NATIVE_CACHE, else lime-flight/native in the OS cache */
export function nativeCache() {
  const configured = limeConfig('FLIGHT_NATIVE_CACHE');
  if (configured) return configured;
  const home = os.homedir();
  const base = process.platform === 'win32' ? (process.env.LOCALAPPDATA ?? path.join(home, 'AppData', 'Local'))
    : process.platform === 'darwin' ? path.join(home, 'Library', 'Caches')
    : (process.env.XDG_CACHE_HOME || path.join(home, '.cache'));
  return path.join(base, 'lime-flight', 'native');
}

// As Lime's ConfigHelper: LIME_CONFIG, else ~/.lime/config.xml; a <set name=... value=.../>
export function limeConfig(name) {
  const file = process.env.LIME_CONFIG || path.join(os.homedir(), '.lime', 'config.xml');
  if (!existsSync(file)) return null;
  const match = readFileSync(file, 'utf8').match(new RegExp(`<set\\s+name="${name}"\\s+value="([^"]*)"`));
  return match && match[1] ? match[1] : null;
}

/** The pinned CMake's program, downloading and unpacking it into the cache the first time */
export async function ensureCMake() {
  const release = cmakeReleases[`${process.platform}-${process.arch}`];
  if (!release) throw new Error(`No pinned CMake for ${process.platform} ${process.arch}`);
  const directory = path.join(nativeCache(), `cmake-${cmakeVersion}`);
  const program = path.join(directory, release.bin);
  if (existsSync(program)) return program;
  const url = `https://github.com/Kitware/CMake/releases/download/v${cmakeVersion}/${release.file}`;
  process.stderr.write(`Fetching CMake ${cmakeVersion} for SDL's source build (once, into ${directory}).\n`);
  const response = await fetch(url);
  if (!response.ok) throw new Error(`Could not download ${url}: HTTP ${response.status}`);
  const bytes = Buffer.from(await response.arrayBuffer());
  const digest = createHash('sha256').update(bytes).digest('hex');
  if (digest !== release.sha256) throw new Error(`${release.file} has SHA-256 ${digest}, not Kitware's ${release.sha256}`);
  mkdirSync(path.dirname(directory), { recursive: true });
  const unpacking = `${directory}.unpacking-${process.pid}`;
  rmSync(unpacking, { recursive: true, force: true });
  mkdirSync(unpacking, { recursive: true });
  const archive = path.join(unpacking, release.file);
  writeFileSync(archive, bytes);
  // tar reads .tar.gz everywhere and .zip on Windows 10 and later
  const result = spawnSync('tar', ['-xf', archive, '-C', unpacking, '--strip-components=1'], { stdio: ['ignore', 'ignore', 'pipe'], encoding: 'utf8' });
  rmSync(archive, { force: true });
  if (result.status !== 0) {
    rmSync(unpacking, { recursive: true, force: true });
    throw new Error(`Could not unpack ${release.file}: ${result.stderr || result.error}`);
  }
  // Only the program and the modules it reads are kept: the documentation, GUI and man pages are most of the archive
  for (const name of ['doc', 'man', 'share/aclocal', 'share/bash-completion', 'share/emacs', 'share/vim', 'bin/cmake-gui', 'bin/ccmake'])
    rmSync(path.join(unpacking, name), { recursive: true, force: true });
  rmSync(directory, { recursive: true, force: true });
  renameSync(unpacking, directory);
  return program;
}

/**
	Everything a native build needs, checked at once. Throws one error naming each missing item and the command that
	installs it here; returns nothing when all are present. `hashLink`: the build includes Flight's HashLink adapter.
**/
export function preflight({ hashLink = false } = {}) {
  const missing = [];
  const install = installCommands();
  if (!found('cargo', ['--version']) || !found('rustc', ['--version']))
    missing.push(`Rust (cargo and rustc), through rustup: ${install.rust}`);
  const cc = process.env.CC ?? (process.platform === 'win32' ? null : 'cc');
  const cxx = process.env.CXX ?? (process.platform === 'win32' ? null : 'c++');
  if (process.platform !== 'win32') {
    const compilers = [cc, cxx].filter(compiler => !found(compiler, ['--version']));
    if (!found('make', ['--version'])) compilers.push('make');
    if (compilers.length) missing.push(`a C and C++ compiler with make (${compilers.join(', ')} not found): ${install.compiler}`);
  }
  if (!found('tar', ['--version'])) missing.push(`tar, to unpack the pinned CMake: ${install.tar}`);
  // build-flight-desktop.mjs keeps each Linux library's symbols with objcopy before Flight strips it
  if (process.platform === 'linux' && !found('objcopy', ['--version'])) missing.push(`objcopy (binutils), to keep the libraries' symbols: ${install.binutils}`);
  if (missing.length) {
    throw new Error(`Building Flight's native library${hashLink ? ' and its HashLink adapter' : ''} needs:\n` +
      missing.map(item => `  - ${item}`).join('\n') +
      '\nInstall them and build again. Nothing was compiled. (Or pass -Dflight_native=<dir> with a prebuilt Flight desktop package.)');
  }
}

function found(command, commandArgs) {
  if (!command) return false;
  const result = spawnSync(command, commandArgs, { stdio: 'ignore' });
  return !result.error && result.status === 0;
}

// The install commands for the detected system (/etc/os-release ID and ID_LIKE)
function installCommands() {
  const rust = 'curl --proto =https --tlsv1.2 -sSf https://sh.rustup.rs | sh';
  if (process.platform === 'darwin') return { rust, compiler: 'xcode-select --install', tar: 'xcode-select --install', binutils: 'xcode-select --install' };
  if (process.platform === 'win32') return { rust: 'winget install Rustlang.Rustup', compiler: 'install Visual Studio Build Tools with the C++ workload', tar: 'Windows 10 or later includes tar', binutils: '' };
  const release = existsSync('/etc/os-release') ? readFileSync('/etc/os-release', 'utf8') : '';
  const ids = [...release.matchAll(/^(?:ID|ID_LIKE)=["']?([^"'\n]+)/gm)].flatMap(match => match[1].split(/\s+/));
  const family = ['debian', 'ubuntu', 'fedora', 'rhel', 'arch', 'suse', 'opensuse', 'alpine'].find(id => ids.includes(id));
  switch (family) {
    case 'debian': case 'ubuntu': return { rust, compiler: 'sudo apt-get install build-essential', tar: 'sudo apt-get install tar', binutils: 'sudo apt-get install binutils' };
    case 'fedora': case 'rhel': return { rust, compiler: 'sudo dnf install gcc gcc-c++ make', tar: 'sudo dnf install tar', binutils: 'sudo dnf install binutils' };
    case 'arch': return { rust, compiler: 'sudo pacman -S --needed base-devel', tar: 'sudo pacman -S tar', binutils: 'sudo pacman -S binutils' };
    case 'suse': case 'opensuse': return { rust, compiler: 'sudo zypper install gcc gcc-c++ make', tar: 'sudo zypper install tar', binutils: 'sudo zypper install binutils' };
    case 'alpine': return { rust, compiler: 'sudo apk add build-base', tar: 'sudo apk add tar', binutils: 'sudo apk add binutils' };
    default: return { rust, compiler: 'install gcc, g++ and make with your package manager', tar: 'install tar with your package manager', binutils: 'install binutils with your package manager' };
  }
}

// node lime/tools/flight/flight-toolchain.mjs --preflight [--hashlink]: lists what a native build still needs on this
// machine, with the command that installs each, or says nothing is missing
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url) && process.argv.includes('--preflight')) {
  try {
    preflight({ hashLink: process.argv.includes('--hashlink') });
    process.stdout.write(`Nothing missing: this machine (${process.platform} ${process.arch}) can build Flight's native library.\n`);
  } catch (error) {
    process.stderr.write(`${error.message}\n`);
    process.exit(1);
  }
}

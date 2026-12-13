// Gera o projeto Android em app-android/projeto a partir do twa-manifest.json.
// Os icones vem do repositorio; o Bubblewrap so aceita URL, por isso o servidor local.
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { readFile, writeFile, rm, mkdir } from 'node:fs/promises';
import { homedir } from 'node:os';
import { dirname, extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const pastaApp = dirname(fileURLToPath(import.meta.url));
const raiz = dirname(pastaApp);
const destino = join(pastaApp, 'projeto');
const bubblewrap = process.env.BUBBLEWRAP_DIR || join(homedir(), '.bubblewrap/cli');
const exigir = createRequire(join(bubblewrap, 'package.json'));
const { TwaManifest, TwaGenerator, ConsoleLog, fetchUtils } = exigir('@bubblewrap/core');
fetchUtils.setFetchEngine('node-fetch');

const dados = JSON.parse(await readFile(join(pastaApp, 'twa-manifest.json'), 'utf8'));
const chavesDeIcone = ['iconUrl', 'maskableIconUrl', 'monochromeIconUrl'];
const permitidos = new Set([
  ...chavesDeIcone.map((c) => dados[c]),
  ...dados.shortcuts.flatMap((a) => [a.chosenIconUrl, a.chosenMaskableIconUrl]),
]);
const tipos = { '.png': 'image/png', '.svg': 'image/svg+xml' };

const servidor = createServer(async (req, res) => {
  const arquivo = req.url.slice(1);
  if (!permitidos.has(arquivo)) return res.writeHead(404).end();
  const conteudo = await readFile(join(raiz, arquivo));
  res.writeHead(200, { 'content-type': tipos[extname(arquivo)] }).end(conteudo);
});
await new Promise((pronto) => servidor.listen(0, '127.0.0.1', pronto));
const base = `http://127.0.0.1:${servidor.address().port}/`;

for (const c of chavesDeIcone) dados[c] = base + dados[c];
for (const a of dados.shortcuts) {
  a.chosenIconUrl = base + a.chosenIconUrl;
  a.chosenMaskableIconUrl = base + a.chosenMaskableIconUrl;
}

const manifesto = new TwaManifest(dados);
manifesto.generatorApp = 'bubblewrap-cli';
const erro = manifesto.validate();
if (erro) throw new Error(erro);

await rm(destino, { recursive: true, force: true });
await mkdir(destino, { recursive: true });
await new TwaGenerator().createTwaProject(destino, manifesto, new ConsoleLog('app'));

async function trocar(arquivo, de, para) {
  const caminho = join(destino, arquivo);
  const texto = await readFile(caminho, 'utf8');
  if (!texto.includes(de)) throw new Error(`O modelo do Bubblewrap mudou: nao achei "${de}" em ${arquivo}`);
  await writeFile(caminho, texto.replaceAll(de, para));
}

// O jcenter foi desativado; o modelo do Bubblewrap ainda aponta para ele.
await trocar('build.gradle', 'jcenter()', 'mavenCentral()');

// O login mora no Chrome, mas o app nao deve entrar em backup automatico do aparelho.
await trocar('app/src/main/AndroidManifest.xml', 'android:allowBackup="true"', 'android:allowBackup="false"');

// A biblioteca cria um atalho "Site Settings", em ingles, que tira o do Coral Assist do menu.
// enableSiteSettingsShortcut=false nao serve: o app fecha ao abrir (androidbrowserhelper 2.8.0).
const abertura = `app/src/main/java/${manifesto.packageId.replaceAll('.', '/')}/LauncherActivity.java`;
const chamada = 'super.onCreate(savedInstanceState);';
await trocar(abertura, chamada, `${chamada}
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) {
            getSystemService(android.content.pm.ShortcutManager.class).removeDynamicShortcuts(
                    java.util.Collections.singletonList(
                            "android.support.customtabs.action.SITE_SETTINGS_SHORTCUT"));
        }`);

servidor.closeAllConnections();
servidor.close();
console.log(`Projeto gerado: ${manifesto.packageId} ${manifesto.appVersionName} (${manifesto.appVersionCode})`);
process.exit(0);

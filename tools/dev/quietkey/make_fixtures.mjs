// 用栖钥自己的 core.mjs 生成导入测试用的文件（docs/modules/authenticator.md 第 9 节）。
//
// 用法（在项目根目录）：
//   1. 下载栖钥 dist/core.mjs（看的是提交 2fbd2bcf4f90dcbb158e9b8cea71d1db7d3cbaf8）：
//      https://raw.githubusercontent.com/tianyin231/QuietKey2fa/2fbd2bcf4f90dcbb158e9b8cea71d1db7d3cbaf8/dist/core.mjs
//   2. node tools/dev/quietkey/make_fixtures.mjs <core.mjs 的路径> test/fixtures/authenticator/quietkey
//
// 生成的文件（都是假的测试密钥）：
//   encrypted.json  栖钥加密备份（主密码见 PASSWORD，也写在 expected.json 里），60 万次 PBKDF2，和栖钥 App「备份与恢复」导出的一样
//   plain.json      明文账号（serializeAccounts 'json'）
//   uris.txt        明文验证链接（serializeAccounts 'uri'）
//   secrets.txt     明文密钥（serializeAccounts 'text'）
//   header.csv      带表头的 CSV；plain.csv 不带表头的（服务名称,账号,密钥）
//   expected.json   栖钥的 parseInput / decryptVault 读上面每个文件得到的账号（去掉随机的 id），测试拿来对
import { readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [corePath, outDir] = process.argv.slice(2);
if (!corePath || !outDir) {
  console.error('用法：node make_fixtures.mjs <core.mjs> <输出目录>');
  process.exit(1);
}
const core = await import(pathToFileURL(resolve(corePath)).href);

const PASSWORD = 'quietkey-test 主密码';

// 几种设置都有：默认的、SHA256 8 位 60 秒、常用、名称里有冒号和中文、没有账号
const accounts = [
  { issuer: 'GitHub', account: 'me@example.com', secret: 'JBSWY3DPEHPK3PXP', group: '工作', favorite: true },
  { issuer: '支付宝', account: '138 0000 0000', secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', algorithm: 'SHA256', digits: 8, period: 60, group: '个人' },
  { issuer: 'Example: Inc', account: 'a+b@example.com', secret: 'MFRGGZDFMZTWQ2LK', algorithm: 'SHA512' },
  { issuer: 'NoAccount', account: '', secret: 'ONSWG4TFOQYTEMZU' },
].map(core.normalizeAccount);

const strip = (list) => list.map(({ id, ...rest }) => rest);
const write = (name, text) => writeFileSync(join(outDir, name), text);

const salt = crypto.getRandomValues(new Uint8Array(16));
const key = await core.deriveKey(PASSWORD, salt);
const envelope = await core.encryptVault(accounts, key, salt);
write('encrypted.json', JSON.stringify(envelope, null, 2));
write('plain.json', core.serializeAccounts(accounts, 'json'));
write('uris.txt', core.serializeAccounts(accounts, 'uri'));
write('secrets.txt', core.serializeAccounts(accounts, 'text'));
write(
  'header.csv',
  'issuer,account,secret,algorithm,digits,period,group\n' +
    'GitHub,me@example.com,JBSWY3DPEHPK3PXP,SHA1,6,30,工作\n' +
    '"Quoted, Inc","say ""hi""",GEZDGNBVGY3TQOJQ,sha-256,8,60,\n',
);
write('plain.csv', 'GitHub,me@example.com,JBSWY3DPEHPK3PXP\n支付宝,,GEZD GNBV GY3T QOJQ\n');

const file = (name) => readFileSync(join(outDir, name), 'utf8');
const read = (name) => strip(core.parseInput(file(name)));
const expected = {
  password: PASSWORD,
  'encrypted.json': strip((await core.decryptVault(JSON.parse(file('encrypted.json')), PASSWORD)).accounts),
  'plain.json': read('plain.json'),
  'uris.txt': read('uris.txt'),
  'secrets.txt': read('secrets.txt'),
  'header.csv': read('header.csv'),
  'plain.csv': read('plain.csv'),
};
write('expected.json', JSON.stringify(expected, null, 2) + '\n');
console.log('done');

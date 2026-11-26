/// 文件的大类（决定图标、网格里有没有缩略图、以后用哪种预览）。纯逻辑，只看扩展名。
enum FileKind {
  folder,
  image,
  pdf,
  markdown,
  code,
  text,
  audio,
  video,
  archive,
  other,
}

/// 扩展名（小写、不带点）；没有扩展名时是空字符串。`.gitignore` 这种点开头的文件名不算扩展名
String extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

FileKind kindOfName(String name) {
  final ext = extensionOf(name);
  if (ext.isEmpty) {
    return _textNames.contains(name.toLowerCase())
        ? FileKind.text
        : FileKind.other;
  }
  return _byExtension[ext] ?? FileKind.other;
}

/// 能在网格里显示缩略图的图片（heic 要看系统能不能解码，解码失败时退回图标）
bool hasThumbnail(String name) => kindOfName(name) == FileKind.image;

const _textNames = {
  'readme',
  'license',
  'makefile',
  'dockerfile',
  '.gitignore',
  '.gitattributes',
  '.editorconfig',
  '.env',
};

const _images = [
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'heif',
  'ico',
];
const _markdown = ['md', 'markdown'];
const _code = [
  'dart',
  'js',
  'mjs',
  'cjs',
  'ts',
  'jsx',
  'tsx',
  'py',
  'java',
  'kt',
  'kts',
  'c',
  'h',
  'cpp',
  'hpp',
  'cc',
  'cxx',
  'cs',
  'go',
  'rs',
  'swift',
  'm',
  'mm',
  'rb',
  'php',
  'sh',
  'bash',
  'zsh',
  'ps1',
  'psm1',
  'bat',
  'cmd',
  'lua',
  'sql',
  'html',
  'htm',
  'css',
  'scss',
  'sass',
  'less',
  'xml',
  'json',
  'jsonc',
  'yaml',
  'yml',
  'toml',
  'ini',
  'gradle',
  'vue',
  'svelte',
  'r',
  'pl',
  'scala',
  'groovy',
  'cmake',
  'arb',
  'plist',
  'svg',
];
const _text = [
  'txt',
  'log',
  'csv',
  'tsv',
  'conf',
  'cfg',
  'properties',
  'env',
  'lrc',
  'srt',
  'ass',
  'ssa',
  'vtt',
  'nfo',
  'rst',
  'tex',
  'diff',
  'patch',
];
const _audio = [
  'mp3',
  'flac',
  'm4a',
  'aac',
  'wav',
  'ogg',
  'opus',
  'wma',
  'ape',
  'alac',
  'aiff',
];
const _video = [
  'mp4',
  'mkv',
  'mov',
  'avi',
  'wmv',
  'flv',
  'webm',
  'm4v',
  'ts',
  'm2ts',
  '3gp',
];
const _archive = [
  'zip',
  'rar',
  '7z',
  'tar',
  'gz',
  'tgz',
  'bz2',
  'xz',
  'zst',
  'iso',
  'apk',
];

final Map<String, FileKind> _byExtension = {
  for (final e in _code) e: FileKind.code,
  for (final e in _text) e: FileKind.text,
  for (final e in _images) e: FileKind.image,
  for (final e in _markdown) e: FileKind.markdown,
  for (final e in _audio) e: FileKind.audio,
  // .ts 既是 TypeScript 又是视频流；在文件夹里更常见的是代码，放在 code 之后不覆盖
  for (final e in _video)
    if (!_code.contains(e)) e: FileKind.video,
  for (final e in _archive) e: FileKind.archive,
  'pdf': FileKind.pdf,
};

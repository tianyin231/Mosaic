import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/entry_list.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

final _t0 = DateTime.utc(2026, 12, 4);

VaultEntry _e(
  String id, {
  String title = '',
  String username = '',
  List<String> urls = const [],
  String password = '',
  String group = '',
  String notes = '',
  bool favorite = false,
  List<VaultField> fields = const [],
  int created = 0,
}) => VaultEntry(
  id: id,
  createdAt: _t0.add(Duration(minutes: created)),
  updatedAt: _t0,
  title: title,
  username: username,
  urls: urls,
  password: password,
  group: group,
  notes: notes,
  favorite: favorite,
  fields: fields,
);

void main() {
  test('显示的名字：名称 → 用户名 → 网址的域名 → 没有', () {
    expect(entryDisplayTitle(_e('a', title: ' GitHub ')), 'GitHub');
    expect(entryDisplayTitle(_e('a', username: 'me@x.com')), 'me@x.com');
    expect(
      entryDisplayTitle(_e('a', urls: ['', 'https://www.github.com/login'])),
      'github.com',
    );
    expect(entryDisplayTitle(_e('a', urls: ['github.com'])), 'github.com');
    expect(entryDisplayTitle(_e('a', password: 'x')), isNull);
  });

  test('排序：常用在上，其余按名字（中文按拼音），一样时先建的在前', () {
    final sorted = sortEntries([
      _e('1', title: 'Zebra'),
      _e('2', title: '支付宝'),
      _e('3', title: 'apple'),
      _e('4', title: '工商银行', favorite: true),
      _e('5', title: 'Apple', created: 5),
      _e('6'),
    ]);
    expect([for (final e in sorted) e.id], ['4', '3', '5', '1', '2', '6']);
  });

  test('搜索：名称、用户名、网址、分组、备注、字段名；拼音和首字母；几个词可以对上不同的项', () {
    final all = [
      // 「工商银行」的「行」是多音字（拼音表取 xing），拿不准，换一个
      _e('bank', title: '支付宝', group: '工作'),
      _e(
        'gh',
        title: 'GitHub',
        username: 'me@example.com',
        urls: ['github.com'],
      ),
      _e('note', title: 'X', notes: '找回问题在抽屉里'),
      _e(
        'field',
        title: 'Y',
        fields: const [VaultField(id: 'f', label: '恢复码', value: 'zzz')],
      ),
      _e('pw', title: 'Z', password: 'secretword'),
    ];
    List<String> ids(String q) => [for (final e in searchEntries(all, q)) e.id];
    expect(ids(''), ['bank', 'gh', 'note', 'field', 'pw']);
    expect(ids('zfb'), ['bank']);
    expect(ids('zhifu'), ['bank']);
    expect(ids('EXAMPLE'), ['gh']);
    expect(ids('github 工作'), isEmpty);
    expect(ids('支付 工作'), ['bank']);
    expect(ids('抽屉'), ['note']);
    expect(ids('恢复'), ['field']);
    // 不搜密码、字段内容
    expect(ids('secretword'), isEmpty);
    expect(ids('zzz'), isEmpty);
  });

  test('分组：去掉空格、去重，按拼音排；没填的不算', () {
    final all = [
      _e('1', group: '工作'),
      _e('2', group: ' 工作 '),
      _e('3', group: 'Bank'),
      _e('4', group: '个人'),
      _e('5'),
      _e('6', group: '   '),
    ];
    expect(entryGroups(all), ['Bank', '个人', '工作']);
    expect(entryGroups([_e('x')]), isEmpty);
  });

  test('按分组筛选：null 是全部，空字符串是未分组，其余按名字（去掉空格比）', () {
    final all = [
      _e('1', group: '工作'),
      _e('2', group: ' 工作 '),
      _e('3', group: '个人'),
      _e('4'),
      _e('5', group: '  '),
    ];
    List<String> ids(String? g) => [
      for (final e in filterByGroup(all, g)) e.id,
    ];
    expect(ids(null), ['1', '2', '3', '4', '5']);
    expect(ids('工作'), ['1', '2']);
    expect(ids(''), ['4', '5']);
    expect(ids('没有的分组'), isEmpty);
  });

  test('命令面板的搜索：名字对上的在前，其余照列表的顺序；不搜密码', () {
    final entries = [
      _e('note', title: 'Bank', notes: 'github 的恢复码'),
      _e('user', title: 'Work mail', username: 'git@example.com'),
      _e('fav', title: 'Zeta', group: 'git', favorite: true),
      _e('gh', title: 'GitHub'),
      _e('gl', title: '极客', username: 'me'), // 拼音 jike，不对
      _e('pw', title: 'Other', password: 'github'),
    ];
    List<String> ids(String q) => [
      for (final e in searchEntriesRanked(entries, q)) e.id,
    ];
    // GitHub 名字对上，排最前；其余按列表顺序（常用的 Zeta 在上，再按名字）
    expect(ids('git'), ['gh', 'fav', 'note', 'user']);
    expect(ids('jk'), ['gl']); // 首字母
  });
}

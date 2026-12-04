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
}

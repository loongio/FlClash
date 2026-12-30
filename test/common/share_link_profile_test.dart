import 'package:fl_clash/common/common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildShareLinkProfileConfig', () {
    test('builds minimal bootstrap config without GEOIP/GEOSITE rules', () {
      final config = buildShareLinkProfileConfig(
        proxies: [
          {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
        ],
        fullRulesReady: false,
      );

      final dns = config['dns'] as Map<String, Object?>;
      expect(dns['enable'], isTrue);
      expect(dns['default-nameserver'], contains('223.5.5.5'));
      expect(
        dns['proxy-server-nameserver'],
        contains('https://223.5.5.5/dns-query'),
      );
      expect(dns['nameserver'], contains('https://dns.alidns.com/dns-query'));
      expect(
        (dns['fallback-filter'] as Map<String, Object?>)['geoip'],
        isFalse,
      );

      final rules = (config['rules'] as List).cast<String>();
      expect(rules, contains('AND,((NETWORK,UDP),(DST-PORT,443)),REJECT-DROP'));
      expect(
        rules,
        contains('AND,((NETWORK,UDP),(DST-PORT,3478/19302)),REJECT-DROP'),
      );
      expect(rules, contains('DOMAIN-KEYWORD,stun,REJECT-DROP'));
      expect(rules, contains('DST-PORT,853,REJECT'));
      expect(rules, contains('DOMAIN-SUFFIX,google.cn,PROXY'));
      expect(rules, contains('DOMAIN-SUFFIX,gvt1.com,PROXY'));
      expect(rules, contains('DOMAIN-SUFFIX,xn--ngstr-lra8j.com,PROXY'));
      expect(rules, contains('DOMAIN-SUFFIX,github.com,PROXY'));
      expect(
        rules.any((r) => r.startsWith('GEOIP,') || r.startsWith('GEOSITE,')),
        isFalse,
      );
      expect(rules.last, 'MATCH,PROXY');
    });

    test('builds full rules with Google proxy before CN direct', () {
      final config = buildShareLinkProfileConfig(
        proxies: [
          {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
        ],
        fullRulesReady: true,
      );

      final dns = config['dns'] as Map<String, Object?>;
      expect((dns['fallback-filter'] as Map<String, Object?>)['geoip'], isTrue);

      final rules = (config['rules'] as List).cast<String>();
      expect(rules, contains('GEOSITE,private,DIRECT'));
      expect(rules, contains('GEOIP,LAN,DIRECT,no-resolve'));
      expect(rules, contains('GEOSITE,cn,DIRECT'));
      expect(rules, contains('GEOIP,CN,DIRECT,no-resolve'));

      final googleIdx = rules.indexOf('DOMAIN-SUFFIX,google.cn,PROXY');
      final cnIdx = rules.indexOf('GEOSITE,cn,DIRECT');
      expect(googleIdx, greaterThan(-1));
      expect(cnIdx, greaterThan(googleIdx));
      expect(rules.last, 'MATCH,PROXY');
    });
  });

  group('mergeShareLinkProxies & upgradeShareLinkConfigToFullRules', () {
    test('appends new proxies with unique names into PROXY group', () {
      final initial = buildShareLinkProfileConfig(
        proxies: [
          {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
        ],
        fullRulesReady: false,
      );
      final merged = mergeShareLinkProxies(initial, [
        {'name': 'HK', 'type': 'hy2', 'server': 'hk2.example.com'},
      ], fullRulesReady: false);

      final proxies = merged['proxies'] as List<Map<String, dynamic>>;
      expect(proxies.map((p) => p['name']).toList(), ['HK', 'HK-01']);

      final groups = merged['proxy-groups'] as List<Map<String, dynamic>>;
      expect(groups.first['name'], 'PROXY');
      expect(groups.first['proxies'], ['HK', 'HK-01']);

      final upgraded = upgradeShareLinkConfigToFullRules(merged);
      final upgradedRules = (upgraded['rules'] as List).cast<String>();
      expect(upgradedRules, contains('GEOSITE,cn,DIRECT'));
      expect((upgraded['proxies'] as List).length, 2);
    });
  });

  group('parseClipboardLinks', () {
    test('extracts unique share links and http urls', () {
      const raw = '''
        vless://id@a.test:443#A
        not-a-link
        hy2://pass@b.test:443#B
        vless://id@a.test:443#A
        https://sub.example.com/clash.yaml
      ''';
      expect(parseClipboardLinks(raw), [
        'vless://id@a.test:443#A',
        'hy2://pass@b.test:443#B',
        'https://sub.example.com/clash.yaml',
      ]);
    });
  });
}

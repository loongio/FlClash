import 'package:fl_clash/models/custom_proxy_names.dart';

import 'string.dart';

const shareLinkProxyGroupName = 'PROXY';
const shareLinkDefaultProfileLabel = 'Share Links';

const _leakBlockingRules = [
  'AND,((NETWORK,UDP),(DST-PORT,443)),REJECT-DROP',
  'AND,((NETWORK,UDP),(DST-PORT,3478/19302)),REJECT-DROP',
  'DOMAIN-KEYWORD,stun,REJECT-DROP',
  'DST-PORT,853,REJECT',
];

const _lanDirectRules = [
  'DOMAIN-SUFFIX,local,DIRECT',
  'DOMAIN-SUFFIX,lan,DIRECT',
  'IP-CIDR,10.0.0.0/8,DIRECT,no-resolve',
  'IP-CIDR,100.64.0.0/10,DIRECT,no-resolve',
  'IP-CIDR,127.0.0.0/8,DIRECT,no-resolve',
  'IP-CIDR,169.254.0.0/16,DIRECT,no-resolve',
  'IP-CIDR,172.16.0.0/12,DIRECT,no-resolve',
  'IP-CIDR,192.168.0.0/16,DIRECT,no-resolve',
  'IP-CIDR6,::1/128,DIRECT,no-resolve',
  'IP-CIDR6,fc00::/7,DIRECT,no-resolve',
  'IP-CIDR6,fe80::/10,DIRECT,no-resolve',
];

// Placed before CN direct rules so Google/legacy Android GMS domains never leak to DIRECT.
const _googleProxyRules = [
  'DOMAIN-SUFFIX,google.cn,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,googleapis.cn,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,gstatic.cn,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,gvt1.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,gvt2.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,gvt3.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,ggpht.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,googleusercontent.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,googleapis.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,gstatic.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,google.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,android.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,googlevideo.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,xn--ngstr-lra8j.com,$shareLinkProxyGroupName',
  'DOMAIN-KEYWORD,google,$shareLinkProxyGroupName',
];

const _bootstrapRuleUpdateProxyRules = [
  'DOMAIN-SUFFIX,github.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,githubusercontent.com,$shareLinkProxyGroupName',
  'DOMAIN-SUFFIX,jsdelivr.net,$shareLinkProxyGroupName',
];

const _fullGeoDirectRules = [
  'GEOSITE,private,DIRECT',
  'GEOIP,LAN,DIRECT,no-resolve',
];

const _fullCnDirectRules = ['GEOSITE,cn,DIRECT', 'GEOIP,CN,DIRECT,no-resolve'];

List<String> buildShareLinkRules({required bool fullRulesReady}) {
  if (!fullRulesReady) {
    return [
      ..._leakBlockingRules,
      ..._lanDirectRules,
      ..._bootstrapRuleUpdateProxyRules,
      ..._googleProxyRules,
      'MATCH,$shareLinkProxyGroupName',
    ];
  }
  return [
    ..._leakBlockingRules,
    ..._fullGeoDirectRules,
    ..._lanDirectRules,
    ..._googleProxyRules,
    ..._fullCnDirectRules,
    'MATCH,$shareLinkProxyGroupName',
  ];
}

Map<String, Object?> buildShareLinkDnsConfig({required bool fullRulesReady}) {
  return {
    'enable': true,
    'ipv6': false,
    'enhanced-mode': 'fake-ip',
    'fake-ip-range': '198.18.0.1/16',
    'fake-ip-filter': const [
      '*.lan',
      '*.local',
      'localhost.ptlogin2.qq.com',
      '+.stun.*.*',
      '+.stun.*.*.*',
      '+.stun.*.*.*.*',
      '+.stun.*.*.*.*.*',
      'lens.l.google.com',
      '*.msftncsi.com',
      '*.msftconnecttest.com',
      'WORKGROUP',
    ],
    // Pure IP AliDNS in default-nameserver bootstraps DoH endpoints without circular DNS.
    'default-nameserver': const ['223.5.5.5', '223.6.6.6'],
    'proxy-server-nameserver': const [
      'https://223.5.5.5/dns-query',
      'https://dns.alidns.com/dns-query',
    ],
    'nameserver': const [
      'https://dns.alidns.com/dns-query',
      'https://223.5.5.5/dns-query',
    ],
    'fallback': const [
      'https://1.1.1.1/dns-query',
      'https://8.8.8.8/dns-query',
    ],
    'fallback-filter': {
      'geoip': fullRulesReady,
      'geoip-code': 'CN',
      'ipcidr': const ['240.0.0.0/4', '0.0.0.0/32'],
    },
  };
}

List<Map<String, dynamic>> _buildProxyGroups(List<String> proxyNames) {
  return [
    {'name': shareLinkProxyGroupName, 'type': 'select', 'proxies': proxyNames},
  ];
}

Map<String, dynamic> buildShareLinkProfileConfig({
  required List<Map<String, dynamic>> proxies,
  required bool fullRulesReady,
}) {
  final proxyNames = [
    for (final proxy in proxies)
      if (proxy['name'] case final String name when name.isNotEmpty) name,
  ];
  return {
    'proxies': proxies,
    'proxy-groups': _buildProxyGroups(proxyNames),
    'dns': buildShareLinkDnsConfig(fullRulesReady: fullRulesReady),
    'rules': buildShareLinkRules(fullRulesReady: fullRulesReady),
  };
}

Map<String, dynamic> mergeShareLinkProxies(
  Map<String, dynamic> existingConfig,
  List<Map<String, dynamic>> newProxies, {
  required bool fullRulesReady,
}) {
  final existingProxies = <Map<String, dynamic>>[
    if (existingConfig['proxies'] case final List rawProxies)
      for (final item in rawProxies)
        if (item is Map) Map<String, dynamic>.from(item),
  ];
  final taken = <String>{
    ...reservedCustomProxyNames,
    for (final proxy in existingProxies)
      if (proxy['name'] case final String name when name.isNotEmpty) name,
  };
  final mergedProxies = <Map<String, dynamic>>[...existingProxies];
  final addedNames = <String>[];
  for (final definition in newProxies) {
    final name = freeProxyName(linkProxyName(definition), taken);
    mergedProxies.add({...definition, 'name': name});
    addedNames.add(name);
  }
  final allNames = [
    for (final proxy in mergedProxies)
      if (proxy['name'] case final String name when name.isNotEmpty) name,
  ];

  final existingGroups = <Map<String, dynamic>>[
    if (existingConfig['proxy-groups'] case final List rawGroups)
      for (final item in rawGroups)
        if (item is Map) Map<String, dynamic>.from(item),
  ];
  final proxyGroupIndex = existingGroups.indexWhere(
    (group) => group['name'] == shareLinkProxyGroupName,
  );
  if (proxyGroupIndex == -1) {
    existingGroups.insert(0, {
      'name': shareLinkProxyGroupName,
      'type': 'select',
      'proxies': allNames,
    });
  } else {
    final group = existingGroups[proxyGroupIndex];
    final currentMembers = <String>[
      if (group['proxies'] case final List rawMembers)
        for (final member in rawMembers) member.toString(),
    ];
    for (final name in addedNames) {
      if (!currentMembers.contains(name)) {
        currentMembers.add(name);
      }
    }
    existingGroups[proxyGroupIndex] = {...group, 'proxies': currentMembers};
  }

  return {
    ...existingConfig,
    'proxies': mergedProxies,
    'proxy-groups': existingGroups,
    if (existingConfig['dns'] is! Map)
      'dns': buildShareLinkDnsConfig(fullRulesReady: fullRulesReady),
    if (existingConfig['rules'] is! List)
      'rules': buildShareLinkRules(fullRulesReady: fullRulesReady),
  };
}

Map<String, dynamic> upgradeShareLinkConfigToFullRules(
  Map<String, dynamic> existingConfig,
) {
  return {
    ...existingConfig,
    'dns': buildShareLinkDnsConfig(fullRulesReady: true),
    'rules': buildShareLinkRules(fullRulesReady: true),
  };
}

List<String> parseClipboardLinks(String raw) {
  final seen = <String>{};
  final result = <String>[];
  for (final token in raw.split(RegExp(r'\s+'))) {
    final link = token.trim();
    if (link.isEmpty || seen.contains(link)) {
      continue;
    }
    if (link.isShareLink || link.isUrl) {
      seen.add(link);
      result.add(link);
    }
  }
  return result;
}

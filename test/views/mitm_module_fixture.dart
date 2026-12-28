part of 'mitm_modules_view_test.dart';

const _module =
    r'''
#!name=Sample
#!desc=Rewrites samples
#!arguments=Toggle:true
[MITM]
hostname = %APPEND% *.example.com
[URL Rewrite]
^https://example\.com/a _ reject
bad line
[General]
skip-proxy = example.com
hijack-dns = 8.8.8.8:53
[Script]
'''
    '$_adsScript\n$_dailyScript\n';

const _adsScript =
    r'Sample = type=http-response,pattern=^https://example\.com/b,script-path=https://example.com/sample.js';
const _dailyScript =
    'cron "0 8 * * *" script-path=https://example.com/daily.js, tag=Daily';

JsonMap _read({Map<String, List<JsonMap>> views = const {}}) => moduleRead(
  meta: const {'name': 'Sample', 'desc': 'Rewrites samples'},
  arguments: const [
    {
      'name': 'Toggle',
      'kind': {'type': 'switch'},
      'number': false,
      'default': 'true',
      'line': 3,
    },
  ],
  resources: [
    scriptResource('https://example.com/sample.js', 13),
    scriptResource('https://example.com/daily.js', 14),
  ],
  declaredScripts: const [13, 14],
  asksConsent: true,
  issues: {
    'url-rewrite': [lineIssue(8, 'unknown type')],
  },
  views: {
    'hostname': [
      lineEntry(
        5,
        const MitmLineView.hosts(
          entries: [MitmHostEntry(host: '*.example.com')],
        ),
      ),
    ],
    'url-rewrite': [
      lineEntry(
        7,
        const MitmLineView.urlRewrite(
          pattern: r'^https://example\.com/a',
          action: 'reject',
        ),
      ),
    ],
    ...views,
  },
  network: const {
    'bypassDomain': {
      'replace': true,
      'before': ['example.com'],
      'after': <String>[],
    },
    'lines': [10],
  },
  ignored: const [
    {'line': 11, 'text': 'hijack-dns = 8.8.8.8:53', 'reason': 'setting'},
  ],
);

import 'dart:io';
import 'package:flutter/material.dart';

void main() {
  runApp(const DefaultBrowserApp());
}

class BrowserInfo {
  final String name;
  final String bundleId;
  final String appPath;
  final bool isDefault;

  BrowserInfo({
    required this.name,
    required this.bundleId,
    required this.appPath,
    this.isDefault = false,
  });
}

class DefaultBrowserApp extends StatelessWidget {
  const DefaultBrowserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DefaultBrowser',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF9C27B0)),
        useMaterial3: true,
      ),
      home: const BrowserHomePage(),
    );
  }
}

class BrowserHomePage extends StatefulWidget {
  const BrowserHomePage({super.key});

  @override
  State<BrowserHomePage> createState() => _BrowserHomePageState();
}

class _BrowserHomePageState extends State<BrowserHomePage> {
  List<BrowserInfo> _browsers = [];
  String _currentDefault = '';
  bool _isLoading = true;
  String _statusText = '';

  @override
  void initState() {
    super.initState();
    _loadBrowsers();
  }

  Future<void> _loadBrowsers() async {
    setState(() {
      _isLoading = true;
      _statusText = '扫描已安装的浏览器...';
    });

    try {
      // Get current default browser
      final defaultResult = await Process.run('defaults', [
        'read',
        'com.apple.LaunchServices/com.apple.launchservices.secure',
        'LSHandlers',
      ]);

      String defaultBundleId = '';
      if (defaultResult.exitCode == 0) {
        final output = defaultResult.stdout.toString();
        final lines = output.split('\n');
        for (int i = 0; i < lines.length; i++) {
          if (lines[i].contains('LSHandlerURLScheme') &&
              lines[i].contains('http')) {
            for (int j = i - 5; j <= i + 5 && j < lines.length; j++) {
              if (j >= 0 && lines[j].contains('LSHandlerRoleAll')) {
                final match = RegExp(r'"([^"]+)"').firstMatch(lines[j]);
                if (match != null) {
                  defaultBundleId = match.group(1) ?? '';
                }
                break;
              }
            }
            break;
          }
        }
      }

      setState(() => _currentDefault = defaultBundleId);

      // Scan /Applications for browser apps
      final List<BrowserInfo> browsers = [];
      final appDir = Directory('/Applications');

      if (await appDir.exists()) {
        await for (final entity in appDir.list()) {
          if (entity is Directory && entity.path.endsWith('.app')) {
            final appName = entity.path.split('/').last.replaceAll('.app', '');
            final infoPlistPath = '${entity.path}/Contents/Info.plist';

            if (File(infoPlistPath).existsSync()) {
              try {
                final plistResult = await Process.run(
                    'defaults', ['read', infoPlistPath, 'CFBundleIdentifier']);
                if (plistResult.exitCode == 0) {
                  final bundleId = plistResult.stdout.toString().trim();
                  final isBrowser = _isKnownBrowser(bundleId, appName);

                  if (isBrowser) {
                    browsers.add(BrowserInfo(
                      name: appName,
                      bundleId: bundleId,
                      appPath: entity.path,
                      isDefault: bundleId == defaultBundleId,
                    ));
                  }
                }
              } catch (e) {
                // Skip apps that can't be read
              }
            }
          }
        }
      }

      browsers.sort((a, b) {
        if (a.isDefault) return -1;
        if (b.isDefault) return 1;
        return a.name.compareTo(b.name);
      });

      setState(() {
        _browsers = browsers;
        _isLoading = false;
        _statusText =
            browsers.isEmpty ? '未找到浏览器' : '找到 ${browsers.length} 个浏览器';
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusText = '扫描失败: $e';
      });
    }
  }

  bool _isKnownBrowser(String bundleId, String name) {
    final knownBrowsers = [
      'com.apple.Safari',
      'com.google.Chrome',
      'com.google.Chrome.canary',
      'org.mozilla.firefox',
      'com.microsoft.edgemac',
      'com.brave.Browser',
      'com.operasoftware.Opera',
      'com.vivaldi.Vivaldi',
      'com.naver.Whale',
      'com.torch.browser',
      'ru.yandex.desktop.yandex-browser',
    ];

    if (knownBrowsers.contains(bundleId)) return true;

    final lowerName = name.toLowerCase();
    final browserKeywords = [
      'chrome',
      'firefox',
      'safari',
      'edge',
      'brave',
      'opera',
      'vivaldi',
      'browser',
      'whale',
      'tor',
      'yandex'
    ];

    return browserKeywords.any((k) => lowerName.contains(k));
  }

  Future<void> _setDefaultBrowser(BrowserInfo browser) async {
    setState(() => _statusText = '正在设置 ${browser.name}...');

    try {
      await Process.run('defaults', [
        'write',
        'com.apple.LaunchServices/com.apple.launchservices.secure',
        'LSHandlers',
        '-array-add',
        '{LSHandlerURLScheme = http; LSHandlerRoleAll = "${browser.bundleId}";}',
      ]);

      await Process.run('defaults', [
        'write',
        'com.apple.LaunchServices/com.apple.launchservices.secure',
        'LSHandlers',
        '-array-add',
        '{LSHandlerURLScheme = https; LSHandlerRoleAll = "${browser.bundleId}";}',
      ]);

      await Process.run(
          '/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister',
          [
            '-kill',
            '-r',
            '-domain',
            'local',
            '-domain',
            'system',
            '-domain',
            'user'
          ]);

      await _loadBrowsers();

      _showMessage('已将 ${browser.name} 设为默认浏览器');
    } catch (e) {
      _showMessage('设置失败: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DefaultBrowser - 默认浏览器管理'),
        backgroundColor: const Color(0xFF9C27B0),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadBrowsers,
            tooltip: '刷新',
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Color(0xFF9C27B0)),
                  const SizedBox(height: 16),
                  Text(_statusText),
                ],
              ),
            )
          : _browsers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.browser_not_supported,
                          size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      Text(_statusText),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadBrowsers,
                        child: const Text('重新扫描'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      color: const Color(0xFF9C27B0).withOpacity(0.1),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              size: 18, color: Color(0xFF9C27B0)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _statusText,
                              style:
                                  const TextStyle(color: Color(0xFF9C27B0)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _browsers.length,
                        itemBuilder: (context, index) {
                          final browser = _browsers[index];
                          return Card(
                            elevation: browser.isDefault ? 4 : 1,
                            margin: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 8),
                            child: ListTile(
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: browser.isDefault
                                      ? const Color(0xFF9C27B0)
                                          .withOpacity(0.1)
                                      : Colors.grey.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.language,
                                  color: browser.isDefault
                                      ? const Color(0xFF9C27B0)
                                      : Colors.grey,
                                  size: 28,
                                ),
                              ),
                              title: Text(
                                browser.name,
                                style: TextStyle(
                                  fontWeight: browser.isDefault
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              subtitle: Text(
                                browser.bundleId,
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: browser.isDefault
                                  ? const Chip(
                                      label: Text('默认',
                                          style:
                                              TextStyle(color: Colors.white)),
                                      backgroundColor: Color(0xFF9C27B0),
                                    )
                                  : ElevatedButton(
                                      onPressed: () =>
                                          _setDefaultBrowser(browser),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF9C27B0),
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('设为默认'),
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

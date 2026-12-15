import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pub_semver/pub_semver.dart';

const appVersion = '0.2.2';
final repositoryUri = Uri.https('github.com', '/liquor8486/pindou');
final latestReleaseUri = repositoryUri.replace(
  path: '${repositoryUri.path}/releases/latest',
);

Future<Version> fetchLatestVersion(http.Client client) async {
  final response = await client
      .get(
        Uri.https('api.github.com', '/repos/liquor8486/pindou/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      )
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw StateError('GitHub 返回 HTTP ${response.statusCode}');
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final tag = data['tag_name'] as String;
  return Version.parse(tag.startsWith('v') ? tag.substring(1) : tag);
}

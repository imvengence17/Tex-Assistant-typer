import 'package:url_launcher/url_launcher.dart';

import '../routing/command_models.dart';

/// Executes validated online browser/YouTube searches and allowlisted web launches.
class BrowserWorkflowService {
  Future<bool> searchBrowser(String query) {
    final uri = Uri.https('www.google.com', '/search', {'q': query});
    return _launchExternal(uri);
  }

  Future<bool> searchYouTube(String query) {
    final uri = Uri.https('www.youtube.com', '/results', {'search_query': query});
    return _launchExternal(uri);
  }

  Future<bool> openAllowedTarget(AllowedAppTarget target) async {
    final url = target.webUrl;
    if (url == null) return false;
    return _launchExternal(Uri.parse(url));
  }

  Future<bool> _launchExternal(Uri uri) async {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

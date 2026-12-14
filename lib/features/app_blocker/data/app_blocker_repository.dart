import '../../../core/services/native_bridge.dart';
import '../../settings/data/preferences_repository.dart';
import '../domain/app_block_rule.dart';

class AppBlockerRepository {
  AppBlockerRepository(this._prefs, this._bridge);

  final PreferencesRepository _prefs;
  final NativeBridge _bridge;

  Future<List<AppBlockRule>> loadRules() async {
    final raw = await _prefs.read(PrefKeys.appBlockRules);
    final rules = AppBlockRule.decodeList(raw);
    await _bridge.syncAppBlockRules(AppBlockRule.encodeList(rules));
    return rules;
  }

  Future<void> saveRules(List<AppBlockRule> rules) async {
    final json = AppBlockRule.encodeList(rules);
    await _prefs.write(PrefKeys.appBlockRules, json);
    await _bridge.syncAppBlockRules(json);
  }

  Future<List<InstalledAppInfo>> getInstalledApps() => _bridge.getInstalledApps();

  Future<bool> isServiceEnabled() => _bridge.isAppBlockerServiceEnabled();

  Future<void> openAccessibilitySettings() => _bridge.openAccessibilitySettings();
}

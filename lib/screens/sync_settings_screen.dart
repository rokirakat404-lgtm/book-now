import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../models/models.dart';
import '../state/app_state.dart';

/// Settings screen for Local-First storage, optional REST Cloud Sync, and portable JSON backups.
class SyncSettingsScreen extends StatefulWidget {
  const SyncSettingsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends State<SyncSettingsScreen> {
  late CloudBackendType _backend;
  late TextEditingController _endpointController;
  late TextEditingController _tokenController;
  late bool _autoSync;
  bool _obscureToken = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final cfg = widget.appState.syncConfig;
    _backend = cfg.backend;
    _endpointController = TextEditingController(text: cfg.endpointUrl);
    _tokenController = TextEditingController(text: cfg.authToken);
    _autoSync = cfg.autoSyncOnSave;
    widget.appState.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onChanged);
    _endpointController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  CloudSyncConfig _buildCurrentConfig() {
    return widget.appState.syncConfig.copyWith(
      backend: _backend,
      endpointUrl: _endpointController.text.trim(),
      authToken: _tokenController.text.trim(),
      autoSyncOnSave: _autoSync,
    );
  }

  Future<void> _saveSettings() async {
    await widget.appState.saveSyncConfig(_buildCurrentConfig());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إعدادات التخزين والمزامنة')),
    );
  }

  Future<void> _testConnection() async {
    await widget.appState.saveSyncConfig(_buildCurrentConfig());
    setState(() => _testing = true);
    final result = await widget.appState.testCloudConnection();
    if (!mounted) return;
    setState(() => _testing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message)),
    );
  }

  Future<void> _syncNow() async {
    await widget.appState.saveSyncConfig(_buildCurrentConfig());
    final result = await widget.appState.syncWithCloud();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.message)),
    );
  }

  Future<void> _importBackup() async {
    try {
      final msg = await widget.appState.importBackupFromDevice();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر استيراد النسخة الاحتياطية: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cfg = widget.appState.syncConfig;
    final lastSync = cfg.lastSyncedAt != null
        ? DateFormat('yyyy/MM/dd  HH:mm').format(cfg.lastSyncedAt!.toLocal())
        : 'لم تتم المزامنة بعد';

    return Scaffold(
      appBar: AppBar(title: const Text('الحفظ والمزامنة السحابية')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Architecture status card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.shield_outlined,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'حفظ محلي أولاً (Local-First)',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'تُحفظ جميع كتبك وتظليلاتك وملاحظاتك داخل جهازك تلقائياً '
                          'وتعمل بدون إنترنت. المزامنة السحابية اختيارية بالكامل.',
                          style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Storage backend selection
          Text(
            'وضع المزامنة',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            child: RadioGroup<CloudBackendType>(
              groupValue: _backend,
              onChanged: (v) {
                if (v != null) setState(() => _backend = v);
              },
              child: const Column(
                children: [
                  RadioListTile<CloudBackendType>(
                    value: CloudBackendType.localOnly,
                    title: Text('حفظ محلي فقط (الافتراضي)'),
                    subtitle: Text('خصوصية كاملة — لا يتم إرسال أي بيانات عبر الشبكة'),
                  ),
                  Divider(height: 1),
                  RadioListTile<CloudBackendType>(
                    value: CloudBackendType.restApi,
                    title: Text('مزامنة سحابية (اختياري)'),
                    subtitle: Text('اربط خادم REST / Supabase / Cloudflare Workers لمزامنة الملاحظات'),
                  ),
                ],
              ),
            ),
          ),

          if (_backend == CloudBackendType.restApi) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'إعدادات الخادم السحابي',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _endpointController,
                      keyboardType: TextInputType.url,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رابط نقطة المزامنة (Endpoint URL)',
                        hintText: 'https://your-server.example/api/mudawwin/sync',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tokenController,
                      obscureText: _obscureToken,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'رمز المصادقة (Bearer Token — اختياري)',
                        prefixIcon: const Icon(Icons.key_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _obscureToken = !_obscureToken),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _autoSync,
                      onChanged: (v) => setState(() => _autoSync = v),
                      title: const Text('مزامنة تلقائية عند الحفظ'),
                      subtitle: const Text('تُرسل التعديلات في الخلفية بعد حفظها محلياً'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _testing ? null : _testConnection,
                            icon: _testing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.wifi_tethering_rounded, size: 18),
                            label: const Text('اختبار الاتصال'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: widget.appState.isSyncing ? null : _syncNow,
                            icon: widget.appState.isSyncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded, size: 18),
                            label: const Text('مزامنة الآن'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'آخر مزامنة: $lastSync  •  تعديلات بانتظار الرفع: ${widget.appState.pendingLocalChanges}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _saveSettings,
            icon: const Icon(Icons.save_outlined),
            label: const Text('حفظ الإعدادات'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),

          if (widget.appState.lastSyncMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (widget.appState.lastSyncSuccess ?? true)
                    ? Colors.green.withValues(alpha: 0.12)
                    : theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(widget.appState.lastSyncMessage!),
            ),
          ],

          const SizedBox(height: 24),
          Text(
            'نسخ احتياطي يدوي (Google Drive / iCloud)',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('تصدير نسخة احتياطية كاملة (JSON)'),
                  subtitle: const Text('شارك الملف لحفظه في Google Drive أو iCloud أو أي سحابة'),
                  onTap: () => widget.appState.exportFullBackup(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('استيراد ودمج نسخة احتياطية'),
                  subtitle: const Text('يتم دمج التظليلات والملاحظات تلقائياً دون فقدان الأحدث'),
                  onTap: _importBackup,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

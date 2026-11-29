import 'package:flutter/material.dart';
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';

import '../ai_reply_service.dart';
import '../gateway_service.dart';
import '../settings_service.dart';
export '../ai_reply_service.dart' show AiProvider, AiProviderLabel;

class SettingsScreen extends StatefulWidget {
  final SettingsService settings;
  final GatewayService gateway;
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.gateway,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _portCtrl;
  late final TextEditingController _webhookCtrl;
  late final TextEditingController _geminiKeyCtrl;
  late final TextEditingController _systemPromptCtrl;
  late String _aiModel;
  late AiProvider _aiProvider;
  late bool _autoStart;
  late bool _aiAutoReply;
  bool _saving = false;
  bool _obscureKey = true;
  bool _obscureGeminiKey = true;
  bool _testingAi = false;
  bool _listingModels = false;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _apiKeyCtrl = TextEditingController(text: s.apiKey);
    _portCtrl = TextEditingController(text: s.port.toString());
    _webhookCtrl = TextEditingController(text: s.webhookUrl);
    _geminiKeyCtrl = TextEditingController(text: s.geminiApiKey);
    _systemPromptCtrl = TextEditingController(text: s.aiSystemPrompt);
    _autoStart = s.autoStartOnBoot;
    _aiAutoReply = s.aiAutoReplyEnabled;
    _aiModel = s.aiModel;
    _aiProvider = s.aiProvider;
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _portCtrl.dispose();
    _webhookCtrl.dispose();
    _geminiKeyCtrl.dispose();
    _systemPromptCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final port = int.tryParse(_portCtrl.text.trim());
    if (port == null || port < 1024 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Port must be between 1024 and 65535.'),
      ));
      return;
    }

    setState(() => _saving = true);

    final portChanged = port != widget.settings.port;

    await widget.settings.update(
      apiKey: _apiKeyCtrl.text.trim(),
      port: port,
      webhookUrl: _webhookCtrl.text.trim(),
      autoStartOnBoot: _autoStart,
      geminiApiKey: _geminiKeyCtrl.text.trim(),
      aiAutoReplyEnabled: _aiAutoReply,
      aiSystemPrompt: _systemPromptCtrl.text.trim(),
      aiModel: _aiModel,
      aiProvider: _aiProvider,
    );

    if (portChanged && widget.gateway.serverRunning) {
      await widget.gateway.restartServer();
    }

    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved.')),
      );
    }
  }

  Future<void> _listModels() async {
    final key = _geminiKeyCtrl.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a Gemini API Key first.')),
      );
      return;
    }
    setState(() => _listingModels = true);
    try {
      final models = await AiReplyService.listGeminiModels(key);
      if (!mounted) return;
      // show bottom sheet with model list
      showModalBottomSheet(
        context: context,
        builder: (_) => _ModelListSheet(
          models: models,
          selected: _aiModel,
          onSelect: (m) {
            setState(() => _aiModel = m);
            Navigator.pop(context);
          },
        ),
      );
    } on AiReplyException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✗ $e'), duration: const Duration(seconds: 8)),
      );
    } finally {
      if (mounted) setState(() => _listingModels = false);
    }
  }

  Future<void> _testAiReply() async {
    final key = _geminiKeyCtrl.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a Gemini API Key first.')),
      );
      return;
    }
    setState(() => _testingAi = true);
    final ai = AiReplyService(
      provider: _aiProvider,
      apiKey: key,
      model: _aiModel,
      systemPrompt: _systemPromptCtrl.text.trim(),
    );
    String snackText;
    try {
      final reply = await ai.reply(
        fromNumber: '+959000000',
        message: 'Hello, this is a test message.',
      );
      snackText = reply != null && reply.isNotEmpty
          ? '✓ AI replied: $reply'
          : '⚠ Empty response — try again.';
    } on AiReplyException catch (e) {
      snackText = '✗ $e';
    } catch (e) {
      snackText = '✗ $e';
    }
    if (!mounted) return;
    setState(() => _testingAi = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(snackText),
      duration: const Duration(seconds: 8),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionLabel('HTTP Server'),
          Card(
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextFormField(
                    controller: _portCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Port',
                      hintText: '${ApiPaths.defaultPort}',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextFormField(
                    controller: _apiKeyCtrl,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      hintText: 'Leave blank to allow all requests',
                      border: InputBorder.none,
                      suffixIcon: IconButton(
                        icon: Icon(_obscureKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionLabel('Inbound Webhook'),
          Card(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextFormField(
                controller: _webhookCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Webhook URL',
                  hintText: 'https://your-server.com/webhook',
                  border: InputBorder.none,
                  helperText:
                      'POST to this URL when an SMS is received. Leave blank to disable.',
                  helperMaxLines: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SectionLabel('Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Expanded(child: Text('Theme')),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('Auto'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {widget.settings.themeMode},
                    onSelectionChanged: (s) =>
                        widget.settings.update(themeMode: s.first),
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SectionLabel('AI Auto-Reply'),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Expanded(child: Text('Provider')),
                      SegmentedButton<AiProvider>(
                        segments: AiProvider.values
                            .map((p) => ButtonSegment(
                                  value: p,
                                  label: Text(p.label),
                                ))
                            .toList(),
                        selected: {_aiProvider},
                        onSelectionChanged: (s) {
                          setState(() {
                            _aiProvider = s.first;
                            _aiModel = s.first == AiProvider.groq
                                ? AiReplyService.groqDefaultModel
                                : AiReplyService.geminiDefaultModel;
                          });
                        },
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                            visualDensity: VisualDensity.compact),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                  child: Text(
                    _aiProvider == AiProvider.groq
                        ? 'Get free API key at console.groq.com'
                        : 'Get API key at aistudio.google.com',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextFormField(
                    controller: _geminiKeyCtrl,
                    obscureText: _obscureGeminiKey,
                    decoration: InputDecoration(
                      labelText: _aiProvider == AiProvider.groq
                          ? 'Groq API Key'
                          : 'Gemini API Key',
                      hintText: _aiProvider == AiProvider.groq
                          ? 'gsk_...'
                          : 'AIza...',
                      border: InputBorder.none,
                      suffixIcon: IconButton(
                        icon: Icon(_obscureGeminiKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(
                            () => _obscureGeminiKey = !_obscureGeminiKey),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Model',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      DropdownButton<String>(
                        value: _aiModel,
                        underline: const SizedBox(),
                        items: (_aiProvider == AiProvider.groq
                                ? AiReplyService.groqModels
                                : [
                                    'gemini-1.5-flash',
                                    'gemini-1.5-flash-8b',
                                    'gemini-1.5-pro',
                                    'gemini-2.0-flash',
                                    'gemini-pro',
                                  ])
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(m,
                                      style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _aiModel = v);
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextFormField(
                    controller: _systemPromptCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'System Prompt (optional)',
                      hintText:
                          'You are a helpful SMS assistant. Reply concisely...',
                      border: InputBorder.none,
                      helperText:
                          'Customize AI personality. Leave blank for default.',
                      helperMaxLines: 2,
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 16),
                SwitchListTile(
                  title: const Text('Auto-reply to incoming SMS'),
                  subtitle: const Text(
                      'AI reads each received message and replies automatically.'),
                  value: _aiAutoReply,
                  onChanged: (v) => setState(() => _aiAutoReply = v),
                ),
                const Divider(height: 1, indent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      if (_aiProvider == AiProvider.gemini)
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: _listingModels
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.list_outlined),
                            label: const Text('List Models'),
                            onPressed: _listingModels ? null : _listModels,
                          ),
                        ),
                      if (_aiProvider == AiProvider.gemini)
                        const SizedBox(width: 8),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: _testingAi
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.smart_toy_outlined),
                          label: const Text('Test Reply'),
                          onPressed: _testingAi ? null : _testAiReply,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SectionLabel('Startup'),
          Card(
            child: SwitchListTile(
              title: const Text('Start on Boot'),
              subtitle: const Text(
                  'Automatically restart the gateway after device reboot.'),
              value: _autoStart,
              onChanged: (v) => setState(() => _autoStart = v),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: _saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}

class _ModelListSheet extends StatelessWidget {
  final List<String> models;
  final String selected;
  final ValueChanged<String> onSelect;
  const _ModelListSheet({
    required this.models,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .onSurfaceVariant
                .withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Text('Available Models',
                  style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              Text('${models.length} models',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: models.length,
            itemBuilder: (context, i) {
              final m = models[i];
              return ListTile(
                title: Text(m, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
                trailing: m == selected
                    ? Icon(Icons.check,
                        color: Theme.of(context).colorScheme.primary)
                    : null,
                onTap: () => onSelect(m),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

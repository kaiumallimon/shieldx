import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shieldx/core/widgets/app_loading.dart';
import 'package:shieldx/core/widgets/app_top_bar.dart';
import 'package:shieldx/features/vault/domain/entities/vault_entry.dart';
import 'package:shieldx/features/vault/domain/repositories/vault_repository.dart';
import 'package:shieldx/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:shieldx/features/vault/presentation/widgets/add_entry_sheet.dart';

/// Local password-health report: weak and reused passwords, computed
/// on-device from the unlocked vault. Nothing leaves the phone.
class PasswordHealthPage extends StatefulWidget {
  const PasswordHealthPage({super.key});

  @override
  State<PasswordHealthPage> createState() => _PasswordHealthPageState();
}

class _Issue {
  const _Issue(this.entry, this.reason, this.severity);
  final VaultEntryDetails entry;
  final String reason;

  /// 0 = weak, 1 = reused.
  final int severity;
}

class _PasswordHealthPageState extends State<PasswordHealthPage> {
  List<_Issue>? _issues;
  int _total = 0;
  int _healthy = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTopBar.fadeVisible.value = true;
    });
    _analyze();
  }

  Future<void> _analyze() async {
    final state = context.read<VaultBloc>().state;
    final summaries = state is VaultUnlocked
        ? state.entries.where((e) => e.hasPassword).toList()
        : const <VaultEntrySummary>[];
    final repository = context.read<VaultRepository>();
    final details = <VaultEntryDetails>[];
    for (final summary in summaries) {
      details.add(await repository.getEntry(summary.id));
    }
    final byPassword = <String, List<VaultEntryDetails>>{};
    for (final entry in details) {
      if (entry.password.isNotEmpty) {
        byPassword.putIfAbsent(entry.password, () => []).add(entry);
      }
    }
    final issues = <_Issue>[];
    var healthy = 0;
    for (final entry in details) {
      final weak = _weakReason(entry.password);
      final reused = (byPassword[entry.password]?.length ?? 0) > 1;
      if (weak != null) issues.add(_Issue(entry, weak, 0));
      if (reused) {
        issues.add(
          _Issue(
            entry,
            'Same password as ${byPassword[entry.password]!.length - 1} '
            'other ${byPassword[entry.password]!.length - 1 == 1 ? 'entry' : 'entries'}',
            1,
          ),
        );
      }
      if (weak == null && !reused) healthy++;
    }
    issues.sort((a, b) => a.severity.compareTo(b.severity));
    if (!mounted) return;
    setState(() {
      _issues = issues;
      _total = details.length;
      _healthy = healthy;
    });
  }

  String? _weakReason(String password) {
    if (password.isEmpty) return 'No password saved';
    const common = {
      'password',
      'password123',
      '123456',
      '12345678',
      '123456789',
      'qwerty',
      'letmein',
      'admin',
      'iloveyou',
      'monkey',
      'dragon',
      'football',
      'sunshine',
      'master',
      'shadow',
      'superman',
    };
    if (common.contains(password.toLowerCase())) {
      return 'Very common password';
    }
    if (password.length < 8) return 'Only ${password.length} characters';
    final classes = [
      RegExp(r'[a-z]').hasMatch(password),
      RegExp(r'[A-Z]').hasMatch(password),
      RegExp(r'[0-9]').hasMatch(password),
      RegExp(r'[^A-Za-z0-9]').hasMatch(password),
    ].where((c) => c).length;
    if (password.length < 12 && classes < 3) {
      return 'Short and simple — use 12+ characters with mixed types';
    }
    if (classes == 1) return 'Only one character type';
    if (RegExp(r'(.)\1{3,}').hasMatch(password)) {
      return 'Repeated characters';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final issues = _issues;
    final score = _total == 0 ? 100 : (_healthy * 100 ~/ _total);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(title: 'Password health', onBack: () => context.pop()),
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (!AppTopBar.fadeVisible.value) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              AppTopBar.fadeVisible.value = true;
            });
          }
          return false;
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: issues == null
                ? const Center(child: AppLoading())
                : ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      MediaQuery.paddingOf(context).top + 66,
                      16,
                      40,
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 76,
                              height: 76,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CircularProgressIndicator(
                                    value: score / 100,
                                    strokeWidth: 7,
                                    backgroundColor: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.08),
                                    color: score >= 80
                                        ? const Color(0xFF30D158)
                                        : score >= 50
                                        ? const Color(0xFFFF9F0A)
                                        : const Color(0xFFFF453A),
                                  ),
                                  Center(
                                    child: Text(
                                      '$score',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _total == 0
                                        ? 'No passwords yet'
                                        : issues.isEmpty
                                        ? 'All passwords look healthy'
                                        : '${issues.length} ${issues.length == 1 ? 'issue' : 'issues'} to fix',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$_healthy of $_total passwords are '
                                    'strong and unique. Checked locally; '
                                    'nothing leaves this device.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.45,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (issues.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Container(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Material(
                              type: MaterialType.transparency,
                              child: Column(
                                children: [
                                  for (var i = 0; i < issues.length; i++) ...[
                                    if (i > 0)
                                      const Divider(height: 1, indent: 56),
                                    _issueRow(theme, issues[i]),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _issueRow(ThemeData theme, _Issue issue) {
    final reused = issue.severity == 1;
    final color = reused ? const Color(0xFFFF9F0A) : const Color(0xFFFF453A);
    return InkWell(
      onTap: () async {
        await showEditEntrySheet(context, issue.entry);
        if (mounted) _analyze();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(
              reused
                  ? FluentIcons.copy_24_regular
                  : FluentIcons.warning_24_regular,
              size: 20,
              color: color,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    issue.entry.username.isEmpty
                        ? issue.entry.title
                        : '${issue.entry.title} · ${issue.entry.username}',
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    issue.reason,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              FluentIcons.chevron_right_24_regular,
              size: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    );
  }
}

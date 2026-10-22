import 'package:flutter/material.dart';

import 'sync_service.dart';

class SyncBadge extends StatefulWidget {
  const SyncBadge({super.key, this.service});

  final SyncService? service;

  static const double size = 26;

  @override
  State<SyncBadge> createState() => _SyncBadgeState();
}

class _SyncBadgeState extends State<SyncBadge> with SingleTickerProviderStateMixin {
  late final SyncService _service = widget.service ?? SyncService.instance;
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChange);
    _onChange();
  }

  @override
  void dispose() {
    _service.removeListener(_onChange);
    _spin.dispose();
    super.dispose();
  }

  void _onChange() {
    if (_service.estado == SyncEstado.sincronizando) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
      _spin.value = 0;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (_service.estado) {
      SyncEstado.semConta => (Icons.cloud_off, const Color(0xFF7F95BA), 'Jogando sem conta: save só no aparelho'),
      SyncEstado.sincronizando => (Icons.sync, const Color(0xFF00E5F5), 'Sincronizando o save'),
      SyncEstado.sincronizado => (Icons.cloud_done, const Color(0xFF5BE37D), 'Save sincronizado'),
      SyncEstado.falhou => (Icons.sync_problem, const Color(0xFFF2A93B), 'Falha ao sincronizar o save'),
      SyncEstado.sessaoExpirada => (Icons.sync_lock, const Color(0xFFF2A93B), 'Sessão expirada: entre de novo'),
    };
    Widget glyph = Icon(icon, size: 16, color: color);
    if (_service.estado == SyncEstado.sincronizando) {
      glyph = RotationTransition(turns: ReverseAnimation(_spin), child: glyph);
    }
    return IgnorePointer(
      child: Semantics(
        key: const Key('sync-badge'),
        label: label,
        liveRegion: true,
        child: Container(
          width: SyncBadge.size,
          height: SyncBadge.size,
          decoration: BoxDecoration(
            color: const Color(0xB3050B18),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.6)),
          ),
          alignment: Alignment.center,
          child: glyph,
        ),
      ),
    );
  }
}

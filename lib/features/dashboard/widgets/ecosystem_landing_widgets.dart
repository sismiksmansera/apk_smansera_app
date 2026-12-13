import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_clock.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/profile_photo_widgets.dart';

/// Item metrik ringkas yang menyatu di dalam Hero Cover.
class HeroMetricItem {
  const HeroMetricItem({
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// Hero Cover bergaya editorial landing page (tanpa mengulang logo/nama sekolah dari AppBar).
class EcosystemHeroBanner extends StatelessWidget {
  const EcosystemHeroBanner({
    super.key,
    required this.user,
    required this.greeting,
    required this.identityLine,
    required this.metrics,
    this.periodik,
    this.hari,
    this.tanggal,
    this.roleBadge,
    this.onAvatarTap,
  });

  final UserProfile user;
  final String greeting;
  final String identityLine;
  final List<HeroMetricItem> metrics;
  final Map<String, dynamic>? periodik;
  final String? hari;
  final String? tanggal;
  final String? roleBadge;
  final VoidCallback? onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final tp = periodik?['tahun_pelajaran']?.toString();
    final smt = periodik?['semester']?.toString();
    final dateLabel = [
      if (hari != null && hari!.isNotEmpty) hari,
      if (tanggal != null && tanggal!.isNotEmpty) tanggal,
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF091124),
                Color(0xFF0E2A4D),
                Color(0xFF0F4C81),
                Color(0xFF0D9488),
              ],
              stops: [0.0, 0.36, 0.72, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF091124).withValues(alpha: 0.28),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HeroMeshPainter(),
                  ),
                ),
                Positioned(
                  right: -45,
                  top: -45,
                  child: Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF2DD4BF).withValues(alpha: 0.28),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Identitas pengguna
                      Row(
                    children: [
                      UserProfileAvatar(
                        user: user,
                        size: 54,
                        onTap: onAvatarTap,
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '$greeting,',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (roleBadge != null) ...[
                                  const SizedBox(width: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2DD4BF)
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: const Color(0xFF5EEAD4)
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Text(
                                      roleBadge!,
                                      style: const TextStyle(
                                        color: Color(0xFF99F6E4),
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.nama,
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              identityLine,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (metrics.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    // Strip metrik terintegrasi langsung di dalam Hero
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < metrics.length; i++) ...[
                            if (i > 0)
                              Container(
                                width: 1,
                                height: 26,
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            Expanded(
                              child: InkWell(
                                onTap: metrics[i].onTap,
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: Column(
                                    children: [
                                      Text(
                                        metrics[i].value,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 1.5),
                                      Text(
                                        metrics[i].label,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.76),
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
        ),
        if (tp != null || dateLabel.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cardBorder),
              boxShadow: AppTheme.softShadow(),
            ),
            child: Row(
              children: [
                if (tp != null)
                  _LightContextChip(
                    icon: Icons.auto_awesome_rounded,
                    text: 'TP $tp • ${smt ?? ''}',
                    color: AppTheme.primary,
                  ),
                const Spacer(),
                if (dateLabel.isNotEmpty)
                  _LightContextChip(
                    icon: AppClock.isTesting
                        ? Icons.science_rounded
                        : Icons.calendar_today_rounded,
                    text: AppClock.isTesting ? 'TEST • $dateLabel' : dateLabel,
                    color: AppClock.isTesting
                        ? AppTheme.accentAmber
                        : AppTheme.secondary,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HeroMeshPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.065)
      ..style = PaintingStyle.fill;
    const step = 18.0;
    for (double x = size.width * 0.42; x < size.width; x += step) {
      for (double y = 10; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.15, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LightContextChip extends StatelessWidget {
  const _LightContextChip({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Model pilar layanan untuk Bento Showcase Ekosistem Digital.
class EcosystemPillarItem {
  const EcosystemPillarItem({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.icon,
    required this.gradient,
    required this.connected,
    required this.onTap,
  });

  final String code;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final IconData icon;
  final LinearGradient gradient;
  final bool connected;
  final VoidCallback onTap;
}

/// Bento Showcase Asimetris: 1 kartu utama penuh + 2 kartu sejajar (atau 1 jika 2 pilar).
/// Sekaligus menggantikan kartu SSO terpisah agar tidak ada pengulangan konten.
class EcosystemBentoShowcase extends StatelessWidget {
  const EcosystemBentoShowcase({
    super.key,
    required this.primary,
    required this.secondaries,
    this.onRefreshSso,
  });

  final EcosystemPillarItem primary;
  final List<EcosystemPillarItem> secondaries;
  final VoidCallback? onRefreshSso;

  @override
  Widget build(BuildContext context) {
    final allOk = primary.connected && secondaries.every((e) => e.connected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3.5,
              height: 18,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ekosistem Digital Terpadu',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text(
                    'Satu autentikasi untuk seluruh layanan sekolah',
                    style: TextStyle(fontSize: 11, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            if (!allOk && onRefreshSso != null)
              TextButton.icon(
                onPressed: onRefreshSso,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.sync_rounded, size: 14),
                label: const Text('Sinkron', style: TextStyle(fontSize: 11)),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: AppTheme.emerald.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_rounded,
                        size: 12, color: AppTheme.emerald),
                    SizedBox(width: 4),
                    Text(
                      'SSO Aktif',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.emerald,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _FeaturedPillarCard(item: primary),
        if (secondaries.isNotEmpty) ...[
          const SizedBox(height: 9),
          Row(
            children: [
              for (var i = 0; i < secondaries.length; i++) ...[
                if (i > 0) const SizedBox(width: 9),
                Expanded(child: _SecondaryPillarCard(item: secondaries[i])),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _FeaturedPillarCard extends StatelessWidget {
  const _FeaturedPillarCard({required this.item});

  final EcosystemPillarItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: item.gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: item.gradient.colors.first.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(item.icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          item.code,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(width: 7),
                        _StatusDot(connected: item.connected),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.ctaLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 13, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryPillarCard extends StatelessWidget {
  const _SecondaryPillarCard({required this.item});

  final EcosystemPillarItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: item.gradient,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: item.gradient.colors.first.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.icon, color: Colors.white, size: 17),
                  ),
                  const Spacer(),
                  _StatusDot(connected: item.connected),
                ],
              ),
              const SizedBox(height: 11),
              Text(
                item.code,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                item.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.84),
                        fontSize: 10.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.connected});

  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: connected
                  ? const Color(0xFF4ADE80)
                  : const Color(0xFFFBBF24),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            connected ? 'Aktif' : 'Offline',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Footer editorial minimalis (tanpa mengulang logo atau kartu SSO).
class EcosystemSignatureFooter extends StatelessWidget {
  const EcosystemSignatureFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Divider(color: AppTheme.cardBorder.withValues(alpha: 0.8), height: 1),
          const SizedBox(height: 12),
          Text(
            'TRANSFORMASI DIGITAL PENDIDIKAN',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: AppTheme.primary.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Satu Ekosistem • Satu Akun • Layanan Terintegrasi',
            style: TextStyle(
              fontSize: 10.5,
              color: AppTheme.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

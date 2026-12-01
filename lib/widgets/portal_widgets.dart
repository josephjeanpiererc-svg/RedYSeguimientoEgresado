import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class InstitutionHeader extends StatelessWidget {
  const InstitutionHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const InstitutionWordmark(),
    );
  }
}

class InstitutionWordmark extends StatelessWidget {
  const InstitutionWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4FA),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Image.asset(
            'assets/logoInstituto.jpeg',
            fit: BoxFit.contain,
            semanticLabel: 'Logo del IESTP Luciano Castillo Colonna',
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'LUCIANO\nCASTILLO COLONNA',
            style: TextStyle(
              color: Color(0xFF303943),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              height: 1.05,
              letterSpacing: 0.25,
            ),
          ),
        ),
        const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'TÁLARA',
              style: TextStyle(
                color: appBlue,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4),
            Text('PERÚ', style: TextStyle(color: appMuted, fontSize: 9)),
          ],
        ),
      ],
    );
  }
}

class InstitutionLogo extends StatelessWidget {
  const InstitutionLogo({super.key, this.iconSize = 88});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipOval(
          child: Image.asset(
            'assets/logoInstituto.jpeg',
            width: iconSize + 26,
            height: iconSize + 26,
            fit: BoxFit.cover,
            semanticLabel: 'Logo del IESTP Luciano Castillo Colonna',
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'LUCIANO\nCASTILLO COLONNA',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: appNavy,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            height: 1.1,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class ContactFooter extends StatelessWidget {
  const ContactFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Text(
          '¿Necesitas ayuda?',
          style: TextStyle(
            color: Color(0xFF405879),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Teléfono: 073-535070',
          style: TextStyle(color: appMuted, fontSize: 11),
        ),
        SizedBox(height: 4),
        Text(
          'Carretera Panamericana Norte km 1089',
          textAlign: TextAlign.center,
          style: TextStyle(color: appMuted, fontSize: 11),
        ),
        SizedBox(height: 22),
        Text(
          'IESTP Luciano Castillo Colonna',
          style: TextStyle(color: Color(0xFF9AA9BD), fontSize: 9),
        ),
      ],
    );
  }
}

class InstitutionHero extends StatelessWidget {
  const InstitutionHero({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: 935 / 267,
        child: Image.asset(
          'assets/FondoBarraArriba.jpg',
          fit: BoxFit.cover,
          semanticLabel: 'IESTP Luciano Castillo Colonna',
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({super.key, required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: appNavy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(
                color: appMuted,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
        ],
      ),
    );
  }
}

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
        leading: CircleAvatar(
          backgroundColor: color,
          child: Icon(icon, color: appBlue, size: 21),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: appNavy,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            subtitle,
            style: const TextStyle(color: appMuted, fontSize: 10),
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: appMuted, size: 20),
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: appBlue, size: 22),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: appNavy,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(
                color: appMuted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onTap,
                child: Text(
                  actionLabel,
                  style: const TextStyle(fontSize: 12, color: appBlue),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GraduateEmail {
  const GraduateEmail({
    required this.initials,
    required this.name,
    required this.program,
    required this.email,
    required this.emailStatus,
  });

  final String initials;
  final String name;
  final String program;
  final String email;
  final String emailStatus;
}

class GraduateEmailCard extends StatelessWidget {
  const GraduateEmailCard({
    super.key,
    required this.graduate,
    required this.highlighted,
    required this.onWrite,
  });

  final GraduateEmail graduate;
  final bool highlighted;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted
        ? const Color(0xFF0795F5)
        : const Color(0xFFD0D8E0);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDCE3EA),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borderColor, width: highlighted ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFFEDF2F7),
                child: Text(
                  graduate.initials,
                  style: const TextStyle(
                    color: appBlue,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      graduate.name,
                      style: const TextStyle(
                        color: appNavy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      graduate.program,
                      style: const TextStyle(color: appMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            graduate.email,
            style: const TextStyle(color: appMuted, fontSize: 11),
          ),
          const SizedBox(height: 5),
          Text(
            graduate.emailStatus,
            style: const TextStyle(color: appMuted, fontSize: 10),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 30,
            child: FilledButton.icon(
              onPressed: onWrite,
              icon: const Icon(Icons.mail_outline, size: 12),
              label: const Text('Escribirle'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEDF2F7),
                foregroundColor: appBlue,
                elevation: 0,
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StaffSettingTile extends StatelessWidget {
  const StaffSettingTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFDCE3EA),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFD0D8E0)),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: const Color(0xFFEDF2F7),
          child: Icon(icon, size: 16, color: appBlue),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: appNavy,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            subtitle,
            style: const TextStyle(color: appMuted, fontSize: 9),
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: appMuted, size: 19),
      ),
    );
  }
}

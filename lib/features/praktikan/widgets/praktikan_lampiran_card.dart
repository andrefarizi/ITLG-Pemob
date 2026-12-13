import 'package:flutter/material.dart';

import '../../laboran/widgets/laboran_ui.dart';
import '../../shared/lab_actions.dart';
import '../praktikan_store.dart';
import 'praktikan_ui.dart';

/// Kartu berkas yang dilampirkan asisten pada modul atau tugas.
class PrakLampiranCard extends StatelessWidget {
  final String title;
  final List<PrakFile> files;
  final String source;

  const PrakLampiranCard({
    super.key,
    required this.title,
    required this.files,
    required this.source,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      children: [
        PrakSpaceRow(
          left: LabSectionTitle(icon: 'attach', text: title),
          right: PrakSideLink('${files.length} Berkas'),
        ),
        LabColumn(
          gap: 8,
          children: [
            for (final f in files)
              PrakFileItem(
                name: f.name,
                meta: f.meta.replaceAll(' • Tersimpan di server', ''),
                action: 'download',
                onAction: () => labShowFilePreview(
                  context,
                  name: f.name,
                  source: source,
                  remotePath: f.path ?? '',
                ),
              ),
          ],
        ),
      ],
    );
  }
}

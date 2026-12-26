import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../components/app_theme.dart';
import '../../components/kpi_card.dart';
import '../../services/ocr_service.dart';
import 'bon_form_screen.dart';

/// Écran de scan d'un ticket de carburant (caméra ou galerie + OCR ML Kit hors ligne).
class ScanTicketScreen extends StatefulWidget {
  const ScanTicketScreen({super.key});

  @override
  State<ScanTicketScreen> createState() => _ScanTicketScreenState();
}

class _ScanTicketScreenState extends State<ScanTicketScreen> {
  final ImagePicker _picker = ImagePicker();
  final OcrService _ocrService = OcrService();

  String? _savedImagePath;
  TicketOcrData? _ocrData;
  bool _processing = false;
  String? _errorMessage;

  @override
  void dispose() {
    _ocrService.dispose();
    super.dispose();
  }

  Future<String> _persistTicketImage(XFile picked) async {
    final appDir = await getApplicationDocumentsDirectory();
    final ticketsDir = Directory(p.join(appDir.path, 'tickets'));
    if (!await ticketsDir.exists()) {
      await ticketsDir.create(recursive: true);
    }
    final ext = p.extension(picked.path).isEmpty
        ? '.jpg'
        : p.extension(picked.path);
    final fileName = 'ticket_${DateTime.now().millisecondsSinceEpoch}$ext';
    final destPath = p.join(ticketsDir.path, fileName);
    await File(picked.path).copy(destPath);
    return destPath;
  }

  Future<void> _pickAndScan(ImageSource source) async {
    setState(() {
      _errorMessage = null;
      _processing = true;
    });

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (picked == null) {
        if (mounted) setState(() => _processing = false);
        return;
      }

      final persistedPath = await _persistTicketImage(picked);
      if (!mounted) return;
      setState(() {
        _savedImagePath = persistedPath;
        _ocrData = null;
      });

      final data = await _ocrService.scanImage(persistedPath);
      if (!mounted) return;
      setState(() {
        _ocrData = data;
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _errorMessage =
            'Échec de la capture ou de la reconnaissance OCR : $e\nVous pouvez tout de même vérifier ou saisir les champs manuellement.';
      });
    }
  }

  Future<void> _openForm({bool withOcr = true}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BonFormScreen(
          ocrData: withOcr ? _ocrData : null,
          imagePath: withOcr ? _savedImagePath : null,
        ),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ocr = _ocrData;

    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un ticket')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Boutons d'acquisition image
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '1. Capturez ou importez le ticket',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'L’analyse OCR s’exécute directement sur le téléphone (fonctionne sans connexion).',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _processing
                        ? null
                        : () => _pickAndScan(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Prendre une photo (Caméra)'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _processing
                        ? null
                        : () => _pickAndScan(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choisir dans la galerie'),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed:
                        _processing ? null : () => _openForm(withOcr: false),
                    icon: const Icon(Icons.edit_note_outlined),
                    label: const Text('Saisie manuelle sans photo'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (_errorMessage != null) ...[
            ErrorBanner(message: _errorMessage!),
            const SizedBox(height: 14),
          ],

          // Aperçu image + indicateur de chargement OCR
          if (_savedImagePath != null) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    child: const Row(
                      children: [
                        Icon(Icons.image_outlined,
                            color: AppTheme.primary, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Aperçu du ticket',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: Image.file(
                      File(_savedImagePath!),
                      fit: BoxFit.contain,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (_processing)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(
                      'Lecture OCR du ticket en cours...',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),

          // Résumé des champs extraits par OCR
          if (ocr != null && !_processing) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          ocr.nombreChampsDetectes >= 6
                              ? Icons.check_circle
                              : Icons.info_outline,
                          color: ocr.nombreChampsDetectes >= 6
                              ? AppTheme.success
                              : AppTheme.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '2. Résultat OCR : ${ocr.nombreChampsDetectes} / 10 champs détectés',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _OcrPreviewRow('Station', ocr.station),
                    _OcrPreviewRow('Date / heure', ocr.dateAffichage),
                    _OcrPreviewRow('N° du bon', ocr.numeroBon),
                    _OcrPreviewRow('Plaque', ocr.immatriculation),
                    _OcrPreviewRow('Véhicule', ocr.vehiculeLabel),
                    _OcrPreviewRow('Conducteur', ocr.conducteurNom),
                    _OcrPreviewRow(
                      'Kilométrage',
                      ocr.kilometrage != null
                          ? AppFormat.formatKm(ocr.kilometrage!)
                          : null,
                    ),
                    _OcrPreviewRow('Carburant', ocr.typeCarburant),
                    _OcrPreviewRow(
                      'Litres',
                      ocr.litres != null
                          ? AppFormat.formatLitres(ocr.litres!)
                          : null,
                    ),
                    _OcrPreviewRow(
                      'Prix unitaire',
                      ocr.prixUnitaire != null
                          ? '${ocr.prixUnitaire!.round()} FCFA/L'
                          : null,
                    ),
                    _OcrPreviewRow(
                      'Montant total',
                      ocr.montant != null
                          ? AppFormat.formatFcfa(ocr.montant!)
                          : null,
                    ),
                    const SizedBox(height: 8),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Voir le texte OCR brut',
                        style: TextStyle(fontSize: 13),
                      ),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            ocr.rawText.isEmpty
                                ? '(Aucun texte reconnu)'
                                : ocr.rawText,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => _openForm(withOcr: true),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Vérifier et enregistrer'),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (_savedImagePath != null && !_processing) ...[
            FilledButton.icon(
              onPressed: () => _openForm(withOcr: true),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Continuer vers le formulaire'),
            ),
          ],
        ],
      ),
    );
  }
}

class _OcrPreviewRow extends StatelessWidget {
  const _OcrPreviewRow(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final found = value != null && value!.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            found ? Icons.check_circle_outline : Icons.help_outline,
            size: 16,
            color: found ? AppTheme.success : AppTheme.textSecondary,
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              found ? value! : 'À renseigner',
              style: TextStyle(
                fontSize: 13,
                fontWeight: found ? FontWeight.w600 : FontWeight.normal,
                color: found ? AppTheme.textPrimary : AppTheme.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

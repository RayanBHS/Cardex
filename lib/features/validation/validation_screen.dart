import 'dart:async';
import 'dart:io';
import '../../core/services/thumbnail_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';
import '../../core/database/brands_database.dart';
import '../../core/models/car_recognition_result.dart';
import '../../core/providers/recognition_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/services/exif_service.dart';
import '../../core/services/image_optimizer.dart';
import '../../core/services/photo_dimensions.dart';
import '../../core/services/location_service.dart';
import '../../core/services/temp_file_cleaner.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../widgets/car_image.dart';
import 'crop_studio.dart';

class ValidationScreen extends ConsumerStatefulWidget {
  final File imageFile;
  final CarRecognitionResult? recognitionResult;
  final bool isSimulation;
  final bool isGpsEnabled;
  final int? existingCaptureId;

  /// Position demandée au déclenchement, encore en vol.
  ///
  /// Lancée par l'écran caméra sans bloquer la navigation : le temps que
  /// l'utilisateur valide l'identification, le point est arrivé.
  final Future<LocationResult>? pendingLocation;

  const ValidationScreen({
    super.key,
    required this.imageFile,
    this.recognitionResult,
    required this.isSimulation,
    this.isGpsEnabled = true,
    this.pendingLocation,
    this.existingCaptureId,
  });

  @override
  ConsumerState<ValidationScreen> createState() => _ValidationScreenState();
}

class _ValidationScreenState extends ConsumerState<ValidationScreen> {
  late bool _success;
  late String _brand;
  late String _model;
  late double _confidence;
  late String _errorMessage;

  List<CarPrediction> _alternatives = [];
  bool _isAnalyzing = false;
  bool _requestInFlight = false;
  bool _isSaving = false;

  /// Cause du dernier echec de localisation, pour l'afficher plutot que de
  /// laisser un « Lieu inconnu » muet.
  LocationFailure? _locationFailure;
  bool _isEditing = false;
  bool _showManualPassButton = false;
  Timer? _manualPassTimer;
  File? _editedImageFile;
  File get _activeImageFile => _editedImageFile ?? widget.imageFile;
  double _imageAspectRatio = 4 / 3;

  double _getPreviewAspectRatio() =>
      _imageAspectRatio > 0 ? _imageAspectRatio : 1.5;

  final _brandController = TextEditingController();
  final _modelController = TextEditingController();

  // Mapping des modèles simulés vers de vraies images Unsplash pour le rendu premium
  static const Map<String, String> _simulationImages = {
    'Porsche_911 GT3 RS':
        'https://images.unsplash.com/photo-1614162692292-7ac56d7f7f1e?q=80&w=600&auto=format&fit=crop',
    'Tesla_Model S Plaid':
        'https://images.unsplash.com/photo-1619767886558-efdc259cde1a?q=80&w=600&auto=format&fit=crop',
    'Audi_R8 V10 Decennium':
        'https://images.unsplash.com/photo-1606016159991-dfe4f2746ad5?q=80&w=600&auto=format&fit=crop',
    'Alpine_A110 R':
        'https://images.unsplash.com/photo-1611245801097-4523e12de7ab?q=80&w=600&auto=format&fit=crop',
    'Ford_GT':
        'https://images.unsplash.com/photo-1584433144859-1fc3ab844153?q=80&w=600&auto=format&fit=crop',
    'Ferrari_SF90 Stradale':
        'https://images.unsplash.com/photo-1503376780353-7e6692767b70?q=80&w=600&auto=format&fit=crop',
    'Peugeot_208 GT':
        'https://images.unsplash.com/photo-1627454820516-dc767bcb4d3e?q=80&w=600&auto=format&fit=crop',
    'Renault_Clio V E-Tech':
        'https://images.unsplash.com/photo-1605559424843-9e4c228bf1c2?q=80&w=600&auto=format&fit=crop',
    'BMW_M4 Competition':
        'https://images.unsplash.com/photo-1555215695-3004980ad54e?q=80&w=600&auto=format&fit=crop',
    'Lamborghini_Huracan Tecnica':
        'https://images.unsplash.com/photo-1532581291347-9c39cf10a73c?q=80&w=600&auto=format&fit=crop',
  };

  @override
  void initState() {
    super.initState();
    try {
      readPhotoDimensions(widget.imageFile).then((decoded) {
        if (mounted && decoded.height > 0) {
          setState(() {
            _imageAspectRatio = decoded.width / decoded.height;
          });
        }
      }).catchError((_) {});
    } catch (_) {}

    if (widget.recognitionResult != null) {
      _isAnalyzing = false;
      _initData(widget.recognitionResult!);
    } else {
      _isAnalyzing = true;
      _success = false;
      _brand = '';
      _model = '';
      _confidence = 0.0;
      _errorMessage = '';
      _isEditing = false;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runAiAnalysis();
      });
    }
  }

  void _initData(CarRecognitionResult result) {
    _alternatives = result.prediction?.alternatives ?? [];
    _success = result.success;
    _confidence = result.prediction?.confidence ?? 0.0;
    _errorMessage = result.errorMessage ?? '';

    if (_success && result.prediction != null) {
      _brand = result.prediction!.brand;
      _model = result.prediction!.model;
      _isEditing = false;
    } else {
      _brand = '';
      _model = '';
      _isEditing = true;
    }

    _brandController.text = _brand;
    _modelController.text = _model;
  }

  Future<void> _runAiAnalysis() async {
    if (_isSaving || _requestInFlight || !mounted) return;
    _requestInFlight = true;
    setState(() => _isAnalyzing = true);
    // Démarrer le timer de 3 secondes pour afficher le bouton "Passer Manuellement"
    _manualPassTimer?.cancel();
    _manualPassTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isAnalyzing) {
        setState(() {
          _showManualPassButton = true;
        });
      }
    });

    try {
      final recognitionEngine = ref.read(carRecognitionProvider);
      final settings = ref.read(aiSettingsProvider);
      final settingsRepo = ref.read(settingsRepositoryProvider);

      final apiKey = await settingsRepo.getApiKey(settings.provider) ?? '';

      // Optimiser et compresser l'image en 1080p max avant envoi à l'IA pour économiser les tokens
      final optimizedImage =
          await ImageOptimizer.optimizeForAi(widget.imageFile);

      final result = await recognitionEngine.recognize(
        optimizedImage,
        apiKey,
        settings.model,
      );

      // L'image optimisee n'a servi qu'a cet appel : inutile de la laisser
      // s'accumuler dans le repertoire temporaire. La garde de prefixe evite
      // de toucher l'originale quand l'optimisation a echoue et l'a renvoyee
      // telle quelle.
      if (optimizedImage.path != widget.imageFile.path) {
        await TempFileCleaner.deleteIfOurs(optimizedImage);
      }

      _manualPassTimer?.cancel();

      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _initData(result);
        });
      }
    } catch (e) {
      _manualPassTimer?.cancel();
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _success = false;
          _errorMessage = e.toString();
          _isEditing = true;
          _brandController.text = '';
          _modelController.text = '';
        });
      }
    } finally {
      _requestInFlight = false;
    }
  }

  Future<void> _openCropStudio() async {
    final result = await Navigator.of(context).push<File>(
      MaterialPageRoute(
        builder: (_) =>
            CropStudio(source: _activeImageFile, original: widget.imageFile),
      ),
    );
    if (result == null || !mounted) return;

    // Le recadrage precedent est remplace : son fichier ne sert plus.
    final previous = _editedImageFile;
    double aspect = _imageAspectRatio;
    try {
      final decoded = await readPhotoDimensions(result);
      if (decoded.height > 0) aspect = decoded.width / decoded.height;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _editedImageFile = result;
      _imageAspectRatio = aspect;
    });
    if (previous != null) await TempFileCleaner.deleteIfOurs(previous);
  }

  @override
  void dispose() {
    _manualPassTimer?.cancel();
    _brandController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  // Renvoie le chemin d'image à afficher (URL réseau ou fichier local)
  /// Chemin de l'image à afficher : illustration en simulation, sinon le
  /// fichier local.
  ///
  /// Sans illustration pour ce couple marque/modèle, on retombe sur la photo
  /// réelle. L'ancien repli renvoyait la **première** illustration de la liste,
  /// donc une Porsche pour n'importe quelle saisie manuelle.
  String _getImagePathToShow() {
    if (widget.isSimulation && _success && !_isAnalyzing) {
      final illustration = _simulationImages['${_brand}_$_model'];
      if (illustration != null) return illustration;
    }
    return _activeImageFile.path;
  }

  /// Position de la capture : le relevé GPS s'il a abouti, sinon les EXIF de
  /// l'image — utile pour une photo importée depuis la galerie.
  ///
  /// Le nom du lieu est résolu par géocodage inverse dans les deux cas.
  Future<CaptureLocation?> _resolveLocation() async {
    _locationFailure = null;

    final pending = widget.pendingLocation;
    if (pending != null) {
      final result = await pending;
      if (result.isSuccess) {
        final point = result.location!;
        final place =
            await ExifService.reverseGeocode(point.latitude, point.longitude);
        return point.withPlaceName(place);
      }
      _locationFailure = result.failure;
    }

    // Repli : les métadonnées de l'image. Le plugin caméra n'en écrit pas,
    // mais une photo importée en contient souvent.
    final exif = await ExifService.extractGps(widget.imageFile);
    if (exif != null) {
      _locationFailure = null;
      return CaptureLocation(
        latitude: exif.latitude,
        longitude: exif.longitude,
        placeName: exif.locationName,
      );
    }

    return null;
  }

  Future<void> _saveToCollection() async {
    // L'enregistrement enchaine plusieurs await (copie de fichier, EXIF,
    // geocodage inverse, ecriture Isar) : sans garde, deux appuis rapproches
    // creent deux captures et deux fichiers image.
    if (_isSaving) return;

    final finalBrand = _brandController.text.trim();
    final finalModel = _modelController.text.trim();

    if (finalBrand.isEmpty || finalModel.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Veuillez renseigner la marque et le modèle.')),
      );
      return;
    }

    // Déterminer s'il y a eu édition manuelle
    final manuallyVerified = _isEditing ||
        finalBrand.toLowerCase() != _brand.toLowerCase() ||
        finalModel.toLowerCase() != _model.toLowerCase();

    String savedImagePath = '';

    setState(() => _isSaving = true);

    try {
      if (widget.existingCaptureId != null) {
        await ref.read(collectionRepositoryProvider).updateCaptureModel(
            widget.existingCaptureId!, finalBrand, finalModel);
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final illustration = widget.isSimulation
          ? _simulationImages['${finalBrand}_$finalModel']
          : null;

      if (illustration != null) {
        // Mode simulateur, illustration connue pour ce modèle. Sans elle on
        // enregistre la vraie photo : l'ancien repli associait la première
        // illustration de la liste, donc une Porsche, à n'importe quelle saisie.
        savedImagePath = illustration;
      } else {
        // En mode réel, copier l'image temporaire de la caméra vers le stockage persistant
        final appDocDir = await getApplicationDocumentsDirectory();
        final photosDir = Directory(path.join(appDocDir.path, 'photos'));

        if (!await photosDir.exists()) {
          await photosDir.create(recursive: true);
        }

        final fileExt = path.extension(_activeImageFile.path).isEmpty
            ? '.jpg'
            : path.extension(_activeImageFile.path);

        final uniqueName = '${const Uuid().v4()}$fileExt';
        final destinationFile = File(path.join(photosDir.path, uniqueName));

        await _activeImageFile.copy(destinationFile.path);
        savedImagePath = destinationFile.path;
      }

      if (!savedImagePath.startsWith('http')) {
        await ThumbnailService.forImage(savedImagePath);
      }

      // Enregistrer dans la base via le repository
      final repo = ref.read(collectionRepositoryProvider);
      final aiSettings = ref.read(aiSettingsProvider);

      // Position : celle relevée par le GPS au déclenchement en priorité, sinon
      // les métadonnées EXIF — seule source disponible pour une photo importée
      // depuis la galerie.
      double? latitude;
      double? longitude;
      String locationName =
          widget.isSimulation ? 'Localisation simulée' : 'Lieu inconnu';

      if (widget.isGpsEnabled) {
        final resolved = await _resolveLocation();
        if (resolved != null) {
          latitude = resolved.latitude;
          longitude = resolved.longitude;
          locationName = resolved.placeName ?? locationName;
        } else if (_locationFailure != null) {
          locationName = LocationService.describe(_locationFailure!);
        }
      } else {
        locationName = 'Localisation désactivée';
      }

      final newCapture = await repo.addCapture(
        brand: finalBrand,
        model: finalModel,
        imagePath: savedImagePath,
        confidence: _success ? _confidence : 1.0,
        recognitionProvider: aiSettings.provider.name,
        manuallyVerified: manuallyVerified,
        locationName: locationName,
        latitude: latitude,
        longitude: longitude,
      );

      final allCaptures = await repo.getAllCaptures();
      final newAchievements =
          await BrandAchievementService.getForCapture(newCapture, allCaptures);

      if (mounted) {
        final message = newAchievements.isNotEmpty
            ? 'Succès débloqué : ${newAchievements.map((a) => a.title).join(", ")} !'
            : '$finalBrand $finalModel ajouté avec succès !';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor:
                newAchievements.isNotEmpty ? AppTheme.amber : Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erreur de sauvegarde : $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      // Le recadrage a ete copie vers le stockage persistant : l'intermediaire
      // ne sert plus.
      final edited = _editedImageFile;
      if (edited != null) {
        await TempFileCleaner.deleteIfOurs(edited);
      }
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageToShow = _getImagePathToShow();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Validation',
            style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_alternatives.isNotEmpty) ...[
                const Text('Autres possibilités'),
                Wrap(spacing: 8, children: [
                  for (final alternative in _alternatives)
                    LiquidGlassPill(
                        child: Center(
                            widthFactor: 1,
                            child: Text(
                                '${alternative.brand} ${alternative.model}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)),
                        onTap: () => setState(() {
                              _brand = alternative.brand;
                              _model = alternative.model;
                              _confidence = alternative.confidence;
                              _brandController.text = _brand;
                              _modelController.text = _model;
                              _isEditing = true;
                            }))
                ]),
              ],
              if (!_isAnalyzing)
                TextButton.icon(
                    onPressed: _runAiAnalysis,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Relancer la reconnaissance')),
              // Aperçu de la photo entière (Sans aucun bord noir, respectant son ratio réel)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: _getPreviewAspectRatio(),
                      child: Stack(
                        children: [
                          CarImage(
                            imagePath: imageToShow,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.contain,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Bouton Studio de Recadrage discret placé HORS de la photo
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _openCropStudio,
                      icon: Icon(
                        Icons.crop_rotate_rounded,
                        size: 16,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      label: Text(
                        'Recadrer la photo',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        backgroundColor: isDark
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.05),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Formulaire dynamique
              if (_isAnalyzing) ...[
                _buildAnalysisLoader(isDark),
                const SizedBox(height: 20),
              ] else if (!_success) ...[
                _buildFailureBanner(isDark),
                const SizedBox(height: 20),
              ] else if (!_isEditing) ...[
                _buildPredictionDisplay(isDark),
                const SizedBox(height: 24),
              ],

              if (_isEditing && !_isAnalyzing) ...[
                _buildEditForm(isDark),
                const SizedBox(height: 28),
              ],

              // Actions
              if (!_isAnalyzing)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveToCollection,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Ajouter à ma bibliothèque',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),

              if (!_isEditing && _success && !_isAnalyzing) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => setState(() => _isEditing = true),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.primary,
                    ),
                    child: const Text(
                      'Modifier l\'identification',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFailureBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Colors.redAccent, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Identification échouée',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.redAccent),
                ),
                const SizedBox(height: 2),
                Text(
                  _errorMessage.isNotEmpty
                      ? _errorMessage
                      : 'L\'IA n\'a pas pu identifier cette voiture. Saisie manuelle requise.',
                  style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPredictionDisplay(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'RÉSULTAT DE L\'ANALYSE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Confiance: ${(_confidence * 100).toInt()}%',
                style: const TextStyle(
                  color: Colors.green,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _brand.toUpperCase(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _model,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: _confidence,
          backgroundColor:
              isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          color: Colors.green,
          borderRadius: BorderRadius.circular(4),
          minHeight: 6,
        ),
      ],
    );
  }

  Widget _buildEditForm(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CORRECTEUR MANUEL',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        const Text('MARQUE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Autocomplete<String>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<String>.empty();
            }
            final query = textEditingValue.text.toLowerCase();
            return kAllBrands
                .map((b) => b.name)
                .where((name) => name.toLowerCase().contains(query))
                .take(6);
          },
          onSelected: (String selection) {
            _brandController.text = selection;
          },
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            if (controller.text.isEmpty && _brandController.text.isNotEmpty) {
              controller.text = _brandController.text;
            }
            return TextField(
              controller: controller,
              focusNode: focusNode,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (val) {
                _brandController.text = val;
              },
              decoration: InputDecoration(
                hintText: 'Ex: Porsche',
                filled: true,
                fillColor: isDark ? AppTheme.darkSurface : Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(12),
                color: isDark ? AppTheme.darkSurface : Colors.white,
                child: Container(
                  width: MediaQuery.of(context).size.width - 48,
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final String option = options.elementAt(index);
                      return InkWell(
                        onTap: () => onSelected(option),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            border: index < options.length - 1
                                ? Border(
                                    bottom: BorderSide(
                                        color: isDark
                                            ? Colors.white10
                                            : Colors.black
                                                .withValues(alpha: 0.05),
                                        width: 0.5))
                                : null,
                          ),
                          child: Text(
                            option,
                            style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.black87,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const Text('MODÈLE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: _modelController,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            hintText: 'Ex: 911 GT3',
            filled: true,
            fillColor: isDark ? AppTheme.darkSurface : Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalysisLoader(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color:
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Analyse par l\'IA en cours...',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Identification du véhicule...',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
          if (_showManualPassButton) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () {
                _manualPassTimer?.cancel();
                setState(() {
                  _isAnalyzing = false;
                  _isEditing = true;
                });
              },
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: const Text('Passer Manuellement',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

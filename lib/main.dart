import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crop_image/crop_image.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import 'screens/about_screen.dart';
import 'screens/guide_screen.dart';
import 'services/image_processor.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

void main() {
  runApp(const PictureResizeApp());
}

class PictureResizeApp extends StatelessWidget {
  const PictureResizeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp(
          title: 'Web Image Resizer',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blueAccent,
              brightness: Brightness.light,
            ),
            useMaterial3: true,
            tooltipTheme: const TooltipThemeData(
              waitDuration: Duration(milliseconds: 400),
            ),
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blueAccent,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
            tooltipTheme: const TooltipThemeData(
              waitDuration: Duration(milliseconds: 400),
            ),
          ),
          themeMode: currentMode,
          home: const ResizerHome(),
        );
      },
    );
  }
}

class _GalleryItem {
  _GalleryItem({required this.bytes, this.filename});

  Uint8List bytes;
  String? filename;
}

class ResizerHome extends StatefulWidget {
  const ResizerHome({super.key});

  @override
  State<ResizerHome> createState() => _ResizerHomeState();
}

class _ResizerHomeState extends State<ResizerHome> {
  Uint8List? _previewBytes;
  int? _originalWidth;
  int? _originalHeight;

  bool _isLoading = false;
  bool _isDragging = false;

  // Gallery (speichert Bytes + ursprünglichen Dateinamen pro Bild)
  final List<_GalleryItem> _gallery = [];
  int _activeGalleryIndex = -1;

  final TextEditingController _widthController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  bool _keepAspectRatio = true;

  String _selectedFormat = 'jpg'; // jpg, png
  double _quality = 85; // 10 - 100

  // Erweiterte Einstellungen
  img.Interpolation _interpolation = img.Interpolation.linear;
  bool _stripMetadata = true;
  String _watermarkText = '';
  bool _grayscale = false;
  bool _adjustContrast = false;
  String _filenamePattern = '[original]_web_[width]x[height]';
  final TextEditingController _maxKbController = TextEditingController();
  String? _originalFilename;

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    _maxKbController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  Future<void> _processImageBytes(
    Uint8List bytes, {
    bool isNewImport = false,
    String? filename,
  }) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    // Kurz warten, damit Flutter das Lade-Overlay rendern kann.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    ui.Image? decoded;
    try {
      decoded = await decodeImageFromList(bytes);
      if (!mounted) return;

      final width = decoded.width;
      final height = decoded.height;

      setState(() {
        _previewBytes = bytes;
        _originalWidth = width;
        _originalHeight = height;
        _widthController.text = width.toString();
        _heightController.text = height.toString();

        if (isNewImport) {
          _gallery.add(_GalleryItem(bytes: bytes, filename: filename));
          _activeGalleryIndex = _gallery.length - 1;
          _originalFilename = filename;
        } else if (_activeGalleryIndex >= 0 &&
            _activeGalleryIndex < _gallery.length) {
          _gallery[_activeGalleryIndex].bytes = bytes;
          _originalFilename = _gallery[_activeGalleryIndex].filename;
        }
      });
    } catch (_) {
      _showMessage('Bild konnte nicht geladen werden.');
    } finally {
      decoded?.dispose();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image);
      if (result.isEmpty || !mounted) return;

      setState(() {
        _isLoading = true;
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final file = result.first;
      final bytes = await file.readAsBytes();
      await _processImageBytes(bytes, isNewImport: true, filename: file.name);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      _showMessage('Datei konnte nicht gelesen werden.');
    }
  }

  Future<void> _selectGalleryItem(int index) async {
    if (index < 0 || index >= _gallery.length || index == _activeGalleryIndex) {
      return;
    }

    if (_previewBytes != null &&
        _activeGalleryIndex >= 0 &&
        _activeGalleryIndex < _gallery.length) {
      _gallery[_activeGalleryIndex].bytes = _previewBytes!;
    }

    setState(() {
      _activeGalleryIndex = index;
      _originalFilename = _gallery[index].filename;
    });

    await _processImageBytes(_gallery[index].bytes);
  }

  void _duplicateCurrent() {
    if (_previewBytes == null) return;
    setState(() {
      if (_activeGalleryIndex >= 0 && _activeGalleryIndex < _gallery.length) {
        _gallery[_activeGalleryIndex].bytes = _previewBytes!;
      }
      _gallery.add(
        _GalleryItem(
          bytes: Uint8List.fromList(_previewBytes!),
          filename: _originalFilename,
        ),
      );
      _activeGalleryIndex = _gallery.length - 1;
    });
  }

  Future<void> _deleteGalleryItem(int index) async {
    if (index < 0 || index >= _gallery.length) return;

    Uint8List? bytesToLoad;

    setState(() {
      _gallery.removeAt(index);
      if (_gallery.isEmpty) {
        _previewBytes = null;
        _originalWidth = null;
        _originalHeight = null;
        _originalFilename = null;
        _activeGalleryIndex = -1;
        _widthController.clear();
        _heightController.clear();
      } else {
        if (_activeGalleryIndex == index) {
          _activeGalleryIndex = index > 0 ? index - 1 : 0;
          _originalFilename = _gallery[_activeGalleryIndex].filename;
          bytesToLoad = _gallery[_activeGalleryIndex].bytes;
        } else if (_activeGalleryIndex > index) {
          _activeGalleryIndex--;
        }
      }
    });

    if (bytesToLoad != null) {
      await _processImageBytes(bytesToLoad!);
    }
  }

  void _onWidthChanged(String value) {
    if (!_keepAspectRatio ||
        _originalWidth == null ||
        _originalHeight == null) {
      return;
    }
    final w = int.tryParse(value);
    if (w != null && w > 0) {
      final h = calculateProportionalHeight(
        width: w,
        originalWidth: _originalWidth!,
        originalHeight: _originalHeight!,
      );
      _heightController.text = h.toString();
    }
  }

  void _onHeightChanged(String value) {
    if (!_keepAspectRatio ||
        _originalWidth == null ||
        _originalHeight == null) {
      return;
    }
    final h = int.tryParse(value);
    if (h != null && h > 0) {
      final w = calculateProportionalWidth(
        height: h,
        originalWidth: _originalWidth!,
        originalHeight: _originalHeight!,
      );
      _widthController.text = w.toString();
    }
  }

  Future<void> _showCropDialog() async {
    if (_previewBytes == null ||
        _originalWidth == null ||
        _originalHeight == null) {
      return;
    }

    final controller = CropController(
      aspectRatio:
          _keepAspectRatio ? (_originalWidth! / _originalHeight!) : null,
    );
    String selectedRatioName = _keepAspectRatio ? 'Original' : 'Frei';
    bool isCropping = false;

    Uint8List? croppedBytes;
    try {
      croppedBytes = await showDialog<Uint8List>(
        context: context,
        builder: (dialogContext) {
          final screenSize = MediaQuery.sizeOf(dialogContext);
          final dialogWidth = math.min(800.0, screenSize.width * 0.9);
          final dialogHeight = math.min(600.0, screenSize.height * 0.72);

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Bild zuschneiden'),
                content: SizedBox(
                  width: dialogWidth,
                  height: dialogHeight,
                  child: Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ChoiceChip(
                              label: const Text('Original'),
                              selected: selectedRatioName == 'Original',
                              onSelected: isCropping
                                  ? null
                                  : (val) {
                                      if (val) {
                                        controller.aspectRatio =
                                            _originalWidth! / _originalHeight!;
                                        setDialogState(
                                          () => selectedRatioName = 'Original',
                                        );
                                      }
                                    },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Frei'),
                              selected: selectedRatioName == 'Frei',
                              onSelected: isCropping
                                  ? null
                                  : (val) {
                                      if (val) {
                                        controller.aspectRatio = null;
                                        setDialogState(
                                          () => selectedRatioName = 'Frei',
                                        );
                                      }
                                    },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('1:1 (Quadrat)'),
                              selected: selectedRatioName == '1:1',
                              onSelected: isCropping
                                  ? null
                                  : (val) {
                                      if (val) {
                                        controller.aspectRatio = 1.0;
                                        setDialogState(
                                          () => selectedRatioName = '1:1',
                                        );
                                      }
                                    },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('16:9'),
                              selected: selectedRatioName == '16:9',
                              onSelected: isCropping
                                  ? null
                                  : (val) {
                                      if (val) {
                                        controller.aspectRatio = 16 / 9;
                                        setDialogState(
                                          () => selectedRatioName = '16:9',
                                        );
                                      }
                                    },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('4:3'),
                              selected: selectedRatioName == '4:3',
                              onSelected: isCropping
                                  ? null
                                  : (val) {
                                      if (val) {
                                        controller.aspectRatio = 4 / 3;
                                        setDialogState(
                                          () => selectedRatioName = '4:3',
                                        );
                                      }
                                    },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: CropImage(
                          image: Image.memory(_previewBytes!),
                          controller: controller,
                          onCrop: (_) {},
                          scrimColor: Colors.black.withAlpha(127),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        isCropping ? null : () => Navigator.of(context).pop(),
                    child: const Text('Abbrechen'),
                  ),
                  FilledButton(
                    onPressed: isCropping
                        ? null
                        : () async {
                            setDialogState(() => isCropping = true);
                            ui.Image? uiImage;
                            try {
                              // Vor dem Schließen des Dialogs zuschneiden, solange
                              // das CropImage-Widget noch gemounted ist.
                              uiImage = await controller.croppedBitmap();
                              final byteData = await uiImage.toByteData(
                                format: ui.ImageByteFormat.png,
                              );
                              if (context.mounted) {
                                Navigator.of(context).pop(
                                  byteData?.buffer.asUint8List(),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                setDialogState(() => isCropping = false);
                                Navigator.of(context).pop();
                              }
                              _showMessage(
                                'Bild konnte nicht zugeschnitten werden.',
                              );
                            } finally {
                              uiImage?.dispose();
                            }
                          },
                    child: isCropping
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Übernehmen'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      controller.dispose();
    }

    if (croppedBytes != null && mounted) {
      await _processImageBytes(croppedBytes);
    }
  }

  Future<void> _saveImage() async {
    if (_previewBytes == null ||
        _originalWidth == null ||
        _originalHeight == null) {
      return;
    }

    final w = int.tryParse(_widthController.text);
    final h = int.tryParse(_heightController.text);

    if (w == null || h == null || w <= 0 || h <= 0) {
      _showMessage('Bitte gültige Werte (> 0) für Breite und Höhe eingeben.');
      return;
    }

    setState(() {
      _isLoading = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50));

    try {
      final request = ImageProcessRequest(
        bytes: _previewBytes!,
        width: w,
        height: h,
        format: _selectedFormat,
        quality: _quality.toInt(),
        interpolation: _interpolation,
        stripMetadata: _stripMetadata,
        watermarkText: _watermarkText,
        grayscale: _grayscale,
        adjustContrast: _adjustContrast,
        maxKb: int.tryParse(_maxKbController.text),
      );

      final bytes = await compute(processImageBytes, request);
      if (!mounted) return;

      if (bytes == null) {
        _showMessage('Bild konnte nicht verarbeitet werden.');
        return;
      }

      final ext = _selectedFormat;
      final mime = ext == 'jpg' ? 'image/jpeg' : 'image/png';
      final newName = buildOutputFilename(
        originalFilename: _originalFilename,
        pattern: _filenamePattern,
        width: w,
        height: h,
        extension: ext,
      );

      setState(() {
        _isLoading = false;
      });

      final outputFile = await FilePicker.saveFile(
        dialogTitle: 'Speichern unter...',
        fileName: newName,
        mimeType: mime,
        type: FileType.custom,
        allowedExtensions: [ext],
        bytes: bytes,
      );

      if (outputFile != null) {
        _showMessage(
          'Bild erfolgreich gespeichert! (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
          backgroundColor: Colors.green,
        );
      }
    } catch (_) {
      _showMessage('Fehler beim Speichern des Bildes.');
    } finally {
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _transformImage(ImageTransformAction action) async {
    if (_previewBytes == null) return;

    setState(() {
      _isLoading = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50));

    try {
      final resultBytes = await compute(
        transformImageBytes,
        ImageTransformRequest(bytes: _previewBytes!, action: action),
      );
      if (!mounted) return;

      if (resultBytes != null) {
        await _processImageBytes(resultBytes);
      } else {
        setState(() {
          _isLoading = false;
        });
        _showMessage('Transformation fehlgeschlagen.');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      _showMessage('Fehler bei der Bildtransformation.');
    }
  }

  Widget _buildLivePreview() {
    Widget imageWidget = Image.memory(_previewBytes!, fit: BoxFit.contain);

    // Grayscale
    if (_grayscale) {
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: imageWidget,
      );
    }

    // Contrast (+20%)
    if (_adjustContrast) {
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          1.2, 0, 0, 0, -25.5,
          0, 1.2, 0, 0, -25.5,
          0, 0, 1.2, 0, -25.5,
          0, 0, 0, 1, 0,
        ]),
        child: imageWidget,
      );
    }

    // Watermark-Vorschau (oberhalb der schwebenden Toolbar positioniert)
    if (_watermarkText.trim().isNotEmpty) {
      imageWidget = Stack(
        fit: StackFit.expand,
        children: [
          imageWidget,
          Positioned(
            left: 20,
            bottom: 88,
            child: IgnorePointer(
              child: Text(
                _watermarkText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black,
                      blurRadius: 4,
                      offset: Offset(1, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return imageWidget;
  }

  void _openSettingsDialog() {
    Offset dialogPosition = Offset.zero;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black12,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Transform.translate(
              offset: dialogPosition,
              child: AlertDialog(
                titlePadding: EdgeInsets.zero,
                title: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) {
                    setDialogState(() {
                      dialogPosition += details.delta;
                    });
                  },
                  child: const Padding(
                    padding: EdgeInsets.fromLTRB(24, 24, 24, 0),
                    child: Row(
                      children: [
                        Icon(Icons.drag_indicator, color: Colors.grey),
                        SizedBox(width: 8),
                        Expanded(child: Text('Erweiterte Bildeinstellungen')),
                      ],
                    ),
                  ),
                ),
                content: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<img.Interpolation>(
                          initialValue: _interpolation,
                          decoration: const InputDecoration(
                            labelText: 'Skalierungs-Algorithmus',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: img.Interpolation.linear,
                              child: Text('Bilinear (Guter Standard)'),
                            ),
                            DropdownMenuItem(
                              value: img.Interpolation.cubic,
                              child: Text('Bikubisch (Schärfer)'),
                            ),
                            DropdownMenuItem(
                              value: img.Interpolation.nearest,
                              child: Text('Nearest Neighbor (Pixel)'),
                            ),
                            DropdownMenuItem(
                              value: img.Interpolation.average,
                              child: Text('Average (Weich)'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => _interpolation = val);
                              setState(() => _interpolation = val);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        SwitchListTile(
                          title: const Text('Metadaten (EXIF) entfernen'),
                          subtitle: const Text('Löscht GPS & Kamera-Infos'),
                          value: _stripMetadata,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) {
                            setDialogState(() => _stripMetadata = val);
                            setState(() => _stripMetadata = val);
                          },
                        ),
                        SwitchListTile(
                          title: const Text('Schwarz-Weiß Filter (Grayscale)'),
                          value: _grayscale,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) {
                            setDialogState(() => _grayscale = val);
                            setState(() => _grayscale = val);
                          },
                        ),
                        SwitchListTile(
                          title: const Text('Kontrast leicht anheben (+20%)'),
                          value: _adjustContrast,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) {
                            setDialogState(() => _adjustContrast = val);
                            setState(() => _adjustContrast = val);
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          initialValue: _watermarkText,
                          decoration: const InputDecoration(
                            labelText: 'Wasserzeichen-Text',
                            hintText: 'z.B. (c) Robert Hofer 2026',
                          ),
                          onChanged: (val) {
                            _watermarkText = val;
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          initialValue: _filenamePattern,
                          decoration: const InputDecoration(
                            labelText: 'Dateinamen-Muster',
                            hintText: '[original]_[width]x[height]',
                          ),
                          onChanged: (val) {
                            _filenamePattern = val;
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _maxKbController,
                          decoration: const InputDecoration(
                            labelText: 'Ziel-Dateigröße (Max KB, nur JPG)',
                            hintText: 'Leer lassen für keine Grenze',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Schließen & Anwenden'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static const double _wideLayoutBreakpoint = 760.0;

  Widget _buildPreviewCard({required bool isWide}) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: _previewBytes != null
          ? Column(
              children: [
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      _buildLivePreview(),
                      Positioned(
                        left: isWide ? 16 : 8,
                        right: isWide ? 16 : 8,
                        bottom: isWide ? 16 : 8,
                        child: Center(
                          child: Card(
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: isWide ? 12.0 : 8.0,
                                vertical: isWide ? 8.0 : 4.0,
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      onPressed: _duplicateCurrent,
                                      icon: const Icon(
                                        Icons.control_point_duplicate,
                                      ),
                                      tooltip: 'Arbeitskopie anlegen',
                                    ),
                                    SizedBox(width: isWide ? 8 : 4),
                                    IconButton(
                                      onPressed: () => _transformImage(
                                        ImageTransformAction.flipHorizontal,
                                      ),
                                      icon: const Icon(Icons.flip),
                                      tooltip: 'Horizontal spiegeln',
                                    ),
                                    IconButton(
                                      onPressed: () => _transformImage(
                                        ImageTransformAction.rotateLeft,
                                      ),
                                      icon: const Icon(Icons.rotate_left),
                                      tooltip: 'Links drehen',
                                    ),
                                    SizedBox(width: isWide ? 8 : 4),
                                    Tooltip(
                                      message: 'Bildbereich zuschneiden',
                                      child: FilledButton.icon(
                                        onPressed: _showCropDialog,
                                        icon: const Icon(Icons.crop),
                                        label: const Text('Zuschneiden'),
                                      ),
                                    ),
                                    SizedBox(width: isWide ? 8 : 4),
                                    IconButton(
                                      onPressed: () => _transformImage(
                                        ImageTransformAction.rotateRight,
                                      ),
                                      icon: const Icon(Icons.rotate_right),
                                      tooltip: 'Rechts drehen',
                                    ),
                                    IconButton(
                                      onPressed: () => _transformImage(
                                        ImageTransformAction.flipVertical,
                                      ),
                                      icon: Transform.rotate(
                                        angle: math.pi / 2,
                                        child: const Icon(Icons.flip),
                                      ),
                                      tooltip: 'Vertikal spiegeln',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: isWide ? 16 : 8,
                        right: isWide ? 16 : 8,
                        child: IconButton.filledTonal(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.image_search),
                          tooltip: 'Anderes Bild wählen',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_gallery.length > 1)
                  Container(
                    height: 80,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withAlpha(100),
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _gallery.length,
                      itemBuilder: (context, index) {
                        final isSelected = index == _activeGalleryIndex;
                        return GestureDetector(
                          onTap: () => _selectGalleryItem(index),
                          child: Container(
                            width: 80,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.withAlpha(100),
                                width: isSelected ? 3 : 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.memory(
                                    _gallery[index].bytes,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () => _deleteGalleryItem(index),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            )
          : InkWell(
              onTap: _pickImage,
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_photo_alternate,
                        size: 80,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Bild auswählen oder hier ablegen',
                        style: TextStyle(fontSize: 18),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildSettingsCard({required bool isWide}) {
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Einstellungen',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Divider(height: isWide ? 32 : 24),

        // Size
        Text(
          'Größe (px)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _widthController,
                decoration: const InputDecoration(
                  labelText: 'Breite',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: _onWidthChanged,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _heightController,
                decoration: const InputDecoration(
                  labelText: 'Höhe',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: _onHeightChanged,
              ),
            ),
          ],
        ),
        CheckboxListTile(
          title: const Text('Seitenverhältnis beibehalten'),
          value: _keepAspectRatio,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: (value) {
            final keep = value ?? true;
            setState(() {
              _keepAspectRatio = keep;
            });
            if (keep) {
              _onWidthChanged(_widthController.text);
            }
          },
        ),

        SizedBox(height: isWide ? 24 : 16),

        // Format
        Text(
          'Export-Format',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'jpg',
              label: Text('JPEG'),
            ),
            ButtonSegment(
              value: 'png',
              label: Text('PNG'),
            ),
          ],
          selected: {_selectedFormat},
          onSelectionChanged: (Set<String> newSelection) {
            setState(() {
              _selectedFormat = newSelection.first;
            });
          },
        ),

        SizedBox(height: isWide ? 24 : 16),

        // Quality
        if (_selectedFormat == 'jpg') ...[
          Text(
            'JPG Qualität: ${_quality.toInt()}%',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Slider(
            value: _quality,
            min: 10,
            max: 100,
            divisions: 90,
            label: _quality.round().toString(),
            onChanged: (value) {
              setState(() {
                _quality = value;
              });
            },
          ),
          const Text(
            'Web-Tipp: 70-85% bietet meist die beste Balance zwischen Dateigröße und Qualität.',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );

    final saveButton = SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: _saveImage,
        icon: const Icon(Icons.save),
        label: const Text(
          'Bild Speichern',
          style: TextStyle(fontSize: 16),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );

    return Card(
      margin: isWide
          ? const EdgeInsets.fromLTRB(0, 16, 16, 16)
          : EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(isWide ? 24.0 : 16.0),
        child: isWide
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SingleChildScrollView(child: controls),
                  ),
                  saveButton,
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  controls,
                  saveButton,
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary.withAlpha(50),
                Theme.of(context).colorScheme.tertiary.withAlpha(20),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_size_select_large,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            const Text('Web Image Resizer'),
          ],
        ),
        centerTitle: true,
        elevation: 2,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings),
            tooltip: 'Optionen',
            onSelected: (value) {
              if (value == 'settings') {
                _openSettingsDialog();
              } else if (value == 'darkmode') {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                themeNotifier.value = isDark ? ThemeMode.light : ThemeMode.dark;
              } else if (value == 'guide') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const GuideScreen()),
                );
              }
            },
            itemBuilder: (context) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return [
                const PopupMenuItem(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.tune, size: 20),
                      SizedBox(width: 12),
                      Text('Einstellungen'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'darkmode',
                  child: Row(
                    children: [
                      Icon(
                        isDark ? Icons.light_mode : Icons.dark_mode,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(isDark ? 'Light Mode' : 'Dark Mode'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'guide',
                  child: Row(
                    children: [
                      Icon(Icons.menu_book, size: 20),
                      SizedBox(width: 12),
                      Text('Benutzerführung'),
                    ],
                  ),
                ),
              ];
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          // Menu Bar
          Theme(
            data: Theme.of(context).copyWith(
              menuBarTheme: MenuBarThemeData(
                style: MenuStyle(
                  backgroundColor: WidgetStatePropertyAll(
                    Theme.of(context).colorScheme.primaryContainer,
                  ),
                  elevation: const WidgetStatePropertyAll(4),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  ),
                  shape: const WidgetStatePropertyAll(
                    RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  ),
                ),
              ),
              menuButtonTheme: MenuButtonThemeData(
                style: MenuItemButton.styleFrom(
                  foregroundColor:
                      Theme.of(context).colorScheme.onPrimaryContainer,
                  textStyle: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ),
            child: MenuBar(
              children: [
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _pickImage,
                      leadingIcon: const Icon(Icons.folder_open, size: 18),
                      child: const Text('Bild öffnen...'),
                    ),
                    MenuItemButton(
                      onPressed: _previewBytes != null ? _saveImage : null,
                      leadingIcon: const Icon(Icons.save_alt, size: 18),
                      child: const Text('Webkonform speichern...'),
                    ),
                    if (!kIsWeb) ...[
                      const Divider(height: 1),
                      MenuItemButton(
                        onPressed: () => SystemNavigator.pop(),
                        leadingIcon: const Icon(Icons.exit_to_app, size: 18),
                        child: const Text('Beenden'),
                      ),
                    ],
                  ],
                  child: const Row(
                    children: [
                      Icon(Icons.insert_drive_file_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Datei'),
                    ],
                  ),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _previewBytes != null ? _showCropDialog : null,
                      leadingIcon: const Icon(Icons.crop, size: 18),
                      child: const Text('Zuschneiden (Crop)'),
                    ),
                  ],
                  child: const Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Bearbeiten'),
                    ],
                  ),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AboutScreen(),
                          ),
                        );
                      },
                      leadingIcon: const Icon(Icons.info_outline, size: 18),
                      child: const Text('Über die App'),
                    ),
                  ],
                  child: const Row(
                    children: [
                      Icon(Icons.help_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Hilfe'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Main Body
          Expanded(
            child: DropTarget(
              onDragDone: (detail) async {
                setState(() {
                  _isDragging = false;
                });
                if (detail.files.isEmpty) return;

                try {
                  setState(() {
                    _isLoading = true;
                  });
                  await Future<void>.delayed(const Duration(milliseconds: 50));
                  final file = detail.files.first;
                  final bytes = await file.readAsBytes();
                  await _processImageBytes(
                    bytes,
                    isNewImport: true,
                    filename: file.name,
                  );
                } catch (_) {
                  if (mounted) {
                    setState(() {
                      _isLoading = false;
                    });
                  }
                  _showMessage('Abgelegte Datei konnte nicht gelesen werden.');
                }
              },
              onDragEntered: (detail) {
                setState(() {
                  _isDragging = true;
                });
              },
              onDragExited: (detail) {
                setState(() {
                  _isDragging = false;
                });
              },
              child: Container(
                color: _isDragging
                    ? Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withAlpha(127)
                    : Colors.transparent,
                child: Stack(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >= _wideLayoutBreakpoint;

                        if (isWide) {
                          return Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: _buildPreviewCard(isWide: true),
                                ),
                              ),
                              if (_originalWidth != null)
                                Expanded(
                                  flex: 1,
                                  child: _buildSettingsCard(isWide: true),
                                ),
                            ],
                          );
                        }

                        if (_originalWidth == null) {
                          return Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: _buildPreviewCard(isWide: false),
                          );
                        }

                        final previewHeight = math.max(
                          260.0,
                          math.min(420.0, constraints.maxHeight * 0.48),
                        );

                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: previewHeight,
                                child: _buildPreviewCard(isWide: false),
                              ),
                              const SizedBox(height: 12),
                              _buildSettingsCard(isWide: false),
                            ],
                          ),
                        );
                      },
                    ),
                    if (_isLoading)
                      Container(
                        color: Colors.black.withAlpha(127),
                        child: Center(
                          child: Card(
                            elevation: 8,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48.0,
                                vertical: 32.0,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircularProgressIndicator(),
                                  const SizedBox(height: 24),
                                  Text(
                                    'Bild wird verarbeitet...',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

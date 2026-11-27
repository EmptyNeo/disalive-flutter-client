import 'dart:io';
import 'dart:typed_data';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/repositories/permission_repository.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:image_picker/image_picker.dart';
import 'package:disalive/app/theme/app_theme.dart';

class MediaPickerBottomSheet extends StatefulWidget {
  final RequestType initialType;
  final bool onlyInitialType;
  final bool allowMultiple;
  final bool convertToJpg;
  final VoidCallback? onCreatePoll;

  const MediaPickerBottomSheet({
    super.key,
    this.initialType = RequestType.image,
    this.onlyInitialType = false,
    this.allowMultiple = false,
    this.convertToJpg = true,
    this.onCreatePoll,
  });

  static Future<List<File>?> open({
    required BuildContext context,
    RequestType type = RequestType.image,
    bool onlyInitialType = false,
    bool allowMultiple = false,
    bool convertToJpg = true,
    Future<void> Function()? onCreatePoll,
  }) async {
    var createPoll = false;
    final files = await showCupertinoModalPopup<List<File>?>(
      context: context,
      builder: (context) => MediaPickerBottomSheet(
        initialType: type,
        onlyInitialType: onlyInitialType,
        allowMultiple: allowMultiple,
        convertToJpg: convertToJpg,
        onCreatePoll: onCreatePoll == null
            ? null
            : () {
                createPoll = true;
                Navigator.of(context).pop();
              },
      ),
    );
    if (createPoll && context.mounted) await onCreatePoll!();
    return files;
  }

  @override
  State<MediaPickerBottomSheet> createState() => _MediaPickerBottomSheetState();
}

class _MediaPickerBottomSheetState extends State<MediaPickerBottomSheet>
    with SingleTickerProviderStateMixin {
  List<AssetEntity> _assets = [];
  final Set<AssetEntity> _selectedAssets = {};
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 0;
  int _loadGeneration = 0;
  RequestType _currentType = RequestType.image;

  late final AnimationController _slideController;
  double _dragExtent = 0;

  static const double _dismissDistance = 120;
  static const double _dismissVelocity = 700;

  @override
  void initState() {
    super.initState();
    _currentType = widget.initialType;
    _fetchAssets();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  Future<void> _fetchAssets() async {
    final generation = ++_loadGeneration;
    final type = _currentType;
    setState(() {
      _isLoading = true;
      _assets = [];
      _currentPage = 0;
      _hasMore = true;
      _isLoadingMore = false;
    });
    _selectedAssets.clear();

    final permissionService = sl<PermissionRepository>();
    final hasPhotos = await permissionService.requestPhotosPermission();

    if (!hasPhotos) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _isLoading = false;
          _hasMore = false;
        });
      }
      return;
    }

    if (mounted && generation == _loadGeneration) {
      await _loadPage(generation, type);
    }
  }

  Future<void> _loadPage(int generation, RequestType type) async {
    final albums = await PhotoManager.getAssetPathList(
      type: type,
      onlyAll: true,
      filterOption: FilterOptionGroup(
        orders: [OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );

    if (albums.isEmpty) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _isLoading = false;
          _hasMore = false;
        });
      }
      return;
    }

    if (!mounted || generation != _loadGeneration) return;
    final recentAlbum = albums.first;
    final assets = await recentAlbum.getAssetListPaged(
      page: _currentPage,
      size: 60,
    );

    if (mounted && generation == _loadGeneration) {
      setState(() {
        _assets.addAll(assets);
        _hasMore = assets.length == 60;
        _currentPage++;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    final generation = _loadGeneration;
    final type = _currentType;
    setState(() => _isLoadingMore = true);
    await _loadPage(generation, type);
    if (mounted && generation == _loadGeneration) {
      setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _takePhoto() async {
    final permissionService = sl<PermissionRepository>();
    final hasCamera = await permissionService.requestCameraPermission();
    if (!hasCamera) return;

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera);
    if (pickedFile != null && mounted) {
      Navigator.of(context).pop([File(pickedFile.path)]);
    }
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: widget.allowMultiple,
      type: widget.onlyInitialType && widget.initialType == RequestType.image
          ? FileType.image
          : FileType.any,
    );
    if (result != null && mounted) {
      final files = result.paths
          .where((p) => p != null)
          .map((p) => File(p!))
          .toList();
      if (files.isNotEmpty) {
        Navigator.of(context).pop(files);
      }
    }
  }

  Future<File> _prepareFile(File original) async {
    if (!widget.convertToJpg) return original;

    final lower = original.path.toLowerCase();
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif')) {
      return original;
    }

    try {
      final targetPath = original.path.replaceAll(RegExp(r'\.[^.]+$'), '.jpg');
      final compressed = await FlutterImageCompress.compressAndGetFile(
        original.path,
        targetPath,
        quality: 85,
        minWidth: 2048,
        minHeight: 2048,
      );
      return compressed != null ? File(compressed.path) : original;
    } catch (e) {
      debugPrint("Ошибка конвертации изображения: $e");
      return original;
    }
  }

  Future<void> _selectAsset(AssetEntity asset) async {
    if (widget.allowMultiple) {
      setState(() {
        if (_selectedAssets.contains(asset)) {
          _selectedAssets.remove(asset);
        } else {
          _selectedAssets.add(asset);
        }
      });
    } else {
      final originalFile = await asset.file;
      if (originalFile == null) return;
      final finalFile = await _prepareFile(originalFile);
      if (mounted) Navigator.of(context).pop([finalFile]);
    }
  }

  Future<void> _confirmSelection() async {
    if (_selectedAssets.isEmpty) return;

    final files = <File>[];
    for (final asset in _selectedAssets) {
      final originalFile = await asset.file;
      if (originalFile == null) continue;
      files.add(await _prepareFile(originalFile));
    }

    if (files.isNotEmpty && mounted) {
      Navigator.of(context).pop(files);
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  void _handleGrabberDragUpdate(DragUpdateDetails details) {
    if (_dragExtent <= 0 && details.delta.dy < 0) return;
    setState(() {
      _dragExtent = (_dragExtent + details.delta.dy).clamp(0, 600);
    });
  }

  void _handleGrabberDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dy;
    if (_dragExtent > _dismissDistance || velocity > _dismissVelocity) {
      _dismissSheet();
    } else {
      _snapBack();
    }
  }

  void _snapBack() {
    final animation = Tween<double>(begin: _dragExtent, end: 0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );
    void listener() => setState(() => _dragExtent = animation.value);
    animation.addListener(listener);
    _slideController
        .forward(from: 0)
        .whenComplete(() => animation.removeListener(listener));
  }

  void _dismissSheet() {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final animation = Tween<double>(
      begin: _dragExtent,
      end: screenHeight,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeIn));
    void listener() => setState(() => _dragExtent = animation.value);
    animation.addListener(listener);
    _slideController.forward(from: 0).whenComplete(() {
      animation.removeListener(listener);
      if (mounted) {
        FocusScope.of(context).unfocus();
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        scrollController.addListener(() {
          if (scrollController.position.pixels >=
              scrollController.position.maxScrollExtent - 200) {
            _loadMore();
          }
        });

        return Transform.translate(
          offset: Offset(0, _dragExtent),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.mainBackground,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Stack(
                children: [
                  Column(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: _handleGrabberDragUpdate,
                        onVerticalDragEnd: _handleGrabberDragEnd,
                        child: _buildHeader(),
                      ),
                      Expanded(
                        child: GridView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.all(2),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 2,
                                mainAxisSpacing: 2,
                              ),
                          itemCount: _isLoading
                              ? 3
                              : _assets.length + 2 + (_hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == 0) return _buildCameraTile();
                            if (index == 1) return _buildFileTile();
                            if (_isLoading || index >= _assets.length + 2) {
                              return const Center(
                                child: CupertinoActivityIndicator(radius: 9),
                              );
                            }

                            final asset = _assets[index - 2];
                            final isSelected = _selectedAssets.contains(asset);

                            return GestureDetector(
                              onTap: () => _selectAsset(asset),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AssetThumbnail(asset: asset),
                                  if (widget.allowMultiple)
                                    Positioned(
                                      top: 4,
                                      right: 4,
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isSelected
                                              ? AppColors.blurple
                                              : CupertinoColors.black
                                                    .withValues(alpha: 0.45),
                                          border: Border.all(
                                            color: CupertinoColors.white
                                                .withValues(alpha: 0.85),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: isSelected
                                            ? const Icon(
                                                CupertinoIcons.checkmark,
                                                color: CupertinoColors.white,
                                                size: 13,
                                              )
                                            : null,
                                      ),
                                    ),
                                  if (asset.type == AssetType.video)
                                    const Positioned(
                                      bottom: 4,
                                      right: 4,
                                      child: Icon(
                                        CupertinoIcons.play_circle_fill,
                                        color: CupertinoColors.white,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  if (!widget.onlyInitialType || widget.onCreatePoll != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      right: 8,
                      child: _buildBottomActions(),
                    ),
                  Positioned(
                    bottom:
                        !widget.onlyInitialType || widget.onCreatePoll != null
                        ? 88 + MediaQuery.paddingOf(context).bottom
                        : 16,
                    right: 16,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutBack,
                      scale: _selectedAssets.isNotEmpty ? 1.0 : 0.0,
                      child: GestureDetector(
                        onTap: _confirmSelection,
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: AppColors.blurple,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CupertinoColors.white.withValues(
                                alpha: 0.18,
                              ),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: CupertinoColors.black.withValues(
                                  alpha: 0.3,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: _selectedAssets.length > 1
                                ? Text(
                                    '${_selectedAssets.length}',
                                    style: AppText.mediumTextStyle.copyWith(
                                      color: AppColors.onBlurple,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17,
                                    ),
                                  )
                                : Icon(
                                    CupertinoIcons.checkmark,
                                    color: AppColors.onBlurple,
                                    size: 22,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppColors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      child: Column(
        // По умолчанию Column центрирует элементы по горизонтали (crossAxisAlignment: CrossAxisAlignment.center)
        // Мы просто явно указываем это для ясности кода.
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. Ручка для перетаскивания
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // 2. Заголовок
          Text(
            'Галерея',
            textAlign: TextAlign.center,
            // На случай, если текст не влезет в одну строку на узких экранах
            style: AppText.highTextStyle.copyWith(
              color: AppColors.white,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (!widget.onlyInitialType) ...[
              _buildMediaAction(
                'Всё',
                CupertinoIcons.square_grid_2x2,
                RequestType.all,
              ),
              _buildMediaAction(
                'Фото',
                CupertinoIcons.photo,
                RequestType.image,
              ),
              _buildMediaAction(
                'Видео',
                CupertinoIcons.videocam,
                RequestType.video,
              ),
            ],
            if (widget.onCreatePoll != null)
              _buildBottomAction(
                'Опрос',
                CupertinoIcons.chart_bar,
                widget.onCreatePoll!,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaAction(String label, IconData icon, RequestType type) {
    return _buildBottomAction(label, icon, () {
      if (_currentType == type) return;
      setState(() => _currentType = type);
      _fetchAssets();
    }, selected: _currentType == type);
  }

  Widget _buildBottomAction(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool selected = false,
  }) {
    final color = selected ? AppColors.onBlurple : AppColors.white;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.blurple : null,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 4),
                Text(label, style: AppText.lowTextStyle.copyWith(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraTile() {
    return GestureDetector(
      onTap: _takePhoto,
      child: Container(
        color: AppColors.glassPanelBottom,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.camera_fill,
              color: AppColors.blurple,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              'Камера',
              style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileTile() {
    return GestureDetector(
      onTap: _pickFiles,
      child: Container(
        color: AppColors.glassPanelBottom,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.doc_fill, color: AppColors.blurple, size: 28),
            const SizedBox(height: 8),
            Text(
              'Файлы',
              style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
            ),
          ],
        ),
      ),
    );
  }
}

class AssetThumbnail extends StatefulWidget {
  final AssetEntity asset;

  const AssetThumbnail({super.key, required this.asset});

  @override
  State<AssetThumbnail> createState() => _AssetThumbnailState();
}

class _AssetThumbnailState extends State<AssetThumbnail> {
  late Future<Uint8List?> _thumbnailFuture;

  @override
  void initState() {
    super.initState();
    _thumbnailFuture = widget.asset.thumbnailDataWithSize(
      const ThumbnailSize(200, 200),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbnailFuture,
      builder: (_, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.data != null) {
          return Image.memory(snapshot.data!, fit: BoxFit.cover);
        }
        return Container(color: AppColors.actionGrey);
      },
    );
  }
}

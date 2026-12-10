import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// Opens the phone's camera app to take a photo or record a video,
/// then shows the result.
class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  final _picker = ImagePicker();

  XFile? _photo;
  VideoPlayerController? _video;
  String? _error;

  @override
  void initState() {
    super.initState();
    _recoverLostCapture();
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  /// Android may close this app while the camera app is open (low memory).
  /// The photo or video taken then is handed back here after a restart.
  Future<void> _recoverLostCapture() async {
    if (!Platform.isAndroid) return;
    try {
      final response = await _picker.retrieveLostData();
      final file = response.file;
      if (response.isEmpty || file == null || !mounted) return;
      if (response.type == RetrieveType.video) {
        await _showVideo(file);
      } else {
        _showPhoto(file);
      }
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _takePhoto() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.camera);
      if (file != null) _showPhoto(file);
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _recordVideo() async {
    try {
      final file = await _picker.pickVideo(source: ImageSource.camera);
      if (file != null) await _showVideo(file);
    } catch (e) {
      _fail(e);
    }
  }

  void _showPhoto(XFile file) {
    final oldVideo = _video;
    setState(() {
      _photo = file;
      _video = null;
      _error = null;
    });
    oldVideo?.dispose();
  }

  Future<void> _showVideo(XFile file) async {
    final controller = VideoPlayerController.file(File(file.path));
    await controller.initialize();
    await controller.setLooping(true);
    if (!mounted) {
      await controller.dispose();
      return;
    }
    final oldVideo = _video;
    setState(() {
      _video = controller;
      _photo = null;
      _error = null;
    });
    oldVideo?.dispose();
    await controller.play();
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() => _error = 'Could not use the camera: $e');
  }

  void _togglePlay() {
    final video = _video;
    if (video == null) return;
    setState(() {
      video.value.isPlaying ? video.pause() : video.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(child: _buildPreview(context)),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _takePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _recordVideo,
                    icon: const Icon(Icons.videocam_outlined),
                    label: const Text('Record video'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreview(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (_error != null) {
      return Text(_error!, textAlign: TextAlign.center);
    }

    final photo = _photo;
    if (photo != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(File(photo.path), fit: BoxFit.contain),
      );
    }

    final video = _video;
    if (video != null) {
      return GestureDetector(
        onTap: _togglePlay,
        child: AspectRatio(
          aspectRatio: video.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: VideoPlayer(video),
              ),
              ValueListenableBuilder(
                valueListenable: video,
                builder: (context, value, _) => value.isPlaying
                    ? const SizedBox.shrink()
                    : const Icon(
                        Icons.play_circle_fill,
                        size: 72,
                        color: Colors.white70,
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.camera_alt_outlined,
          size: 64,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text('Camera', style: textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Take a photo or record a video. It will show up here.',
          style: textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

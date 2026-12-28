import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

/// Ketuk untuk foto, tahan untuk video. Hasil: (lokasi file, apakah video).
class CameraPage extends StatefulWidget {
  const CameraPage({super.key});
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  List<CameraDescription> cameras = [];
  CameraController? c;
  Timer? limit;
  int index = 0;
  bool recording = false, busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      if (cameras.isEmpty) cameras = await availableCameras();
      final next = CameraController(cameras[index], ResolutionPreset.high);
      await next.initialize();
      if (!mounted) return next.dispose();
      setState(() => c = next);
    } catch (_) {
      if (mounted) setState(() => error = 'Kamera tidak bisa dibuka. Cek izin kamera.');
    }
  }

  Future<void> flip() async {
    if (cameras.length < 2 || recording || c == null) return;
    final old = c!;
    setState(() => c = null);
    await old.dispose();
    index = (index + 1) % cameras.length;
    await start();
  }

  void finish(String path, bool video) {
    if (mounted) Navigator.pop(context, (path, video));
  }

  Future<void> photo() async {
    if (c == null || busy || recording) return;
    busy = true;
    try {
      finish((await c!.takePicture()).path, false);
    } catch (_) {
      busy = false;
    }
  }

  Future<void> record() async {
    if (c == null || busy || recording) return;
    try {
      await c!.startVideoRecording();
      if (!mounted) return;
      setState(() => recording = true);
      limit = Timer(const Duration(seconds: 60), stop);
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!recording || busy) return;
    busy = true;
    limit?.cancel();
    try {
      finish((await c!.stopVideoRecording()).path, true);
    } catch (_) {
      busy = false;
    }
  }

  Future<void> gallery() async {
    final x = await ImagePicker().pickMedia(maxWidth: 1280, imageQuality: 75);
    if (x != null) finish(x.path, RegExp(r'\.(mp4|mov|3gp|mkv|webm)$', caseSensitive: false).hasMatch(x.path));
  }

  @override
  void dispose() {
    limit?.cancel();
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: Center(
                child: c != null ? CameraPreview(c!) : Text(error ?? 'Membuka kamera...', style: const TextStyle(color: Colors.white)),
              ),
            ),
            const Padding(padding: EdgeInsets.all(6), child: Text('Ketuk untuk foto, tahan untuk video', style: TextStyle(color: Colors.white70))),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              IconButton(icon: const Icon(Icons.photo_library, color: Colors.white), onPressed: gallery),
              GestureDetector(
                onTap: photo,
                onLongPressStart: (_) => record(),
                onLongPressEnd: (_) => stop(),
                child: Icon(recording ? Icons.stop_circle : Icons.radio_button_checked, size: 76, color: recording ? Colors.red : Colors.white),
              ),
              IconButton(icon: const Icon(Icons.cameraswitch, color: Colors.white), onPressed: flip),
            ]),
            const SizedBox(height: 12),
          ]),
        ),
      );
}

/// Pemutar video layar penuh, dari file di HP atau alamat server.
class VideoPage extends StatefulWidget {
  const VideoPage(this.source, {super.key, this.local = false});
  final String source;
  final bool local;
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  late final v = widget.local ? VideoPlayerController.file(File(widget.source)) : VideoPlayerController.networkUrl(Uri.parse(widget.source));

  @override
  void initState() {
    super.initState();
    v.initialize().then((_) {
      if (mounted) setState(() => v.play());
    }).catchError((_) {});
  }

  @override
  void dispose() {
    v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: GestureDetector(
          onTap: () => v.value.isPlaying ? v.pause() : v.play(),
          child: Center(child: v.value.isInitialized ? AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)) : const CircularProgressIndicator()),
        ),
      );
}

/// Pratinjau sebelum kirim. Hasil: (keterangan, sekali lihat).
class PreviewPage extends StatefulWidget {
  const PreviewPage(this.path, this.video, {super.key});
  final String path;
  final bool video;
  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  final caption = TextEditingController();
  bool once = false;

  @override
  void dispose() {
    caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(once ? 'Sekali lihat' : 'Pratinjau')),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: widget.video
                  ? Center(
                      child: IconButton(
                          iconSize: 80,
                          icon: const Icon(Icons.play_circle),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPage(widget.path, local: true)))))
                  : Image.file(File(widget.path)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(child: TextField(controller: caption, decoration: const InputDecoration(hintText: 'Tambah keterangan'))),
                IconButton(tooltip: 'Sekali lihat', isSelected: once, icon: const Icon(Icons.looks_one_outlined), selectedIcon: const Icon(Icons.looks_one), onPressed: () => setState(() => once = !once)),
                IconButton.filled(icon: const Icon(Icons.send), onPressed: () => Navigator.pop(context, (caption.text.trim(), once))),
              ]),
            ),
          ]),
        ),
      );
}

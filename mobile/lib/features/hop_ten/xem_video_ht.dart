import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import 'chung_hop_ten.dart';

/// Một dòng video đóng hàng: bấm để xem, giữ để xoá.
class DongVideoHT extends ConsumerWidget {
  const DongVideoHT({super.key, required this.video, this.onXoa});

  final VideoHT video;
  final VoidCallback? onXoa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = video;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(
        v.xong ? Icons.play_circle_fill_rounded : Icons.fiber_manual_record_rounded,
        color: v.xong ? mauHopTen : AppColors.danger,
        size: 32,
      ),
      title: Text(
        '${v.maVanDon ?? (v.soDon != null ? maDonHT(v.soDon!) : '')}${v.khach != null ? ' · ${v.khach}' : ''}'
            .replaceFirst(RegExp(r'^ · '), ''),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text('${ngayGioHT(v.batDauLuc)} · ${v.nguoiQuay} · ${v.xong ? v.moTa : 'đang quay / chưa gửi xong'}'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => XemVideoHTScreen(video: v))),
      onLongPress: onXoa == null
          ? null
          : () async {
              if (!await confirmAction(context, title: 'Xoá video này?', message: 'Xoá hẳn file trên máy chủ, không khôi phục được.')) {
                return;
              }
              try {
                await ref.read(hopTenRepositoryProvider).xoaVideo(v.id);
                onXoa!();
              } catch (e) {
                if (context.mounted) showToast(context, loiGon(e), isError: true);
              }
            },
    );
  }
}

class XemVideoHTScreen extends ConsumerStatefulWidget {
  const XemVideoHTScreen({super.key, required this.video});

  final VideoHT video;

  @override
  ConsumerState<XemVideoHTScreen> createState() => _XemVideoHTScreenState();
}

class _XemVideoHTScreenState extends ConsumerState<XemVideoHTScreen> {
  VideoPlayerController? _c;
  String? _loi;

  @override
  void initState() {
    super.initState();
    final (url, headers) = ref.read(hopTenRepositoryProvider).nguonXemVideo(widget.video.id);
    final c = VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: headers);
    _c = c;
    c.initialize().then((_) {
      if (mounted) setState(() {});
      c.play();
    }).catchError((Object e) {
      if (mounted) setState(() => _loi = 'Không phát được video: $e');
    });
    c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final v = widget.video;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(v.maVanDon ?? (v.soDon != null ? maDonHT(v.soDon!) : 'Video đóng hàng')),
      ),
      body: _loi != null
          ? ErrorView(message: _loi!)
          : c == null || !c.value.isInitialized
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
                      ),
                    ),
                    VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          iconSize: 36,
                          color: Colors.white,
                          onPressed: () => c.seekTo(c.value.position - const Duration(seconds: 10)),
                          icon: const Icon(Icons.replay_10_rounded),
                        ),
                        IconButton(
                          iconSize: 52,
                          color: Colors.white,
                          onPressed: () => c.value.isPlaying ? c.pause() : c.play(),
                          icon: Icon(c.value.isPlaying ? Icons.pause_circle_rounded : Icons.play_circle_rounded),
                        ),
                        IconButton(
                          iconSize: 36,
                          color: Colors.white,
                          onPressed: () => c.seekTo(c.value.position + const Duration(seconds: 10)),
                          icon: const Icon(Icons.forward_10_rounded),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text('${ngayGioHT(v.batDauLuc)} · ${v.nguoiQuay} · ${v.moTa}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                    ),
                  ],
                ),
    );
  }
}

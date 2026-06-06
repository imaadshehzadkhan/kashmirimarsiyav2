class PosterItem {
  final String title;
  final String imageUrl;
  final String? videoUrl;
  final bool isVideo;

  PosterItem({
    required this.title,
    required this.imageUrl,
    this.videoUrl,
    this.isVideo = false,
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:frontend/services/api_service.dart';
import 'package:http/http.dart' as http;

class AutoSlider extends StatefulWidget {
  final double? height;

  const AutoSlider({super.key, this.height});

  @override
  State<AutoSlider> createState() => _AutoSliderState();
}

class _AutoSliderState extends State<AutoSlider> {
  final PageController _controller = PageController();
  Timer? _timer;
  int currentPage = 0;

  bool _isLoading = true;
  List<String> images = [];

  @override
  void initState() {
    super.initState();
    _fetchSliderImages();
  }

  String _resolveImageUrl(dynamic linkFoto) {
    if (linkFoto == null || linkFoto.toString().trim().isEmpty) {
      return '${ApiService.storageBaseUrl}/storage/placeholder.jpg';
    }
    return ApiService.fotoWisataUrl(linkFoto);
  }

  Future<void> _fetchSliderImages() async {
    try {
      final response = await http.get(
        Uri.parse(ApiService.wisataUrl),
        headers: ApiService.headers,
      );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        final List<dynamic> items = jsonResponse is List
            ? jsonResponse
            : (jsonResponse['data'] as List<dynamic>? ?? []);

        final limitedItems = items.take(5).toList();
        final List<String> fetchedImages = [];

        for (var item in limitedItems) {
          final destination = Map<String, dynamic>.from(item);
          final fotoDestinasis =
              destination['foto_destinasis'] as List<dynamic>? ?? [];

          final linkFoto = fotoDestinasis.isNotEmpty
              ? fotoDestinasis[0]['link_photo']
              : null;
          final fallbackImage = destination['image_url'] ?? destination['foto'];

          final imageUrl = linkFoto != null
              ? _resolveImageUrl(linkFoto)
              : (fallbackImage != null
                    ? _resolveImageUrl(fallbackImage)
                    : '${ApiService.storageBaseUrl}/storage/placeholder.jpg');

          fetchedImages.add(imageUrl);
        }

        if (!mounted) return;

        setState(() {
          images = fetchedImages.isNotEmpty
              ? fetchedImages
              : ['${ApiService.storageBaseUrl}/storage/placeholder.jpg'];
          _isLoading = false;
        });

        _startAutoSlide();
      } else {
        _handleFallbackImages();
      }
    } catch (e) {
      _handleFallbackImages();
    }
  }

  void _handleFallbackImages() {
    if (!mounted) return;
    setState(() {
      images = ['${ApiService.storageBaseUrl}/storage/placeholder.jpg'];
      _isLoading = false;
    });
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (images.isEmpty || !mounted) return;

      currentPage++;
      if (currentPage >= images.length) {
        currentPage = 0;
      }

      if (_controller.hasClients) {
        _controller.animateToPage(
          currentPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }

      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Tinggi responsif: pakai parameter height jika diberikan,
        // atau otomatis menyesuaikan lebar layar
        final double sliderHeight =
            widget.height ??
            (constraints.maxWidth >= 900
                ? 360
                : constraints.maxWidth >= 600
                ? 280
                : 180);

        if (_isLoading) {
          return SizedBox(
            width: double.infinity,
            height: sliderHeight,
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              height: sliderHeight,
              child: PageView.builder(
                controller: _controller,
                itemCount: images.length,
                onPageChanged: (index) {
                  setState(() {
                    currentPage = index;
                  });
                },
                itemBuilder: (context, index) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.grey.shade200,
                      image: DecorationImage(
                        image: NetworkImage(images[index]),
                        fit: BoxFit.cover,
                        onError: (exception, stackTrace) {},
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 8,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(images.length, (index) {
                    final bool isSelected = currentPage == index;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: isSelected ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF006399)
                            : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(100),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

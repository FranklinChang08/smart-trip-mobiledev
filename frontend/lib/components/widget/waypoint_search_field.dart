import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/provider/multi_route_provider.dart';
import 'package:frontend/provider/search_provider.dart';

class WaypointSearchField extends ConsumerStatefulWidget {
  final WaypointEntry entry;
  final String hintText;
  final MarkerStyleSpec markerStyle;
  final int? destIndex;
  final void Function(
    WaypointRole role,
    int? destIndex,
    TextEditingController controller,
  )? onRegisterController;

  const WaypointSearchField({
    super.key,
    required this.entry,
    required this.hintText,
    required this.markerStyle,
    this.destIndex,
    this.onRegisterController,
  });

  @override
  ConsumerState<WaypointSearchField> createState() =>
      _WaypointSearchFieldState();
}

class _WaypointSearchFieldState extends ConsumerState<WaypointSearchField> {
  late final TextEditingController _controller;
  final _focus = FocusNode();
  Timer? _debounce;
  String _localQuery = '';

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.entry.place?.shortName ?? '');
    _localQuery = _controller.text;

    widget.onRegisterController?.call(
      widget.entry.role,
      widget.destIndex,
      _controller,
    );

    _focus.addListener(() {
      if (_focus.hasFocus) {
        ref.read(multiRouteProvider.notifier).setActiveTarget(
              role: widget.entry.role,
              destIndex: widget.destIndex,
            );
        if (_controller.text.trim().length >= 3) {
          ref.read(searchQueryProvider.notifier).state = _controller.text;
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant WaypointSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.onRegisterController?.call(
      widget.entry.role,
      widget.destIndex,
      _controller,
    );

    final newText = widget.entry.place?.shortName ?? '';
    if (widget.entry.place == null && oldWidget.entry.place != null) {
      _controller.clear();
      _localQuery = '';
    } else if (newText != _controller.text && !_focus.hasFocus) {
      _controller.text = newText;
      _localQuery = newText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() => _localQuery = value);
    ref.read(multiRouteProvider.notifier).setActiveTarget(
          role: widget.entry.role,
          destIndex: widget.destIndex,
        );

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      ref.read(searchQueryProvider.notifier).state = value;
    });
  }

  void _onClear() {
    _controller.clear();
    _localQuery = '';
    ref.read(searchQueryProvider.notifier).state = '';
    ref.read(multiRouteProvider.notifier).clearWaypoint(
          role: widget.entry.role,
          destIndex: widget.destIndex,
        );
  }

  Future<void> _onSubmitted(String value) async {
    _focus.unfocus();
    await ref.read(multiRouteProvider.notifier).searchAndAssignLocation(
          query: value,
          role: widget.entry.role,
          destIndex: widget.destIndex,
        );
  }

  Widget _buildLeadingBadge() {
    if (widget.entry.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(11),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final badgeText = widget.entry.role == WaypointRole.origin
        ? 'A'
        : '${(widget.destIndex ?? 0) + 1}';

    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 6),
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: widget.markerStyle.color,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          badgeText,
          style: TextStyle(
            color: widget.markerStyle.textColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.entry.errorMessage != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasError ? Colors.redAccent : const Color(0xFFE5E7EB),
            ),
          ),
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            onTap: () {
              ref.read(multiRouteProvider.notifier).setActiveTarget(
                    role: widget.entry.role,
                    destIndex: widget.destIndex,
                  );
              if (_controller.text.trim().length >= 3) {
                ref.read(searchQueryProvider.notifier).state = _controller.text;
              }
            },
            onChanged: _onChanged,
            onSubmitted: _onSubmitted,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
              prefixIcon: _buildLeadingBadge(),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 38,
                minHeight: 38,
              ),
              suffixIcon: _localQuery.isNotEmpty
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Cari lokasi',
                          icon: const Icon(Icons.search_rounded, size: 19),
                          onPressed: () => _onSubmitted(_controller.text),
                        ),
                        IconButton(
                          tooltip: 'Bersihkan',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.grey,
                          ),
                          onPressed: _onClear,
                        ),
                      ],
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 12,
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 6),
            child: Text(
              widget.entry.errorMessage!,
              style: const TextStyle(fontSize: 11.5, color: Colors.redAccent),
            ),
          ),
      ],
    );
  }
}
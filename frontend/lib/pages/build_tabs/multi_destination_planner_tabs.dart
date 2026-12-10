import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/components/widget/waypoint_search_field.dart';
import 'package:frontend/models/place_models.dart';
import 'package:frontend/models/route_planner_models.dart';
import 'package:frontend/pages/build_tabs/map_point_picker_page.dart';
import 'package:frontend/provider/laravel_destination_provider.dart';
import 'package:frontend/provider/multi_route_provider.dart';
import 'package:frontend/provider/search_provider.dart';

class MultiDestinationPlannerPage extends ConsumerStatefulWidget {
  const MultiDestinationPlannerPage({super.key});

  @override
  ConsumerState<MultiDestinationPlannerPage> createState() =>
      _MultiDestinationPlannerPageState();
}

class _MultiDestinationPlannerPageState
    extends ConsumerState<MultiDestinationPlannerPage> {
  static const Color _goGreen = Color(0xFF00AA13);
  static const Color _goOrange = Color(0xFFEE5A00);

  TextEditingController? _originController;
  final Map<int, TextEditingController> _destControllers = {};

  void _registerController(
    WaypointRole role,
    int? destIndex,
    TextEditingController controller,
  ) {
    if (role == WaypointRole.origin) {
      _originController = controller;
    } else if (destIndex != null) {
      _destControllers[destIndex] = controller;
    }
  }

  String _activeTargetLabel(MultiRouteState state) {
    final notifier = ref.read(multiRouteProvider.notifier);
    if (notifier.activeRole == WaypointRole.origin) {
      return 'Lokasi awal (A)';
    }
    final idx = notifier.activeDestIndex ?? 0;
    final safeIdx = state.destinations.isEmpty
        ? 0
        : idx.clamp(0, state.destinations.length - 1);
    return 'Tujuan ${safeIdx + 1}';
  }

  void _setFieldText(WaypointRole role, int? destIndex, String text) {
    if (role == WaypointRole.origin) {
      _originController?.text = text;
    } else if (destIndex != null) {
      _destControllers[destIndex]?.text = text;
    }
  }

  Future<void> _onPickSuggestion(
    PlaceModel place,
    MultiRouteState state,
  ) async {
    final notifier = ref.read(multiRouteProvider.notifier);
    final role = notifier.activeRole;
    final destIdx = role == WaypointRole.destination
        ? (notifier.activeDestIndex ?? 0).clamp(
            0,
            (state.destinations.length - 1).clamp(0, 4),
          )
        : null;

    _setFieldText(role, destIdx, place.shortName);
    FocusScope.of(context).unfocus();
    ref.read(searchQueryProvider.notifier).state = '';

    await notifier.selectPlace(place: place, role: role, destIndex: destIdx);
  }

  Future<void> _onPickFromMap(MultiRouteState state) async {
    final notifier = ref.read(multiRouteProvider.notifier);
    final role = notifier.activeRole;
    final destIdx = role == WaypointRole.destination
        ? (notifier.activeDestIndex ?? 0).clamp(
            0,
            (state.destinations.length - 1).clamp(0, 4),
          )
        : null;

    final currentPoint = role == WaypointRole.origin
        ? state.origin.latLng
        : (destIdx != null && destIdx < state.destinations.length
              ? state.destinations[destIdx].latLng
              : null);

    FocusScope.of(context).unfocus();
    ref.read(searchQueryProvider.notifier).state = '';

    final pickedPlace = await Navigator.of(context).push<PlaceModel>(
      MaterialPageRoute(
        builder: (_) => MapLocationPickerPage(
          targetRole: role,
          targetDestIndex: destIdx,
          initialPoint: currentPoint,
        ),
      ),
    );

    if (pickedPlace == null || !mounted) return;

    _setFieldText(role, destIdx, pickedPlace.shortName);
    await notifier.selectPlace(
      place: pickedPlace,
      role: role,
      destIndex: destIdx,
    );
  }

  Future<void> _onLihatRute() async {
    await ref
        .read(multiRouteProvider.notifier)
        .recalculateRoute(showValidationMessageIfIncomplete: true);

    final latest = ref.read(multiRouteProvider);
    if (!mounted) return;
    if (latest.routeError == null && latest.polylinePoints.length >= 2) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiRouteProvider);
    final query = ref.watch(searchQueryProvider).trim();
    final suggestionsAsync = ref.watch(combinedRouteSuggestionsProvider);
    final notifier = ref.read(multiRouteProvider.notifier);

    ref.listen<String?>(
      multiRouteProvider.select<String?>((MultiRouteState s) => s.routeError),
      (prev, next) {
        if (next != null && next != prev && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(behavior: SnackBarBehavior.floating, content: Text(next)),
          );
        }
      },
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(
            Icons.close_rounded,
            size: 26,
            color: Colors.black87,
          ),
          onPressed: () => Navigator.of(context).pop(true),
        ),
        title: const Text(
          'Mau ke mana hari ini?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.black87,
          ),
        ),
        actions: [
          TextButton(
            onPressed: notifier.resetAll,
            child: const Text(
              'Reset',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.black54,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Kartu terpadu Lokasi Awal + Tujuan (bisa di-drag atas-bawah)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(8),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WaypointSearchField(
                    entry: state.origin,
                    hintText: 'Lokasi kamu sekarang',
                    markerStyle: MarkerStyleSpec.forOrigin(),
                    onRegisterController: _registerController,
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      itemCount: state.destinations.length,
                      onReorderItem: notifier.reorderDestinations,
                      itemBuilder: (context, index) {
                        final dest = state.destinations[index];
                        final orderNum = index + 1;
                        final style = MarkerStyleSpec.forDestination(index);

                        return Padding(
                          key: ValueKey(dest.id),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: WaypointSearchField(
                                  entry: dest,
                                  destIndex: index,
                                  hintText: 'Tujuan $orderNum',
                                  markerStyle: style,
                                  onRegisterController: _registerController,
                                ),
                              ),
                              if (state.canRemoveDestination)
                                IconButton(
                                  tooltip: 'Hapus tujuan $orderNum',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                    color: Colors.redAccent,
                                  ),
                                  onPressed: () =>
                                      notifier.removeDestination(index),
                                ),
                              if (state.destinations.length > 1)
                                ReorderableDragStartListener(
                                  index: index,
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 8,
                                    ),
                                    child: Icon(
                                      Icons.drag_handle_rounded,
                                      color: Colors.black38,
                                      size: 22,
                                    ),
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
            ),
          ),

          // Baris chip aksi: Pilih lewat peta & + Tambah tujuan
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _onPickFromMap(state),
                  icon: const Icon(
                    Icons.map_outlined,
                    size: 18,
                    color: _goGreen,
                  ),
                  label: const Text(
                    'Pilih lewat peta',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFD1D5DB)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
                const Spacer(),
                if (state.canAddDestination)
                  OutlinedButton.icon(
                    onPressed: notifier.addDestination,
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 18,
                      color: _goOrange,
                    ),
                    label: Text(
                      'Tambah tujuan (${state.destinations.length}/${MultiRouteState.maxDestinations})',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  )
                else
                  const Text(
                    'Maks. 5 tujuan',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _goOrange,
                    ),
                  ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFEEEEEE)),

          // 1 Daftar Suggestion Gabungan (Database Laravel + OpenStreetMap)
          Expanded(
            child: Material(
              color: Colors.white,
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: const Color(0xFFF9FAFB),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.travel_explore_rounded,
                          size: 16,
                          color: _goGreen,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            query.isEmpty
                                ? 'Destinasi tersimpan untuk: ${_activeTargetLabel(state)}'
                                : 'Saran lokasi untuk: ${_activeTargetLabel(state)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        if (query.isNotEmpty)
                          InkWell(
                            onTap: () =>
                                ref.read(searchQueryProvider.notifier).state =
                                    '',
                            child: const Text(
                              'Reset cari',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: suggestionsAsync.when(
                      loading: () => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      error: (_, _) => const Center(
                        child: Text('Gagal memuat saran lokasi.'),
                      ),
                      data: (places) {
                        if (places.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                query.isEmpty
                                    ? 'Belum ada destinasi tersimpan di database.'
                                    : 'Lokasi "$query" tidak ditemukan.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: places.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            indent: 56,
                            color: Colors.grey.shade100,
                          ),
                          itemBuilder: (context, index) {
                            final place = places[index];
                            final isFromDb =
                                place.type != null &&
                                place.type!.toLowerCase() != 'osm' &&
                                place.type!.toLowerCase() != 'nominatim';

                            return Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 4,
                                    ),
                                    onTap: () =>
                                        _onPickSuggestion(place, state),
                                    leading: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: isFromDb
                                            ? _goGreen.withAlpha(20)
                                            : Colors.grey.shade100,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isFromDb
                                            ? Icons.storage_rounded
                                            : Icons.location_on_rounded,
                                        size: 18,
                                        color: isFromDb
                                            ? _goGreen
                                            : Colors.grey.shade700,
                                      ),
                                    ),
                                    title: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            place.shortName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isFromDb
                                                ? _goGreen.withAlpha(20)
                                                : const Color(0xFF2563EB)
                                                      .withAlpha(18),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            isFromDb ? 'DB' : 'OSM',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: isFromDb
                                                  ? _goGreen
                                                  : const Color(0xFF2563EB),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: Text(
                                      place.displayName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                )
                                .animate()
                                .fadeIn(
                                  duration: 150.ms,
                                  delay: (index * 25).ms,
                                )
                                .slideY(begin: 0.05, end: 0);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tombol bawah: Lihat Rute
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: state.isCalculatingRoute ? null : _onLihatRute,
                  icon: state.isCalculatingRoute
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.route_rounded),
                  label: Text(
                    state.isCalculatingRoute
                        ? 'Menghitung Rute...'
                        : 'Lihat Rute',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _goGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

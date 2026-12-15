@extends('layouts.admin')

@section('title', 'Data lokasi')
@php
    $pageTitle = 'Kelola Data Destinasi lokasi';
    $pageDesc = 'Halaman ini digunakan untuk mengelola data tempat lokasi, rute, dan kategori destinasi SmartTrip.';
@endphp

@section('content')
    <div class="max-w-7xl mx-auto space-y-6">

        <!-- WRAPPER 1: Form Pencarian & Tombol Tambah -->
        <form method="GET" action="{{ route('admin.lokasi.index') }}"
            class="bg-white p-4 rounded-xl border border-border shadow-sm flex flex-col md:flex-row items-center justify-between gap-4">
            <!-- Form Pencarian -->
            <div class="w-full md:w-96 relative">
                <span class="absolute inset-y-0 left-0 flex items-center pl-3 text-textSecondary">
                    <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                            d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"></path>
                    </svg>
                </span>
                <input type="text" name="search" value="{{ request('search') }}"
                    placeholder="Cari nama tempat atau lokasi lokasi..."
                    class="w-full pl-10 pr-4 py-2 bg-background border border-border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent">
            </div>

            <!-- Tombol Tambah Tempat lokasi -->
            <a href="{{ route('admin.lokasi.create') }}"
                class="w-full md:w-auto inline-flex items-center justify-center px-4 py-2 bg-primary text-white text-sm font-semibold rounded-lg hover:opacity-95 transition shadow-sm whitespace-nowrap shrink-0">
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4"></path>
                </svg>
                Tambah Tempat lokasi
            </a>
        </form>

        <!-- WRAPPER 2: Tabel Daftar Tempat lokasi & Multi-Selection Action -->
        <div class="bg-white rounded-xl border border-border shadow-sm overflow-hidden p-4 space-y-4">

            <!-- Opsi Aksi Multi-Selection -->
            <div class="bg-white flex items-center justify-between">
                <div class="flex items-center gap-1.5 text-sm text-textSecondary">
                    <span class="font-semibold text-textPrimary" id="selected-count">0</span>
                    <span>data dipilih</span>
                </div>
                <button type="button" id="bulk-delete-btn" disabled
                    class="inline-flex items-center px-3 py-1.5 bg-red-50 text-red-600 text-xs font-semibold rounded-lg border border-red-200 hover:bg-red-100 transition disabled:opacity-40 disabled:cursor-not-allowed">
                    <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                            d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16">
                        </path>
                    </svg>
                    Hapus Terpilih
                </button>
            </div>

            <!-- Tabel Data -->
            <div class="overflow-x-auto border-y border-border">
                <table class="w-full text-left border-collapse">
                    <thead>
                        <tr
                            class="bg-background border-b border-border text-xs font-semibold text-textSecondary uppercase tracking-wider whitespace-nowrap">
                            <th class="p-4 w-10 text-center">
                                <input type="checkbox" id="select-all"
                                    class="rounded border-border text-primary focus:ring-primary cursor-pointer">
                            </th>
                            <th class="p-4">No</th>
                            <th class="p-4">Foto</th>
                            <th class="p-4 min-w-[220px]">Nama &amp; Lokasi Tempat</th>
                            <th class="p-4">Longitude, Latitude</th>
                            <th class="p-4 min-w-[160px]">Fasilitas</th>
                            <th class="p-4 text-center">Aksi</th>
                        </tr>
                    </thead>
                    <tbody class="divide-y divide-border text-sm text-textPrimary">
                        @forelse ($lokasi_transportasi as $lokasi)
                            <tr class="hover:bg-slate-50 transition">
                                <td class="p-4 text-center">
                                    <input type="checkbox"
                                        class="row-checkbox rounded border-border text-primary focus:ring-primary cursor-pointer"
                                        value="{{ $lokasi->id_lokasi }}">
                                </td>
                                <td class="p-4 text-textSecondary">
                                    {{ $lokasi_transportasi->firstItem() + $loop->index }}
                                </td>
                                <td class="p-4">
                                    @php
                                        $fotoUtama = $lokasi->fotoDestinasis->first();
                                    @endphp
                                    <div
                                        class="h-12 aspect-video rounded-lg bg-slate-100 overflow-hidden shrink-0 border border-gray-100 shadow-xs flex items-center justify-center text-xs text-slate-500 font-medium">
                                        @if ($fotoUtama && !empty($fotoUtama->link_photo))
                                            <img src="{{ asset('storage/' . $fotoUtama->link_photo) }}"
                                                alt="{{ $lokasi->nama_lokasi }}" class="w-full h-full object-cover">
                                        @else
                                            Foto
                                        @endif
                                    </div>
                                </td>

                                <td class="p-4">
                                    <div class="font-bold text-textPrimary">{{ $lokasi->nama_lokasi }}</div>
                                    <div class="text-xs text-textSecondary">
                                        {{ $lokasi->alamat_detail_lokasi }}
                                        @if ($lokasi->kecamatan)
                                            , {{ $lokasi->kecamatan->nama_kecamatan }}
                                        @endif
                                    </div>
                                </td>
                                <td class="p-4 text-xs font-mono text-textSecondary">
                                    {{ $lokasi->longitude }}° E, {{ $lokasi->latitude }}° S
                                </td>
                                <td class="p-4 text-center">
                                    <div class="flex flex-wrap gap-1.5">
                                        @forelse ($lokasi->fasilitas as $fasilitas)
                                            <span
                                                class="inline-flex items-center rounded-full bg-indigo-50 px-2.5 py-1 text-xs font-semibold text-primary">
                                                {{ $fasilitas->nama_fasilitas }}
                                            </span>
                                        @empty
                                            <span class="text-xs text-gray-400">
                                                Belum ada fasilitas
                                            </span>
                                        @endforelse
                                    </div>
                                </td>
                                <td class="p-4 text-center">
                                    <div class="flex items-center justify-center space-x-2">
                                        <a href="{{ route('admin.lokasi.show', ['lokasi' => $lokasi->id_lokasi]) }}"
                                            class="p-1.5 text-slate-500 hover:text-primary transition" title="Edit">
                                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                                    d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z">
                                                </path>
                                            </svg>
                                        </a>
                                        <form
                                            action="{{ route('admin.lokasi.destroy', ['lokasi' => $lokasi->id_lokasi]) }}"
                                            method="POST"
                                            onsubmit="return confirmDelete(event, this, '{{ addslashes($lokasi->nama_lokasi) }}');"
                                            class="inline-block">
                                            @csrf
                                            @method('DELETE')
                                            <button type="submit"
                                                class="p-1.5 text-slate-500 hover:text-red-600 transition" title="Hapus">
                                                <svg class="w-4 h-4" fill="none" stroke="currentColor"
                                                    viewBox="0 0 24 24">
                                                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                                        d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16">
                                                    </path>
                                                </svg>
                                            </button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        @empty
                            <tr>
                                <td colspan="9" class="p-6 text-center text-textSecondary italic">
                                    Belum ada data tempat lokasi yang tersedia.
                                </td>
                            </tr>
                        @endforelse
                    </tbody>
                </table>
            </div>

            <!-- Pagination di Bawah Tabel -->
            {{ $lokasi_transportasi->withQueryString()->links('components.pagination-custom') }}

        </div>

    </div>

    <script>
        document.addEventListener('DOMContentLoaded', function() {
            const selectAll = document.getElementById('select-all');
            const rowCheckboxes = document.querySelectorAll('.row-checkbox');
            const selectedCountEl = document.getElementById('selected-count');
            const bulkDeleteBtn = document.getElementById('bulk-delete-btn');

            function updateCount() {
                const checked = document.querySelectorAll('.row-checkbox:checked');
                const count = checked.length;
                if (selectedCountEl) {
                    selectedCountEl.textContent = count;
                }
                if (bulkDeleteBtn) {
                    bulkDeleteBtn.disabled = count === 0;
                }
                if (selectAll) {
                    selectAll.checked = rowCheckboxes.length > 0 && count === rowCheckboxes.length;
                }
            }

            if (selectAll) {
                selectAll.addEventListener('change', function() {
                    rowCheckboxes.forEach(cb => {
                        cb.checked = selectAll.checked;
                    });
                    updateCount();
                });
            }

            rowCheckboxes.forEach(cb => {
                cb.addEventListener('change', updateCount);
            });

            if (bulkDeleteBtn) {
                bulkDeleteBtn.addEventListener('click', function() {
                    const checked = document.querySelectorAll('.row-checkbox:checked');
                    if (checked.length === 0) return;
                    confirmDelete(function() {
                        if (window.showToast) {
                            window.showToast('error',
                                'Fitur hapus massal sedang dalam pengembangan.');
                        }
                    }, `${checked.length} data lokasi transportasi terpilih`);
                });
            }
        });
    </script>
@endsection

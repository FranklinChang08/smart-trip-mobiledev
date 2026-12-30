@extends('layouts.admin')

@section('title', 'Dashboard')

@section('content')
    <div class="max-w-7xl mx-auto space-y-8 font-manrope">

        <!-- 1. Page Header -->
        <div class="flex flex-col md:flex-row md:items-center justify-between gap-4">
            <div>
                <h1 class="text-3xl uppercase font-bold text-gray-900 tracking-tight">Dashboard</h1>
                <p class="text-sm text-gray-500 mt-1">
                    Selamat datang, <span class="font-semibold text-gray-700">{{ $admin->name ?? 'Admin' }}</span>.
                    Kelola data destinasi SmartTrip dan pantau aktivitas pengguna wisatawan.
                </p>
            </div>

        </div>
        <!-- 2. Statistik Destinasi (Wisata, Restoran, Penginapan, Transportasi, Total) -->
        <div class="space-y-4">
            <div>
                <h2 class="text-xl font-serif font-bold text-gray-900">Statistik Destinasi</h2>
                <p class="text-xs text-gray-500 mt-0.5">
                    Ringkasan jumlah tempat wisata, restoran, penginapan, dan lokasi transportasi yang aktif terdaftar.
                </p>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-5 gap-4">

                <!-- Card 1: Total Wisata -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 flex flex-col justify-between h-full hover:shadow-md transition">
                    <div class="flex items-start justify-between gap-2">
                        <div class="min-w-0">
                            <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Wisata</span>
                            <div class="text-xs text-gray-500 font-medium mt-2">Total Wisata</div>
                            <div class="text-2xl font-extrabold text-gray-900 mt-0.5 tracking-tight">
                                {{ $statWisata }}
                                <span class="text-xs font-semibold text-[#2D6A5D]">Destinasi</span>
                            </div>
                        </div>
                        <div
                            class="w-9 h-9 rounded-xl bg-[#CCFBF1] text-[#0F766E] flex items-center justify-center shrink-0">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z">
                                </path>
                            </svg>
                        </div>
                    </div>
                    <div class="mt-4 pt-3 border-t border-gray-50 flex items-center gap-1.5 text-[11px] text-gray-500">
                        <svg class="w-3.5 h-3.5 text-emerald-600 shrink-0" fill="currentColor" viewBox="0 0 20 20">
                            <path fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"></path>
                        </svg>
                        <span class="truncate">Wisata aktif terdaftar</span>
                    </div>
                </div>

                <!-- Card 2: Total Restoran -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 flex flex-col justify-between h-full hover:shadow-md transition">
                    <div class="flex items-start justify-between gap-2">
                        <div class="min-w-0">
                            <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Kuliner</span>
                            <div class="text-xs text-gray-500 font-medium mt-2">Total Restoran</div>
                            <div class="text-2xl font-extrabold text-gray-900 mt-0.5 tracking-tight">
                                {{ $statRestoran }}
                                <span class="text-xs font-semibold text-[#934515]">Resto</span>
                            </div>
                        </div>
                        <div
                            class="w-9 h-9 rounded-xl bg-[#FFEDD5] text-[#9A3412] flex items-center justify-center shrink-0">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4">
                                </path>
                            </svg>
                        </div>
                    </div>
                    <div class="mt-4 pt-3 border-t border-gray-50 flex items-center gap-1.5 text-[11px] text-gray-500">
                        <svg class="w-3.5 h-3.5 text-orange-600 shrink-0" fill="none" stroke="currentColor"
                            viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M3 3h2l.4 2M7 13h10l4-8H5.4M7 13L5.4 5M7 13l-2.293 2.293c-.63.63-.184 1.707.707 1.707H17m0 0a2 2 0 100 4 2 2 0 000-4zm-8 2a2 2 0 11-4 0 2 2 0 014 0z">
                            </path>
                        </svg>
                        <span class="truncate">Kuliner & resto aktif</span>
                    </div>
                </div>

                <!-- Card 3: Total Penginapan -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 flex flex-col justify-between h-full hover:shadow-md transition">
                    <div class="flex items-start justify-between gap-2">
                        <div class="min-w-0">
                            <span
                                class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Akomodasi</span>
                            <div class="text-xs text-gray-500 font-medium mt-2">Penginapan</div>
                            <div class="text-2xl font-extrabold text-gray-900 mt-0.5 tracking-tight">
                                {{ $statPenginapan }}
                                <span class="text-xs font-semibold text-[#1E40AF]">Tempat</span>
                            </div>
                        </div>
                        <div
                            class="w-9 h-9 rounded-xl bg-[#DBEAFE] text-[#1E40AF] flex items-center justify-center shrink-0">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6">
                                </path>
                            </svg>
                        </div>
                    </div>
                    <div class="mt-4 pt-3 border-t border-gray-50 flex items-center gap-1.5 text-[11px] text-gray-500">
                        <svg class="w-3.5 h-3.5 text-blue-600 shrink-0" fill="none" stroke="currentColor"
                            viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7"></path>
                        </svg>
                        <span class="truncate">Hotel & villa terdaftar</span>
                    </div>
                </div>

                <!-- Card 4: Total Transportasi -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 flex flex-col justify-between h-full hover:shadow-md transition">
                    <div class="flex items-start justify-between gap-2">
                        <div class="min-w-0">
                            <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Akses</span>
                            <div class="text-xs text-gray-500 font-medium mt-2">Transportasi</div>
                            <div class="text-2xl font-extrabold text-gray-900 mt-0.5 tracking-tight">
                                {{ $statTransportasi }}
                                <span class="text-xs font-semibold text-[#6B21A8]">Lokasi</span>
                            </div>
                        </div>
                        <div
                            class="w-9 h-9 rounded-xl bg-[#F3E8FF] text-[#6B21A8] flex items-center justify-center shrink-0">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 011.447-.894L9 7m0 13l6-3m-6 3V7m6 10l4.553 2.276A1 1 0 0021 18.382V7.618a1 1 0 00-.553-.894L15 4m0 13V4m0 0L9 7">
                                </path>
                            </svg>
                        </div>
                    </div>
                    <div class="mt-4 pt-3 border-t border-gray-50 flex items-center gap-1.5 text-[11px] text-gray-500">
                        <svg class="w-3.5 h-3.5 text-purple-600 shrink-0" fill="none" stroke="currentColor"
                            viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z">
                            </path>
                        </svg>
                        <span class="truncate">Titik akses & transit</span>
                    </div>
                </div>

                <!-- Card 5: Total Semua Destinasi -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 flex flex-col justify-between h-full hover:shadow-md transition">
                    <div class="flex items-start justify-between gap-2">
                        <div class="min-w-0">
                            <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Total</span>
                            <div class="text-xs text-gray-500 font-medium mt-2">Akumulasi</div>
                            <div class="text-2xl font-extrabold text-gray-900 mt-0.5 tracking-tight">
                                {{ $statTotal }}
                                <span class="text-xs font-semibold text-secondary">Lokasi</span>
                            </div>
                        </div>
                        <div
                            class="w-9 h-9 rounded-xl bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z">
                                </path>
                                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                    d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"></path>
                            </svg>
                        </div>
                    </div>
                    <div class="mt-4 pt-3 border-t border-gray-50 flex items-center gap-1.5 text-[11px] text-gray-500">
                        <svg class="w-3.5 h-3.5 text-slate-500 shrink-0" fill="none" stroke="currentColor"
                            viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
                        </svg>
                        <span class="truncate">Gabungan 4 kategori</span>
                    </div>
                </div>

            </div>
        </div>

        <!-- 3. Statistik Pengguna Wisatawan -->
        <div class="space-y-4">
            <div>
                <h2 class="text-xl font-serif font-bold text-gray-900">Statistik Pengguna Wisatawan</h2>
                <p class="text-xs text-gray-500 mt-0.5">
                    Ringkasan pertumbuhan dan keaktifan akun dengan role <span
                        class="font-semibold text-gray-700">wisatawan</span>.
                </p>
            </div>

            <div class="grid grid-cols-2 sm:grid-cols-3 xl:grid-cols-6 gap-4">
                <!-- Total Pengguna -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Total</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statTotalUsers }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">Akun terdaftar</div>
                    </div>
                    <div class="w-9 h-9 rounded-xl bg-slate-100 text-slate-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z">
                            </path>
                        </svg>
                    </div>
                </div>

                <!-- Pengguna Baru Hari Ini -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Baru</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statNewUsersToday }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">Hari ini</div>
                    </div>
                    <div
                        class="w-9 h-9 rounded-xl bg-emerald-50 text-emerald-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M18 9v3m0 0v3m0-3h3m-3 0h-3m-2-5a4 4 0 11-8 0 4 4 0 018 0zM3 20a6 6 0 0112 0v1H3v-1z">
                            </path>
                        </svg>
                    </div>
                </div>

                <!-- Pengguna Baru Bulan Ini -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Baru</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statNewUsersMonth }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">Bulan {{ now()->translatedFormat('F') }}
                        </div>
                    </div>
                    <div class="w-9 h-9 rounded-xl bg-teal-50 text-teal-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M8 7V3m8 4V3m-9 8h10M5 21h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z">
                            </path>
                        </svg>
                    </div>
                </div>

                <!-- Aktif Hari Ini -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Aktif</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statActiveToday }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">Hari ini</div>
                    </div>
                    <div class="w-9 h-9 rounded-xl bg-blue-50 text-blue-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M13 10V3L4 14h7v7l9-11h-7z">
                            </path>
                        </svg>
                    </div>
                </div>

                <!-- Aktif 7 Hari Terakhir -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Aktif</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statActiveWeek }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">7 hari terakhir</div>
                    </div>
                    <div class="w-9 h-9 rounded-xl bg-indigo-50 text-indigo-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z">
                            </path>
                        </svg>
                    </div>
                </div>

                <!-- Aktif 30 Hari Terakhir -->
                <div
                    class="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 flex items-center justify-between gap-2 hover:shadow-md transition">
                    <div class="min-w-0">
                        <span class="text-[10px] font-bold tracking-wider text-gray-400 uppercase block">Aktif</span>
                        <div class="text-2xl font-extrabold text-gray-900 mt-1">{{ $statActiveMonth }}</div>
                        <div class="text-[11px] text-gray-500 mt-0.5 truncate">30 hari terakhir</div>
                    </div>
                    <div class="w-9 h-9 rounded-xl bg-amber-50 text-amber-700 flex items-center justify-center shrink-0">
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z">
                            </path>
                        </svg>
                    </div>
                </div>
            </div>
        </div>
        <!-- Grafik Tracking Pengguna Wisatawan (Chart.js) -->
        <div class="bg-white rounded-2xl border border-gray-100 shadow-sm p-6 space-y-5">
            <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                <div>
                    <h3 class="text-lg font-serif font-bold text-gray-900">Grafik Tracking Pengguna</h3>
                    <p id="userChartSubtitle" class="text-xs text-gray-500 mt-0.5">
                        {{ $userChartData['month']['subtitle'] }}
                    </p>
                </div>

                <!-- Tab Filter Rentang Waktu -->
                <div
                    class="inline-flex flex-wrap p-1 bg-gray-100/80 rounded-xl text-xs font-medium text-gray-500 self-start sm:self-auto">
                    <button type="button" data-range="today"
                        class="chart-range-tab px-3 py-1.5 rounded-lg transition-all text-gray-500 hover:text-gray-900 whitespace-nowrap">
                        Hari Ini
                    </button>
                    <button type="button" data-range="month"
                        class="chart-range-tab px-3 py-1.5 rounded-lg transition-all bg-white text-gray-900 font-bold shadow-xs whitespace-nowrap">
                        Bulan Ini
                    </button>
                    <button type="button" data-range="year"
                        class="chart-range-tab px-3 py-1.5 rounded-lg transition-all text-gray-500 hover:text-gray-900 whitespace-nowrap">
                        Tahun Ini
                    </button>
                    <button type="button" data-range="all"
                        class="chart-range-tab px-3 py-1.5 rounded-lg transition-all text-gray-500 hover:text-gray-900 whitespace-nowrap">
                        Keseluruhan
                    </button>
                </div>
            </div>

            <!-- Canvas Chart.js -->
            <div class="relative w-full h-72">
                <canvas id="userTrackingChart"></canvas>
            </div>
        </div>

        <!-- 4. Tabel Destinasi Terbaru -->
        <div class="bg-white rounded-2xl border border-gray-100 shadow-sm p-6 md:p-8 space-y-6">

            <!-- Bagian Atas Tabel: Judul, Filter Tabs, & Kolom Pencarian -->
            <div class="flex flex-col gap-4">
                <div>
                    <h2 class="text-xl font-serif font-bold text-gray-900">Data Destinasi Terbaru</h2>
                    <p class="text-xs text-gray-500 mt-0.5">
                        Menampilkan
                        <span class="font-semibold text-gray-700">{{ $allDestinasi->count() }}</span>
                        data destinasi terbaru berdasarkan waktu ditambahkan
                        @if (!empty($search))
                            untuk pencarian "<span class="font-semibold text-gray-700">{{ $search }}</span>"
                        @endif.
                    </p>
                </div>
                <div class="flex flex-col sm:flex-row items-stretch sm:items-center sm:justify-between gap-3">
                    <!-- Filter Tabs (Server-side) -->
                    <div class="inline-flex flex-wrap p-1 bg-gray-100/80 rounded-xl text-xs font-medium text-gray-500">
                        @php
                            $filterTabs = [
                                'all' => 'Semua',
                                'wisata' => 'Wisata',
                                'restoran' => 'Restoran',
                                'penginapan' => 'Penginapan',
                                'transportasi' => 'Transportasi',
                            ];
                        @endphp
                        @foreach ($filterTabs as $key => $label)
                            <a href="{{ request()->fullUrlWithQuery(['jenis' => $key, 'page' => 1]) }}"
                                class="px-3.5 py-1.5 rounded-lg transition-all whitespace-nowrap {{ ($jenisFilter ?? 'all') === $key ? 'bg-white text-gray-900 font-bold shadow-xs' : 'text-gray-500 hover:text-gray-900 font-medium' }}">
                                {{ $label }}
                            </a>
                        @endforeach
                    </div>

                    <!-- Kolom Pencarian (Server-side) -->
                    <form method="GET" action="{{ route('admin.dashboard') }}" class="relative w-full md:w-96">
                        <input type="hidden" name="jenis" value="{{ $jenisFilter ?? 'all' }}">
                        <div class="w-full md:w-96">
                            <span class="absolute inset-y-0 left-0 flex items-center pl-3 text-textSecondary">
                                <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                        d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"></path>
                                </svg>
                            </span>
                            <input type="text" name="search" value="{{ request('search') }}"
                                placeholder="Cari nama tempat atau lokasi wisata..."
                                class="w-full pl-10 pr-4 py-2 bg-background border border-border rounded-lg text-sm text-textPrimary focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent">
                        </div>
                    </form>
                </div>
            </div>

            <!-- Tabel Data -->
            <div class="overflow-x-auto -mx-2 px-2">
                <table class="w-full text-left border-collapse" id="destinationTable">
                    <thead>
                        <tr
                            class="border-b border-gray-100 text-[11px] font-bold text-gray-400 uppercase tracking-wider whitespace-nowrap">
                            <th class="py-3 px-3 text-center w-12">NO</th>
                            <th class="py-3 px-4 min-w-65">NAMA DESTINASI</th>
                            <th class="py-3 px-3 w-36">JENIS</th>
                            <th class="py-3 px-4 min-w-45">KATEGORI</th>
                            <th class="py-3 px-4 min-w-40">LOKASI (KECAMATAN)</th>
                        </tr>
                    </thead>
                    <tbody class="divide-y divide-gray-50 text-sm">
                        @forelse ($allDestinasi as $item)
                            <tr class="hover:bg-gray-50/60 transition">
                                <!-- NO -->
                                <td class="py-4 px-3 text-center text-xs text-gray-400 font-mono font-medium">
                                    {{ $item->no }}
                                </td>

                                <!-- NAMA DESTINASI & FOTO -->
                                <td class="py-4 px-4">
                                    <div class="flex items-center gap-3">
                                        <div
                                            class="h-12 aspect-video rounded-lg bg-slate-100 overflow-hidden shrink-0 border border-gray-100 shadow-xs flex items-center justify-center">
                                            @if (!empty($item->foto))
                                                <img src="{{ $item->foto }}" alt="{{ $item->nama }}"
                                                    class="w-full h-full object-cover">
                                            @else
                                                <svg class="w-5 h-5 text-gray-300" fill="none" stroke="currentColor"
                                                    viewBox="0 0 24 24">
                                                    <path stroke-linecap="round" stroke-linejoin="round"
                                                        stroke-width="1.5"
                                                        d="M4 16l4.586-4.586a2 2 0 012.828 0L16 16m-2-2l1.586-1.586a2 2 0 012.828 0L20 14m-6-6h.01M6 20h12a2 2 0 002-2V6a2 2 0 00-2-2H6a2 2 0 00-2 2v12a2 2 0 002 2z">
                                                    </path>
                                                </svg>
                                            @endif
                                        </div>
                                        <div class="min-w-0">
                                            <div
                                                class="text-sm font-bold text-gray-900 hover:text-primary transition truncate max-w-60">
                                                {{ $item->nama }}
                                            </div>
                                            <div class="flex items-center gap-1 text-[11px] text-gray-400 mt-0.5">
                                                <svg class="w-3 h-3 text-gray-400 shrink-0" fill="none"
                                                    stroke="currentColor" viewBox="0 0 24 24">
                                                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                                        d="M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z">
                                                    </path>
                                                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                                                        d="M15 11a3 3 0 11-6 0 3 3 0 016 0z"></path>
                                                </svg>
                                                <span class="truncate max-w-55">{{ $item->alamat }}</span>
                                            </div>
                                        </div>
                                    </div>
                                </td>

                                <!-- JENIS BADGE -->
                                <td class="py-4 px-3 whitespace-nowrap">
                                    @if ($item->jenis === 'wisata')
                                        <span
                                            class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold bg-[#A7F3D0]/60 text-[#065F46]">
                                            <span class="w-1.5 h-1.5 rounded-full bg-[#059669]"></span>
                                            Wisata
                                        </span>
                                    @elseif ($item->jenis === 'restoran')
                                        <span
                                            class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold bg-[#FED7AA]/60 text-[#9A3412]">
                                            <span class="w-1.5 h-1.5 rounded-full bg-[#EA580C]"></span>
                                            Restoran
                                        </span>
                                    @elseif ($item->jenis === 'penginapan')
                                        <span
                                            class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold bg-[#DBEAFE]/70 text-[#1E40AF]">
                                            <span class="w-1.5 h-1.5 rounded-full bg-[#2563EB]"></span>
                                            Penginapan
                                        </span>
                                    @else
                                        <span
                                            class="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-semibold bg-[#E9D5FF]/70 text-[#6B21A8]">
                                            <span class="w-1.5 h-1.5 rounded-full bg-[#9333EA]"></span>
                                            Transportasi
                                        </span>
                                    @endif
                                </td>

                                <!-- KATEGORI -->
                                <td class="py-4 px-4">
                                    <div class="flex flex-wrap gap-1 max-w-55">
                                        @php
                                            $kategoriList = !empty($item->kategori_list)
                                                ? $item->kategori_list
                                                : array_filter(array_map('trim', explode(',', $item->kategori ?? '')));
                                        @endphp
                                        @forelse ($kategoriList as $kategori)
                                            <span
                                                class="inline-flex px-2.5 py-0.5 text-[11px] font-semibold rounded-full bg-teal-50 text-primary border border-teal-100">
                                                {{ $kategori }}
                                            </span>
                                        @empty
                                            <span class="text-xs text-gray-400 italic">Tanpa Kategori</span>
                                        @endforelse
                                    </div>
                                </td>

                                <!-- LOKASI -->
                                <td class="py-4 px-4 whitespace-nowrap">
                                    <div class="flex items-center gap-1.5 text-xs font-medium text-gray-700">
                                        <svg class="w-4 h-4 text-gray-400 shrink-0" fill="none" stroke="currentColor"
                                            viewBox="0 0 24 24">
                                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8"
                                                d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4">
                                            </path>
                                        </svg>
                                        <span>{{ $item->lokasi }}</span>
                                    </div>
                                </td>
                            </tr>
                        @empty
                            <tr>
                                <td colspan="5" class="py-12 text-center text-gray-400 text-sm">
                                    <div class="flex flex-col items-center justify-center gap-2">
                                        <svg class="w-8 h-8 text-gray-300" fill="none" stroke="currentColor"
                                            viewBox="0 0 24 24">
                                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                                                d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10">
                                            </path>
                                        </svg>
                                        @if (!empty($search) || ($jenisFilter ?? 'all') !== 'all')
                                            <span class="font-medium text-gray-500">
                                                Tidak ditemukan destinasi yang sesuai dengan pencarian atau filter.
                                            </span>
                                            <a href="{{ route('admin.dashboard') }}"
                                                class="text-xs text-primary font-bold hover:underline mt-1">
                                                Reset filter & pencarian
                                            </a>
                                        @else
                                            <span class="font-medium text-gray-500">
                                                Belum ada data destinasi di basis data.
                                            </span>
                                            <a href="{{ route('admin.wisata.create') }}"
                                                class="text-xs text-primary font-bold hover:underline mt-1">
                                                + Tambah Tempat Wisata Baru
                                            </a>
                                        @endif
                                    </div>
                                </td>
                            </tr>
                        @endforelse
                    </tbody>
                </table>
            </div>

        </div>

    </div>

    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <script>
        document.addEventListener('DOMContentLoaded', function() {
            const chartDatasets = @json($userChartData);
            const ctx = document.getElementById('userTrackingChart').getContext('2d');
            const subtitleEl = document.getElementById('userChartSubtitle');
            const rangeTabs = document.querySelectorAll('.chart-range-tab');

            let currentRange = 'month';

            const userChart = new Chart(ctx, {
                type: 'line',
                data: {
                    labels: chartDatasets[currentRange].labels,
                    datasets: [{
                            label: 'Pengguna Baru',
                            data: chartDatasets[currentRange].new,
                            borderColor: '#2D6A5D',
                            backgroundColor: 'rgba(45, 106, 93, 0.08)',
                            borderWidth: 2,
                            tension: 0.35,
                            fill: true,
                            pointRadius: 3,
                            pointHoverRadius: 5,
                        },
                        {
                            label: 'Pengguna Aktif',
                            data: chartDatasets[currentRange].active,
                            borderColor: '#2563EB',
                            backgroundColor: 'rgba(37, 99, 235, 0.06)',
                            borderWidth: 2,
                            tension: 0.35,
                            fill: true,
                            pointRadius: 3,
                            pointHoverRadius: 5,
                        }
                    ]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    interaction: {
                        mode: 'index',
                        intersect: false,
                    },
                    plugins: {
                        legend: {
                            position: 'top',
                            align: 'end',
                            labels: {
                                usePointStyle: true,
                                boxWidth: 8,
                                font: {
                                    size: 12
                                }
                            }
                        },
                        tooltip: {
                            backgroundColor: '#111827',
                            padding: 10,
                            cornerRadius: 8,
                        }
                    },
                    scales: {
                        x: {
                            grid: {
                                display: false
                            },
                            ticks: {
                                color: '#6B7280',
                                font: {
                                    size: 11
                                }
                            }
                        },
                        y: {
                            beginAtZero: true,
                            ticks: {
                                precision: 0,
                                color: '#6B7280',
                                font: {
                                    size: 11
                                }
                            },
                            grid: {
                                color: '#F3F4F6'
                            }
                        }
                    }
                }
            });

            rangeTabs.forEach(tab => {
                tab.addEventListener('click', function() {
                    const range = this.getAttribute('data-range');
                    if (!chartDatasets[range]) return;

                    // Update tampilan tab aktif
                    rangeTabs.forEach(t => {
                        t.classList.remove('bg-white', 'text-gray-900', 'font-bold',
                            'shadow-xs');
                        t.classList.add('text-gray-500');
                    });
                    this.classList.add('bg-white', 'text-gray-900', 'font-bold', 'shadow-xs');
                    this.classList.remove('text-gray-500');

                    // Update isi grafik & subjudul
                    userChart.data.labels = chartDatasets[range].labels;
                    userChart.data.datasets[0].data = chartDatasets[range].new;
                    userChart.data.datasets[1].data = chartDatasets[range].active;
                    userChart.update();

                    subtitleEl.textContent = chartDatasets[range].subtitle;
                });
            });
        });
    </script>
@endsection

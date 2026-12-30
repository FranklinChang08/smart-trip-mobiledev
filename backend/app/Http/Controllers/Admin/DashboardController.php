<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\LokasiTransportasi;
use App\Models\Penginapan;
use App\Models\Restoran;
use App\Models\User;
use App\Models\Wisata;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Pagination\LengthAwarePaginator;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Auth;

class DashboardController extends Controller
{
    public function index(Request $request)
    {
        $admin = Auth::user();
        $jenisFilter = strtolower(trim($request->query('jenis', 'all')));
        $search = strtolower(trim($request->query('search', '')));

        $destinationStats = $this->getDestinationStats();
        $allDestinasi = $this->getLatestDestinations($jenisFilter, $search, $destinationStats);

        $userQuery = User::where('role', 'wisatawan');
        $userStats = $this->getUserStats($userQuery);
        $userChartData = $this->getUserChartData($userQuery);

        return view('admin.dashboard', array_merge(
            [
                'admin' => $admin,
                'allDestinasi' => $allDestinasi,
                'jenisFilter' => $jenisFilter,
                'search' => $search,
                'userChartData' => $userChartData,
            ],
            $destinationStats,
            $userStats
        ));
    }

    /**
     * Hitung jumlah masing-masing entitas destinasi.
     */
    private function getDestinationStats(): array
    {
        $statWisata = Wisata::count();
        $statRestoran = Restoran::count();
        $statPenginapan = Penginapan::count();
        $statTransportasi = LokasiTransportasi::count();

        return [
            'statWisata' => $statWisata,
            'statRestoran' => $statRestoran,
            'statPenginapan' => $statPenginapan,
            'statTransportasi' => $statTransportasi,
            'statTotal' => $statWisata + $statRestoran + $statPenginapan + $statTransportasi,
        ];
    }

    /**
     * Ambil, filter, cari, dan urutkan destinasi terbaru berdasarkan created_at (tanpa pagination).
     */
    private function getLatestDestinations(
        string $jenisFilter,
        string $search,
        array $stats,
        int $limit = 10 // ganti jadi 15 jika ingin 15 data
    ): Collection {
        $collection = $this->collectDestinations($jenisFilter, $stats);

        if ($search !== '') {
            $collection = $collection->filter(function ($item) use ($search) {
                $haystack = strtolower(
                    ($item['nama'] ?? '') . ' ' .
                    ($item['alamat'] ?? '') . ' ' .
                    ($item['lokasi'] ?? '') . ' ' .
                    ($item['kategori'] ?? '')
                );
                return str_contains($haystack, $search);
            });
        }

        return $collection
            ->sortByDesc('created_at')
            ->take($limit)
            ->values()
            ->map(function ($item, $key) {
                $item['no'] = sprintf('%02d', $key + 1);
                return (object) $item;
            });
    }

    /**
     * Gabungkan data Wisata, Restoran, Penginapan, dan Transportasi.
     */
    private function collectDestinations(string $jenisFilter, array $stats): Collection
    {
        $items = [];

        if ($jenisFilter === 'all' || $jenisFilter === 'wisata') {
            $dbWisata = Wisata::with(['kecamatan', 'kategoris', 'fotoDestinasis'])->latest()->get();
            foreach ($dbWisata as $w) {
                $items[] = $this->formatDestinationItem(
                    $w->id_wisata,
                    $w->nama_wisata,
                    $w->alamat_detail_wisata,
                    'wisata',
                    $w->kategoris->pluck('nama_kategori')->toArray(),
                    'Wisata Alam',
                    $w->kecamatan->nama_kecamatan ?? 'Batam',
                    $w->fotoDestinasis->first(),
                    $w->created_at
                );
            }
        }

        if ($stats['statRestoran'] > 0 && ($jenisFilter === 'all' || $jenisFilter === 'restoran')) {
            $dbRestoran = Restoran::with(['kecamatan', 'kategoris', 'fotoDestinasis'])->latest()->get();
            foreach ($dbRestoran as $r) {
                $items[] = $this->formatDestinationItem(
                    $r->id_restoran,
                    $r->nama_restoran,
                    $r->alamat_detail_restoran,
                    'restoran',
                    $r->kategoris->pluck('nama_kategori')->toArray(),
                    'Restoran',
                    $r->kecamatan->nama_kecamatan ?? 'Batam',
                    $r->fotoDestinasis->first(),
                    $r->created_at
                );
            }
        }

        if ($stats['statPenginapan'] > 0 && ($jenisFilter === 'all' || $jenisFilter === 'penginapan')) {
            $dbPenginapan = Penginapan::with(['kecamatan', 'kategoris', 'fotoDestinasis'])->latest()->get();
            foreach ($dbPenginapan as $p) {
                $items[] = $this->formatDestinationItem(
                    $p->id_penginapan,
                    $p->nama_penginapan,
                    $p->alamat_detail_penginapan ?? '-',
                    'penginapan',
                    $p->kategoris ? $p->kategoris->pluck('nama_kategori')->toArray() : [],
                    $p->type_penginapan ?: 'Penginapan',
                    $p->kecamatan->nama_kecamatan ?? 'Batam',
                    $p->fotoDestinasis->first(),
                    $p->created_at
                );
            }
        }

        if ($stats['statTransportasi'] > 0 && ($jenisFilter === 'all' || $jenisFilter === 'transportasi')) {
            $dbTransportasi = LokasiTransportasi::with(['kecamatan', 'fotoDestinasis'])->latest()->get();
            foreach ($dbTransportasi as $t) {
                $items[] = $this->formatDestinationItem(
                    $t->id_lokasi,
                    $t->nama_lokasi,
                    $t->alamat_detail_lokasi ?? '-',
                    'transportasi',
                    [],
                    $t->type_lokasi ?: 'Transportasi',
                    $t->kecamatan->nama_kecamatan ?? 'Batam',
                    $t->fotoDestinasis->first(),
                    $t->created_at
                );
            }
        }

        return collect($items);
    }

    /**
     * Format satu item destinasi agar seragam.
     */
    private function formatDestinationItem(
        $id,
        string $nama,
        ?string $alamat,
        string $jenis,
        array $kategoriList,
        string $defaultKategori,
        string $lokasi,
        $foto,
        $createdAt
    ): array {
        $finalKategori = !empty($kategoriList) ? $kategoriList : [$defaultKategori];

        return [
            'id' => $id,
            'nama' => $nama,
            'alamat' => $alamat ?? '-',
            'jenis' => $jenis,
            'kategori' => implode(', ', $finalKategori),
            'kategori_list' => $finalKategori,
            'lokasi' => $lokasi,
            'status' => 'Aktif',
            'status_type' => 'aktif',
            'foto' => $foto && !empty($foto->link_photo) ? asset('storage/' . $foto->link_photo) : null,
            'created_at' => $createdAt ? Carbon::parse($createdAt) : Carbon::minValue(),
        ];
    }

    /**
     * Hitung statistik ringkas pengguna wisatawan.
     */
    private function getUserStats($userQuery): array
    {
        return [
            'statTotalUsers' => (clone $userQuery)->count(),
            'statNewUsersToday' => (clone $userQuery)->whereDate('created_at', today())->count(),
            'statNewUsersMonth' => (clone $userQuery)
                ->whereMonth('created_at', now()->month)
                ->whereYear('created_at', now()->year)
                ->count(),
            'statActiveToday' => (clone $userQuery)->whereDate('last_activity_at', today())->count(),
            'statActiveWeek' => (clone $userQuery)->where('last_activity_at', '>=', now()->subDays(7))->count(),
            'statActiveMonth' => (clone $userQuery)->where('last_activity_at', '>=', now()->subDays(30))->count(),
        ];
    }

    /**
     * Siapkan data grafik tracking pengguna wisatawan untuk Chart.js.
     */
    private function getUserChartData($userQuery): array
    {
        return [
            'today' => $this->getTodayChartData($userQuery),
            'month' => $this->getMonthChartData($userQuery),
            'year' => $this->getYearChartData($userQuery),
            'all' => $this->getAllTimeChartData($userQuery),
        ];
    }

    private function getTodayChartData($userQuery): array
    {
        $labels = [];
        $new = [];
        $active = [];

        for ($h = 0; $h < 24; $h++) {
            $labels[] = sprintf('%02d:00', $h);
            $new[] = (clone $userQuery)
                ->whereDate('created_at', today())
                ->whereRaw('HOUR(created_at) = ?', [$h])
                ->count();
            $active[] = (clone $userQuery)
                ->whereDate('last_activity_at', today())
                ->whereRaw('HOUR(last_activity_at) = ?', [$h])
                ->count();
        }

        return [
            'labels' => $labels,
            'new' => $new,
            'active' => $active,
            'subtitle' => 'Pendaftar baru dan pengguna aktif hari ini (' . now()->translatedFormat('d F Y') . ')',
        ];
    }

    private function getMonthChartData($userQuery): array
    {
        $daysInMonth = now()->daysInMonth;
        $labels = [];
        $new = [];
        $active = [];

        for ($d = 1; $d <= $daysInMonth; $d++) {
            $labels[] = (string) $d;
            $new[] = (clone $userQuery)
                ->whereYear('created_at', now()->year)
                ->whereMonth('created_at', now()->month)
                ->whereDay('created_at', $d)
                ->count();
            $active[] = (clone $userQuery)
                ->whereYear('last_activity_at', now()->year)
                ->whereMonth('last_activity_at', now()->month)
                ->whereDay('last_activity_at', $d)
                ->count();
        }

        return [
            'labels' => $labels,
            'new' => $new,
            'active' => $active,
            'subtitle' => 'Pendaftar baru dan pengguna aktif bulan ' . now()->translatedFormat('F Y'),
        ];
    }

    private function getYearChartData($userQuery): array
    {
        $labels = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        $new = [];
        $active = [];

        for ($m = 1; $m <= 12; $m++) {
            $new[] = (clone $userQuery)
                ->whereYear('created_at', now()->year)
                ->whereMonth('created_at', $m)
                ->count();
            $active[] = (clone $userQuery)
                ->whereYear('last_activity_at', now()->year)
                ->whereMonth('last_activity_at', $m)
                ->count();
        }

        return [
            'labels' => $labels,
            'new' => $new,
            'active' => $active,
            'subtitle' => 'Pendaftar baru dan pengguna aktif sepanjang tahun ' . now()->year,
        ];
    }

    private function getAllTimeChartData($userQuery): array
    {
        $minYearCreated = (clone $userQuery)->min('created_at');
        $startYear = $minYearCreated ? Carbon::parse($minYearCreated)->year : now()->year;
        $endYear = now()->year;

        $labels = [];
        $new = [];
        $active = [];

        for ($y = $startYear; $y <= $endYear; $y++) {
            $labels[] = (string) $y;
            $new[] = (clone $userQuery)->whereYear('created_at', $y)->count();
            $active[] = (clone $userQuery)->whereYear('last_activity_at', $y)->count();
        }

        return [
            'labels' => $labels,
            'new' => $new,
            'active' => $active,
            'subtitle' => 'Pertumbuhan dan keaktifan pengguna keseluruhan (' . $startYear . ' - ' . $endYear . ')',
        ];
    }
}
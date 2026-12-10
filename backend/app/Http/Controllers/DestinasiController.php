<?php

namespace App\Http\Controllers;

use App\Models\LokasiTransportasi;
use App\Models\Penginapan;
use App\Models\Restoran;
use App\Models\Wisata;
use Illuminate\Http\Request;

class DestinasiController extends Controller
{
    public function index(Request $request)
    {
        $query = trim((string) $request->query('q', ''));

        // Batas total data: minimal 7, maksimal 10 (default 8)
        $requestedLimit = (int) $request->query('limit', 8);
        $limit = min(max($requestedLimit, 7), 8);

        // Ambil secukupnya per model agar query ringan
        $perSource = max(3, (int) ceil($limit / 2));

        $wisata = Wisata::query()
            ->with('kecamatan')
            ->when($query !== '', function ($q) use ($query) {
                $like = '%' . $query . '%';
                $q->where(function ($sub) use ($like) {
                    $sub->where('nama_wisata', 'like', $like)
                        ->orWhere('alamat_detail_wisata', 'like', $like)
                        ->orWhere('deskripsi', 'like', $like)
                        ->orWhereHas('kecamatan', function ($kec) use ($like) {
                            $kec->where('nama_kecamatan', 'like', $like);
                        });
                });
            })
            ->limit($perSource)
            ->get()
            ->map(function ($item) {
                $kecamatan = $item->kecamatan?->nama_kecamatan;
                $name = (string) $item->nama_wisata;
                $address = (string) ($item->alamat_detail_wisata ?? $name);
                $displayName = $kecamatan ? "{$address}, {$kecamatan}" : $address;

                return [
                    'id' => $item->id_wisata,
                    'name' => $name,
                    'short_name' => $kecamatan ? "{$name}, {$kecamatan}" : $name,
                    'display_name' => $displayName,
                    'lat' => (float) $item->latitude,
                    'lon' => (float) $item->longitude,
                    'latitude' => (float) $item->latitude,
                    'longitude' => (float) $item->longitude,
                    'type' => 'smarttrip',
                    'kategori' => 'wisata',
                ];
            });

        $penginapan = Penginapan::query()
            ->with('kecamatan')
            ->when($query !== '', function ($q) use ($query) {
                $like = '%' . $query . '%';
                $q->where(function ($sub) use ($like) {
                    $sub->where('nama_penginapan', 'like', $like)
                        ->orWhere('alamat_detail_penginapan', 'like', $like)
                        ->orWhere('deskripsi', 'like', $like)
                        ->orWhere('type_penginapan', 'like', $like)
                        ->orWhereHas('kecamatan', function ($kec) use ($like) {
                            $kec->where('nama_kecamatan', 'like', $like);
                        });
                });
            })
            ->limit($perSource)
            ->get()
            ->map(function ($item) {
                $kecamatan = $item->kecamatan?->nama_kecamatan;
                $name = (string) $item->nama_penginapan;
                $address = (string) ($item->alamat_detail_penginapan ?? $name);
                $displayName = $kecamatan ? "{$address}, {$kecamatan}" : $address;

                return [
                    'id' => $item->id_penginapan,
                    'name' => $name,
                    'short_name' => $kecamatan ? "{$name}, {$kecamatan}" : $name,
                    'display_name' => $displayName,
                    'lat' => (float) $item->latitude,
                    'lon' => (float) $item->longitude,
                    'latitude' => (float) $item->latitude,
                    'longitude' => (float) $item->longitude,
                    'type' => 'smarttrip',
                    'kategori' => 'penginapan',
                ];
            });

        $restoran = Restoran::query()
            ->with('kecamatan')
            ->when($query !== '', function ($q) use ($query) {
                $like = '%' . $query . '%';
                $q->where(function ($sub) use ($like) {
                    $sub->where('nama_restoran', 'like', $like)
                        ->orWhere('alamat_detail_restoran', 'like', $like)
                        ->orWhere('deskripsi', 'like', $like)
                        ->orWhere('type_food', 'like', $like)
                        ->orWhereHas('kecamatan', function ($kec) use ($like) {
                            $kec->where('nama_kecamatan', 'like', $like);
                        });
                });
            })
            ->limit($perSource)
            ->get()
            ->map(function ($item) {
                $kecamatan = $item->kecamatan?->nama_kecamatan;
                $name = (string) $item->nama_restoran;
                $address = (string) ($item->alamat_detail_restoran ?? $name);
                $displayName = $kecamatan ? "{$address}, {$kecamatan}" : $address;

                return [
                    'id' => $item->id_restoran,
                    'name' => $name,
                    'short_name' => $kecamatan ? "{$name}, {$kecamatan}" : $name,
                    'display_name' => $displayName,
                    'lat' => (float) $item->latitude,
                    'lon' => (float) $item->longitude,
                    'latitude' => (float) $item->latitude,
                    'longitude' => (float) $item->longitude,
                    'type' => 'smarttrip',
                    'kategori' => 'restoran',
                ];
            });

        $transportasi = LokasiTransportasi::query()
            ->with('kecamatan')
            ->when($query !== '', function ($q) use ($query) {
                $like = '%' . $query . '%';
                $q->where(function ($sub) use ($like) {
                    $sub->where('nama_lokasi', 'like', $like)
                        ->orWhere('alamat_detail_lokasi', 'like', $like)
                        ->orWhere('deskripsi', 'like', $like)
                        ->orWhere('type_lokasi', 'like', $like)
                        ->orWhereHas('kecamatan', function ($kec) use ($like) {
                            $kec->where('nama_kecamatan', 'like', $like);
                        });
                });
            })
            ->limit($perSource)
            ->get()
            ->map(function ($item) {
                $kecamatan = $item->kecamatan?->nama_kecamatan;
                $name = (string) $item->nama_lokasi;
                $address = (string) ($item->alamat_detail_lokasi ?? $name);
                $displayName = $kecamatan ? "{$address}, {$kecamatan}" : $address;

                return [
                    'id' => $item->id_lokasi,
                    'name' => $name,
                    'short_name' => $kecamatan ? "{$name}, {$kecamatan}" : $name,
                    'display_name' => $displayName,
                    'lat' => (float) $item->latitude,
                    'lon' => (float) $item->longitude,
                    'latitude' => (float) $item->latitude,
                    'longitude' => (float) $item->longitude,
                    'type' => 'smarttrip',
                    'kategori' => 'lokasi_transportasi',
                ];
            });

        $merged = collect()
            ->concat($wisata)
            ->concat($restoran)
            ->concat($penginapan)
            ->concat($transportasi)
            ->filter(fn(array $row) => $row['lat'] != 0.0 || $row['lon'] != 0.0)
            ->take($limit)
            ->values();

        return response()->json([
            'success' => true,
            'data' => $merged,
        ]);
    }
}

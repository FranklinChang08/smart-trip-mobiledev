<?php

use App\Http\Controllers\Auth\RegisterController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\DestinasiController;
use App\Http\Controllers\ExploreController;
use App\Http\Controllers\FotoController;
use App\Http\Controllers\RencanaPerjalananController;
use App\Models\FotoDestinasi;
use App\Models\Kategori;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::post('/register', [RegisterController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);
Route::post('/login/google', [AuthController::class, 'googleLogin']);

Route::prefix('forgot-password')->group(function () {
    Route::post('/send-otp', [AuthController::class, 'forgotPasswordSendOtp']);
    Route::post('/verify-otp', [AuthController::class, 'forgotPasswordVerifyOtp']);
    Route::post('/reset', [AuthController::class, 'forgotPasswordReset']);
});

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/user', [AuthController::class, 'profile']);
    Route::put('/user/profile', [AuthController::class, 'updateProfile']);
    Route::put('/user/password', [AuthController::class, 'updatePassword']);
    Route::post('/user/foto', [AuthController::class, 'uploadFotoProfil']);
});

Route::middleware('tracking.activity')->group(function () {
    Route::get('/user/foto/{filename}', [AuthController::class, 'showFotoProfil']);

    Route::get('/kategori', function (Request $request) {
        $jenis = $request->query('jenis');
        $query = Kategori::query();
        if ($jenis) {
            $query->where('jenis_kategori', $jenis);
        }
        return response()->json([
            'success' => true,
            'data' => $query->get(),
        ]);
    });

    Route::get('/kecamatan', function () {
        return response()->json([
            'success' => true,
            'data' => \App\Models\Kecamatan::orderBy('nama_kecamatan')->get(),
        ]);
    });

    Route::prefix('wisata')->name('wisata.')->group(function () {
        Route::get('/', [ExploreController::class, 'index']);
        Route::get('/{id}', [ExploreController::class, 'show']);
        Route::get('/foto/{path}', [FotoController::class, 'showFotoDestinasi'])->where('path', '.*');
    });
    Route::prefix('restoran')->name('restoran.')->group(function () {
        Route::get('/', [ExploreController::class, 'indexRestoran']);
        Route::get('/{id}', [ExploreController::class, 'showRestoran']);
        Route::get('/foto/{path}', [FotoController::class, 'showFotoRestoran'])->where('path', '.*');
    });

    Route::prefix('penginapan')->name('penginapan.')->group(function () {
        Route::get('/', [ExploreController::class, 'indexPenginapan']);
        Route::get('/{id}', [ExploreController::class, 'showPenginapan']);
        Route::get('/foto/{path}', [FotoController::class, 'showFotoPenginapan'])->where('path', '.*');
    });

    Route::get('/kategori-list', [ExploreController::class, 'showKategori']);
    Route::get('/titik-lokasi', [ExploreController::class, 'getTitikLokasi']);
    Route::get('/titik-lokasi/{id}', [ExploreController::class, 'showTitikLokasi']);

    Route::get('/rencana-perjalanan', [RencanaPerjalananController::class, 'index']);
    Route::get('/rencana-perjalanan/{id}', [RencanaPerjalananController::class, 'show']);
    Route::post('/rencana-perjalanan', [RencanaPerjalananController::class, 'store']);
    Route::post('/rencana-perjalanan/{id}/generate-ai', [RencanaPerjalananController::class, 'generateAi']);
    Route::put('/rencana-perjalanan/{id}/urutan', [RencanaPerjalananController::class, 'updateUrutan']);
    Route::put('/rencana-perjalanan/{id}/aktif', [RencanaPerjalananController::class, 'setActive']);
    Route::delete('/rencana-perjalanan/{id}', [RencanaPerjalananController::class, 'destroy']);
    Route::put('/rencana-perjalanan/{id}/hari/{idHari}/lokasi', [RencanaPerjalananController::class, 'updateLokasiHari']);
    Route::post('/rencana-perjalanan/{id}/hari/{idHari}/item', [RencanaPerjalananController::class, 'tambahItemHari']);
    Route::delete('/rencana-perjalanan/item/{idItem}', [RencanaPerjalananController::class, 'hapusItemHari']);

    Route::get('/route-suggestions', [DestinasiController::class, 'index']);
});
<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class UpdateLastActivity
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        // Hanya tracking pengguna wisatawan
        if (!$user || $user->role !== 'wisatawan') {
            return $next($request);
        }

        // Lanjutkan request
        $response = $next($request);

        // Update jika request berhasil
        if ($response->isSuccessful()) {
            if (
                !$user->last_activity_at ||
                $user->last_activity_at->lt(now()->subMinutes(5))
            ) {
                $user->forceFill([
                    'last_activity_at' => now(),
                ])->save();
            }
        }

        return $response;
    }
}
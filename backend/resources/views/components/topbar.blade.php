<header class="h-16 bg-white border-b border-border px-4 sm:px-6 lg:px-8 flex items-center justify-between lg:justify-end gap-4 sticky top-0 z-20">
    <button type="button" onclick="toggleAdminSidebar()"
        class="lg:hidden inline-flex items-center justify-center p-2 rounded-lg border border-border text-textSecondary hover:text-textPrimary hover:bg-background transition cursor-pointer"
        aria-label="Buka menu navigasi">
        <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 12h16M4 18h16"></path>
        </svg>
    </button>

    <!-- Info Admin di Ujung Kanan Sesuai Mockup -->
    <div class="flex items-center gap-2.5 shrink-0">
        <span class="text-xs md:text-sm font-semibold text-textPrimary whitespace-nowrap">
            {{ Auth::user()->nama_pengguna ?? Auth::user()->name ?? 'Admin' }}
        </span>
        <div
            class="w-8 h-8 rounded-full bg-[#235D52] text-white flex items-center justify-center text-xs font-bold shadow-sm shrink-0">
            <svg class="w-4 h-4 text-white" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd" />
            </svg>
        </div>
    </div>
</header>
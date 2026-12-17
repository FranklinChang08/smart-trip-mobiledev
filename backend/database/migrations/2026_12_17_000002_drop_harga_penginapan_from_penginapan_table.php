<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        if (Schema::hasTable('penginapan') && Schema::hasColumn('penginapan', 'harga_penginapan')) {
            Schema::table('penginapan', function (Blueprint $table) {
                $table->dropColumn('harga_penginapan');
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        if (Schema::hasTable('penginapan') && !Schema::hasColumn('penginapan', 'harga_penginapan')) {
            Schema::table('penginapan', function (Blueprint $table) {
                $table->decimal('harga_penginapan', 12, 2)->nullable()->after('link_on_maps');
            });
        }
    }
};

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
        if (Schema::hasTable('preferensi_perjalanan') && Schema::hasColumn('preferensi_perjalanan', 'maks_budget_trip')) {
            Schema::table('preferensi_perjalanan', function (Blueprint $table) {
                $table->dropColumn('maks_budget_trip');
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        if (Schema::hasTable('preferensi_perjalanan') && !Schema::hasColumn('preferensi_perjalanan', 'maks_budget_trip')) {
            Schema::table('preferensi_perjalanan', function (Blueprint $table) {
                $table->decimal('maks_budget_trip', 15, 2)->nullable()->after('type_food');
            });
        }
    }
};
